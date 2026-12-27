// Ablauf einer Lektion: Eingabe, Prüfen, Wiederholen falscher Aufgaben, Combo, Blitzrunde, Abschluss mit XP,
// Serie, Tagesziel und Erfolgen. Dieselben Regeln wie in der iPhone-App (ios/KopfkapitalCore/Lesson.swift).
// Zeiten sind Millisekunden (Date.now()).
import { UNITS, SKILLS, LEVELS } from './curriculum/index.js';
import * as E from './engine.js';
import * as St from './state.js';
import { readChoice, choicePool, customXP } from './custom.js';
import { hints } from './hints.js';
import { quests } from './quests.js';
import { pick, dayStr, dayNumber, fmtTyping } from './util.js';
import { tr, T } from './i18n.js';

export const PRAISE = [T('Richtig!'), T('Stark!'), T('Genau!'), T('Sauber gerechnet!'), T('Perfekt!'), T('Klasse!'), T('Treffer!')];
export const BLITZ_MS = 60000;
/** Längste gezählte Antwortzeit und Lesezeit: Wer die App zwischendurch verlässt, verfälscht die Statistik nicht. */
export const ANSWER_CAP = 60000;
export const DWELL_CAP = 30000;
/** Ab so vielen Aufgaben gibt es volle XP und den Bonus für fehlerfreie Lektionen */
export const FULL_LENGTH = 5;
/** Probeprüfung: Aufgaben, und ab so vielen begonnenen Themen gibt es sie */
export const EXAM_LENGTH = 20;
export const EXAM_TOPICS = 4;
/** Lektionen ohne Tipps: Hier zählt, was man allein kann */
const NO_HINTS = ['blitz', 'exam', 'jump'];

/** Note nach dem 100-Punkte-Schlüssel der IHK */
export function grade(points) {
  const n = [92, 81, 67, 50, 30, 0].findIndex((min) => points >= min) + 1;
  return { n, text: [T('sehr gut'), T('gut'), T('befriedigend'), T('ausreichend'), T('mangelhaft'), T('ungenügend')][n - 1], passed: n <= 4 };
}

const span = (from, to, cap) => Math.round(Math.min(cap, Math.max(0, to - from)));

export class Lesson {
  constructor(kind, questions, { skill = null, lv = 0, unit = null, target = null, pool = null, ms = BLITZ_MS, now = Date.now() } = {}) {
    Object.assign(this, { kind, skill, lv, unit, target, pool });
    this.items = questions.map((q, slot) => ({ q, slot }));
    this.slots = questions.length;
    this.i = 0;
    this.done = 0;
    this.right = 0;
    this.wrong = 0;
    this.retries = 0;
    this.combo = 0;
    this.best = 0;
    this.log = []; // { skill, lv, ok, ms, retry, hint }
    this.missed = []; // { q, given } – zum Nachlesen am Ende
    this.phase = 'ask'; // ask | feedback | over (nur Probeprüfung: alles beantwortet)
    this.input = '';
    this.pick = null;
    this.ok = null;
    this.praise = '';
    this.hints = 0; // so viele Schritte des Lösungswegs sind als Tipp aufgedeckt
    this.start = now;
    this.maxErr = kind === 'jump' ? 2 : 0;
    this.failed = false;
    this.blitzEnd = kind === 'blitz' ? now + ms : null;
    this.score = 0;
    this.askedAt = now;
    this.answeredAt = null;
    this.activeMs = 0;
  }

  get item() {
    return this.items[Math.min(this.i, this.items.length - 1)];
  }
  get question() {
    return this.item.q;
  }
  /** Wiederholung einer vorher falsch beantworteten Aufgabe? */
  get isRetry() {
    return this.kind !== 'blitz' && this.i >= this.slots;
  }
  get progress() {
    return this.slots ? this.done / this.slots : 0;
  }
  get canSubmit() {
    if (this.phase !== 'ask') return false;
    return this.question.type === 'input' ? this.input !== '' : this.pick !== null;
  }
  /** Lernpfad-Lektion (zählt für die Prognose „Wann bin ich durch?“) */
  get isPath() {
    return this.kind === 'skill' || this.kind === 'review';
  }
  timeLeft(now = Date.now()) {
    return Math.max(0, (this.blitzEnd ?? now) - now);
  }

  /** Ziffernblock: "0"…"9", "," oder "del" */
  key(k) {
    if (this.phase !== 'ask' || this.question.type !== 'input') return;
    let s = this.input;
    if (k === 'del') s = s.slice(0, -1);
    else if (k === ',') {
      if (!s.includes(',')) s = (s || '0') + ',';
    } else {
      if (s.replace(',', '').length >= 10) return;
      const comma = s.indexOf(',');
      if (comma >= 0 && s.length - comma - 1 >= 4) return;
      s = s === '0' ? k : s + k;
    }
    this.input = s;
  }

  choose(p) {
    if (this.phase === 'ask') this.pick = p;
  }

  /** Gibt es in dieser Lektion Tipps? */
  get hasHints() {
    return !NO_HINTS.includes(this.kind);
  }
  /** Schritte, die es zu dieser Aufgabe als Tipp gibt */
  get #hintSteps() {
    return this.hasHints ? hints(this.question) : [];
  }
  get shownHints() {
    return this.#hintSteps.slice(0, this.hints);
  }
  get canHint() {
    return this.phase === 'ask' && this.#hintSteps.length > this.hints;
  }
  /**
   * Nächsten Schritt als Tipp zeigen (null: kein weiterer). Mit Tipp gibt es keinen Bonus für Fehlerfreiheit, die Aufgabe
   * zählt nicht für „richtig in Folge“, erledigt keinen offenen Fehler und geht nicht in Tempo und Verlauf ein.
   */
  hint() {
    if (!this.canHint) return null;
    this.hints++;
    return this.shownHints[this.hints - 1];
  }

  /** Die gegebene Antwort, wie sie auf dem Bildschirm stand */
  get givenText() {
    const q = this.question;
    if (q.type === 'input') return fmtTyping(this.input) + (q.unit ? `\u00a0${q.unit}` : '');
    return q.type === 'tf' ? (this.pick ? 'Stimmt' : 'Stimmt nicht') : q.options[this.pick];
  }

  /**
   * null: nichts zu prüfen · { ok }: Rückmeldung zeigen · { ok, flash }: Blitzrunde, die nächste Aufgabe steht schon da ·
   * { ok, exam: true, end }: Probeprüfung, die nächste Aufgabe steht schon da (end: es war die letzte)
   */
  submit(now = Date.now()) {
    if (!this.canSubmit) return null;
    const q = this.question;
    const ok = E.check(q, q.type === 'input' ? this.input : this.pick);
    const ms = span(this.askedAt, now, ANSWER_CAP);
    this.activeMs += ms;
    this.log.push({ skill: q.skill, lv: q.level, ok, ms, retry: this.isRetry, hint: this.hints > 0 });
    this.answeredAt = now;
    if (!ok) this.missed.push({ q, given: this.givenText });
    if (this.kind === 'exam') return this.#exam(ok, now);
    if (this.kind === 'blitz') {
      this.askedAt = now;
      return this.#blitz(q, ok);
    }
    this.ok = ok;
    this.phase = 'feedback';
    if (ok) {
      this.right++;
      this.done++;
      if (!this.hints) this.combo++;
      this.best = Math.max(this.best, this.combo);
      this.praise = pick(PRAISE);
    } else {
      this.wrong++;
      this.combo = 0;
      if (this.kind === 'jump') {
        this.done++;
        if (this.wrong > this.maxErr) this.failed = true;
      } else if (this.retries < this.slots) {
        this.retries++;
        // Wirklich eine neue Aufgabe: Manche Themen haben auf Stufe 1 nur etwa zehn verschiedene
        const again = E.newQuestion(q.skill, q.level, this.items.map((x) => x.q)) || E.makeQuestion(q.skill, q.level);
        this.items.push({ q: again, slot: this.item.slot });
      } else this.done++;
    }
    return { ok };
  }

  /** Wie in der echten Prüfung: weiter ohne zu verraten, ob es richtig war */
  #exam(ok, now) {
    ok ? this.right++ : this.wrong++;
    this.done++;
    const end = this.i + 1 >= this.items.length;
    if (end) this.phase = 'over';
    else {
      this.i++;
      this.input = '';
      this.pick = null;
      this.askedAt = now;
    }
    return { ok, exam: true, end };
  }

  #blitz(q, ok) {
    if (ok) {
      this.score++;
      this.right++;
    } else this.wrong++;
    this.i++;
    this.input = '';
    this.pick = null;
    if (this.i >= this.items.length - 2 && this.pool) {
      for (const n of E.mixedLesson(this.pool, 20, { forceInput: true })) this.items.push({ q: n, slot: 0 });
    }
    return { ok, flash: ok ? '+1' : q.type === 'tf' ? q.answerText : `= ${q.answerText}` };
  }

  /** Weiter nach der Rückmeldung. true: Lektion ist zu Ende (die letzte Rückmeldung bleibt stehen). */
  next(now = Date.now()) {
    if (this.phase !== 'feedback') return false;
    if (this.failed || this.i + 1 >= this.items.length) return true;
    if (this.answeredAt !== null) this.activeMs += span(this.answeredAt, now, DWELL_CAP);
    this.answeredAt = null;
    this.i++;
    this.phase = 'ask';
    this.input = '';
    this.pick = null;
    this.ok = null;
    this.hints = 0;
    this.askedAt = now;
    return false;
  }

  /** Eine Pause von ms Dauer herausrechnen (App im Hintergrund, Lektion später fortgesetzt). Die Blitzrunde läuft weiter. */
  skip(ms) {
    if (this.kind === 'blitz') return;
    this.askedAt += ms;
    if (this.answeredAt !== null) this.answeredAt += ms;
  }

  /** Aktive Lernzeit bis now. Blitzrunde: die gespielte Zeit. */
  activeTime(now = Date.now()) {
    if (this.blitzEnd !== null) return span(this.start, now, this.blitzEnd - this.start);
    return this.activeMs + (this.phase === 'feedback' && this.answeredAt !== null ? span(this.answeredAt, now, DWELL_CAP) : 0);
  }

  /** Text unter „Nicht ganz“ bzw. bei einer Combo, schon übersetzt */
  get feedbackSub() {
    const q = this.question;
    let sub = '';
    if (q.type === 'tf') sub = this.ok && q.correct === true ? '' : tr(q.answerText);
    else if (!this.ok) sub = tr('Richtig ist: %a', tr(q.answerText));
    if (this.ok && !this.hints && this.combo >= 3) sub = tr(`${this.combo} richtig in Folge!`) + (sub && ` ${sub}`);
    return sub;
  }

  /** Offene Fehler nachführen; liefert, wie viele erledigt sind. Es zählt immer nur der erste Versuch einer Aufgabe. */
  #updateMistakes(S) {
    // Unter Zeitdruck und im Einstufungstest sind Fehler normal
    if (this.kind === 'blitz' || this.kind === 'jump') return 0;
    const first = this.log.filter((a) => !a.retry);
    let fixed = 0;
    // Erst erledigen, dann neue zählen: Was in dieser Lektion falsch war, bleibt offen. In Lektionen zu einem einzigen
    // Thema wird nichts erledigt – dort sind alle Aufgaben von derselben Art, der Fehler wäre gleich wieder vergessen.
    const mixed = this.kind === 'custom' && first.some((a) => a.skill !== first[0].skill);
    if (mixed || ['mistakes', 'train', 'review', 'exam'].includes(this.kind)) {
      for (const a of first) if (a.ok && !a.hint && St.fixMistake(S, a.skill, a.lv)) fixed++;
    }
    // Im Fehler-Training ist ein falsch gelöster Fehler schon gezählt
    if (this.kind !== 'mistakes') for (const a of first) if (!a.ok) St.addMistake(S, a.skill, a.lv);
    return fixed;
  }

  /** Ergebnis in den Fortschritt übernehmen */
  finish(S, now = Date.now(), today = dayStr(new Date(now))) {
    const { kind, slots, log } = this;
    const ms = this.activeTime(now);
    const right = log.filter((e) => e.ok).length;
    const timed = log.filter((e) => !e.hint);
    const clean = this.wrong === 0 && slots >= FULL_LENGTH && kind !== 'blitz' && kind !== 'jump';
    const hinted = log.length - timed.length;
    const perfect = clean && !hinted;
    for (const e of log) St.recordAnswer(S, e.skill, e.ok, e.hint ? null : e.ms, today);
    const fixed = this.#updateMistakes(S);
    const before = St.todayXP(S, today);
    const goal = S.settings.goal;
    const questsBefore = quests(S, today);
    let xp = 10;
    let record = false;
    if (kind === 'skill') {
      St.setSkillLevel(S, this.skill, this.lv);
      S.skills[this.skill].seen = true;
    } else if (kind === 'review') {
      S.reviews[UNITS[this.unit].id] = today;
      xp = 15;
    } else if (kind === 'mistakes') xp = slots < FULL_LENGTH ? 2 * slots : 10;
    else if (kind === 'custom') xp = customXP(S, this.items.map(({ q }) => ({ id: q.skill, lv: q.level })), slots);
    else if (kind === 'blitz') {
      xp = Math.min(20, this.score);
      record = this.score > S.blitzBest;
      S.blitzBest = Math.max(S.blitzBest, this.score);
    } else if (kind === 'exam') {
      const points = Math.round((100 * right) / log.length);
      xp = grade(points).passed ? 20 : 10;
      record = points > S.examBest;
      S.examBest = Math.max(S.examBest, points);
    } else if (kind === 'jump') {
      xp = this.failed ? 5 : 20;
      if (!this.failed) St.completeUnitsBefore(S, this.target, today);
    }
    if (perfect) {
      xp += 5;
      S.perfect++;
    }
    St.addDay(S, { xp, n: 1, c: right, t: log.length, ms, rt: timed.reduce((s, e) => s + e.ms, 0), rn: timed.length, p: this.isPath ? 1 : 0 }, today);
    S.comboBest = Math.max(S.comboBest, this.best);
    S.hours[new Date(now).getHours()]++;
    const after = St.todayXP(S, today);
    const questsNow = quests(S, today);
    const questsNew = questsNow.filter((q, i) => q.done && !questsBefore[i].done);
    const achievements = St.newAchievements(S, today);
    S.updatedAt = now;
    return {
      kind, xp, perfect, right, answered: log.length, ms, lv: this.lv, skill: this.skill, unit: this.unit, target: this.target,
      failed: this.failed, score: this.score, record, blitzBest: S.blitzBest, examBest: S.examBest, slots, missed: this.missed, tips: clean ? hinted : 0,
      topics: new Set(log.map((e) => e.skill)).size,
      streakStarted: before === 0 && after > 0, goalReached: before < goal && after >= goal, fixed, achievements,
      // Tagesaufgaben: in dieser Lektion geschafft, und ob damit alle drei fertig sind
      quests: questsNew, questsDone: questsNew.length > 0 && questsNow.every((q) => q.done),
      accuracy: log.length ? Math.round((100 * right) / log.length) : 0, today,
    };
  }
}

// ---------- Lektionen bauen ----------
export function skillLesson(id, s, opts = {}) {
  const lv = Math.min(St.skillLv(s, id) + 1, LEVELS);
  return new Lesson('skill', E.skillLesson(id, lv), { ...opts, skill: id, lv, unit: SKILLS[id].unit });
}

export function reviewLesson(unit, opts = {}) {
  const earlier = UNITS.slice(0, unit).flatMap((u) => u.skills.map((x) => x.id));
  return new Lesson('review', E.reviewLesson(unit, 10, earlier), { ...opts, unit });
}

export function practiceLesson(id, s, opts = {}) {
  const lv = Math.max(1, Math.min(St.skillLv(s, id), LEVELS));
  return new Lesson('practice', E.skillLesson(id, lv), { ...opts, skill: id, unit: SKILLS[id].unit });
}

export const jumpLesson = (target, from, opts = {}) => new Lesson('jump', E.jumpLesson(Math.min(from, target - 1), target), { ...opts, target });

/** Gemischtes Training (null: noch nichts gelernt) */
export function dailyLesson(s, opts = {}) {
  const pool = trainPool(s, LEVELS, opts.today);
  return pool.length ? new Lesson('train', E.mixedLesson(pool, 10), opts) : null;
}

export function blitzLesson(s, opts = {}) {
  const pool = trainPool(s, 2, opts.today);
  return pool.length ? new Lesson('blitz', E.mixedLesson(pool, 30, { forceInput: true }), { ...opts, pool }) : null;
}

/** Probeprüfung über alle begonnenen Themen auf der Stufe, die geschafft ist (null: noch zu wenig gelernt) */
export function examLesson(s, opts = {}) {
  const ids = St.startedSkills(s);
  if (ids.length < EXAM_TOPICS) return null;
  return new Lesson('exam', E.examLesson(ids.map((id) => ({ id, lv: Math.min(LEVELS, St.skillLv(s, id)) })), EXAM_LENGTH), opts);
}

/** Fehler-Training: je offenem Fehler eine neue Aufgabe derselben Art, höchstens 10 (null: nichts offen) */
export function mistakesLesson(s, opts = {}) {
  const qs = E.mistakeLesson(St.mistakeKinds(s), 10);
  return qs.length ? new Lesson('mistakes', qs, opts) : null;
}

/** Eigenes Training mit einer Auswahl aus custom.js (null: nichts davon ist begonnen) */
export function customLesson(s, choice, opts = {}) {
  const c = readChoice(choice, s);
  return c && new Lesson('custom', E.customLesson(choicePool(s, c), c.count), opts);
}

/** Gewichteter Pool fürs Training: Schwächen und lange nicht Geübtes kommen öfter dran. */
export function trainPool(s, cap = LEVELS, today = dayStr()) {
  return St.startedSkills(s).map((id) => {
    const k = s.skills[id];
    const acc = St.currentAcc(k) ?? 0.6;
    const days = k.last && dayNumber(k.last) !== null ? Math.min(14, Math.max(0, dayNumber(today) - dayNumber(k.last))) : 7;
    return { id, lv: Math.max(1, Math.min(cap, k.lv)), w: 1 + 3 * (1 - acc) + days / 7 };
  });
}
