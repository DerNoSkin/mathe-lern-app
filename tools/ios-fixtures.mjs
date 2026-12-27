// Erzeugt Vergleichsdaten für die Swift-Version (ios/KopfkapitalCore):
// Mit festem Seed liefert jeder Generator in JavaScript und Swift exakt dieselben Aufgaben.
// Vorher `node tools/ios-lang.mjs` laufen lassen, damit die Wörterbücher der iPhone-App stimmen.
// Aufruf: node tools/ios-fixtures.mjs [ausgabe.json]
//         RAW=24 Q=16 node tools/ios-fixtures.mjs /tmp/gross.json   (mehr Seeds)
import { readFileSync, writeFileSync } from 'node:fs';
import { setSeed, addDays, rand } from '../js/util.js';
import { SKILLS, UNITS, LEVELS, NODES } from '../js/curriculum/index.js';
import { makeQuestion, skillLesson, reviewLesson, mixedLesson, jumpLesson, examLesson, customLesson } from '../js/engine.js';
import { hints } from '../js/hints.js';
import * as St from '../js/state.js';
import * as L from '../js/lesson.js';
import * as C from '../js/custom.js';
import * as Sta from '../js/stats.js';
import { plan as plan2 } from '../js/sync.js';
import { search, formulas, WORDS } from '../js/search.js';
import { quests, questDays, questText } from '../js/quests.js';
import { lastWeek, isFresh, weekReview } from '../js/week.js';
import * as T from '../js/i18n.js';
import { allTexts, file as langFile } from './ios-lang.mjs';

const OUT = process.argv[2] || new URL('../ios/KopfkapitalCore/Tests/KopfkapitalCoreTests/Fixtures/parity.json', import.meta.url);
const RAW = Number(process.env.RAW || 8);
const Q = Number(process.env.Q || 6);

const num = (x) => (Number.isFinite(x) ? x : null);
const strip = (q) => {
  const { id, ...rest } = q;
  return rest;
};

const raw = [];
const questions = [];
const lessons = [];

for (const id of Object.keys(SKILLS)) {
  for (let lv = 1; lv <= LEVELS; lv++) {
    for (let seed = 1; seed <= RAW; seed++) {
      setSeed(seed * 7919 + lv);
      const r = SKILLS[id].gen(lv);
      raw.push({ skill: id, lv, seed: seed * 7919 + lv, r: { ...r, a: r.a === undefined ? undefined : num(r.a), wrong: r.wrong?.map(num) } });
    }
    for (let seed = 1; seed <= Q; seed++) {
      const s = 100000 + seed * 104729 + lv;
      setSeed(s);
      const q = makeQuestion(id, lv);
      questions.push({ skill: id, lv, seed: s, q: strip(q), hints: hints(q) });
    }
  }
}

const ids = Object.keys(SKILLS);
for (let k = 0; k < 6; k++) {
  const id = ids[(k * 7) % ids.length];
  const lv = (k % LEVELS) + 1;
  setSeed(5000 + k);
  lessons.push({ kind: 'skill', skill: id, lv, seed: 5000 + k, qs: skillLesson(id, lv).map(strip) });
}
for (let u = 0; u < UNITS.length; u++) {
  const earlier = UNITS.slice(0, u).flatMap((x) => x.skills.map((s) => s.id));
  setSeed(6000 + u);
  lessons.push({ kind: 'review', unit: u, earlier, seed: 6000 + u, qs: reviewLesson(u, 10, earlier).map(strip) });
}
{
  const pool = ids.slice(0, 9).map((id, i) => ({ id, lv: (i % 3) + 1, w: 1 + (i % 4) }));
  setSeed(7000);
  lessons.push({ kind: 'mixed', pool, seed: 7000, qs: mixedLesson(pool, 10).map(strip) });
}
{
  const pool = ids.slice(0, 23).map((id, i) => ({ id, lv: (i % 3) + 1, w: 1 }));
  setSeed(7500);
  lessons.push({ kind: 'exam', pool, seed: 7500, qs: examLesson(pool).map(strip) });
}
// Eigenes Training: auch eine Auswahl, in der einem Thema die verschiedenen Aufgaben ausgehen
for (const [seed, list, count] of [[7600, ids.slice(0, 7), 20], [7601, ids, 10], [7602, ['r72', 'add'], 30], [7603, ['r72'], 30]]) {
  const pool = list.map((id, i) => ({ id, lv: id === 'r72' ? 1 : (i % 3) + 1, w: 1 }));
  setSeed(seed);
  lessons.push({ kind: 'custom', pool, count, seed, qs: customLesson(pool, count).map(strip) });
}
for (const [from, target] of [[0, 2], [0, 4], [3, 7]]) {
  if (target > UNITS.length) continue;
  setSeed(8000 + target);
  lessons.push({ kind: 'jump', from, target, seed: 8000 + target, qs: jumpLesson(from, target).map(strip) });
}
setSeed(null);

// Lehrplan-Texte (Titel, Beschreibungen, Lernkarten) zum Abgleich der Swift-Kopie
const meta = UNITS.map((u) => ({
  id: u.id,
  title: u.title,
  desc: u.desc,
  color: u.color,
  skills: u.skills.map((s) => ({ id: s.id, title: s.title, sym: s.sym ?? null, icon: s.icon ?? null, desc: s.desc, card: s.card })),
}));

// Suche: alle Titel und Stichwörter, dazu Wörter von den Karten und alles, was Menschen sonst so tippen
const show = (pieces) => pieces.map(([t, hit]) => (hit ? `⟦${t}⟧` : t)).join('');
const cardWords = [...new Set(JSON.stringify(meta).split(/[\s"\\*[\]{}]+/))].filter((w) => w.length > 1).filter((_, i) => i % 9 === 0);
const TYPED = ['', '  ', 'x', '*', '·', '%', '−', '-', '(', '"', '„', '?', '...', 'ⁿ', '€', '#', 'a', 'ae', 'ss', 'zi', 'Zins', 'ZINSEN', 'zinsen ', '5', '72', '72er', '72er-Regel', '1200', '1.200', '36000', '1,19',
  '19%', '19 %', '19\u00a0%', 'p.a.', 'waehrung', 'Wa\u0308hrung', 'gross', 'größe', 'Prozentsätze', 'prozentsaetze', 'Zinseszinseffekt', 'Kontokorrentzinsen', 'US-Dollar', 'a-b-c', 'Einheit 7', 'Wie berechne ich den Grundwert?',
  'wie viel', 'Monatszinsen berechnen', 'fremdwährung in euro', 'Euro in Fremdwährung', 'brutto netto', 'Dividende Devisen', 'Kredit Raten', 'Quantenphysik', 'asdf', '😀 Zins 😀', '**', '<b>', "'Rabatt'!", 'zins'.repeat(30)];
const found = [...new Set([...meta.flatMap((u) => [u.title, ...u.skills.map((s) => s.title)]), ...Object.values(WORDS).flat(), ...cardWords, ...TYPED])]
  .map((q) => ({ q, hits: search(q).map((h) => `${h.id} ${h.kind} ${show(h.title)} | ${show(h.text)}`) }));

writeFileSync(OUT, JSON.stringify({ raw, questions, lessons, meta, words: WORDS, search: found, formulas: formulas().flatMap((g) => g.topics.map((t) => [String(g.unit), t.id, ...t.formulas])) }));
console.log(`${raw.length} Rohaufgaben, ${questions.length} Aufgaben, ${lessons.length} Lektionen, ${found.length} Suchen → ${OUT}`);

// ---------- Fortschritt: gespielte Tage, Statistik und Abgleich ----------
// Swift spielt dieselben Lektionen nach (WebParityTests.swift) und muss auf denselben Stand kommen.
const FULL = !process.argv[2];
if (FULL || process.env.STATE) {
  const START = '2026-03-02';
  // 9 Stellen: 29/32 = 0,90625 rundet JavaScript bei vieren anders als C
  const f = (x) => (x === null || x === undefined ? '-' : Number(x).toFixed(9));
  const shield = (s, today) => {
    const i = St.streakInfo(s, today);
    return `shield ${i.run} ${i.have} ${i.next} ${i.earned ? 1 : 0} ${i.best} ${i.saved.join(',')}`;
  };
  const per = (p) => [p.xp, p.lessons, p.answers, p.correct, p.ms, p.rt, p.rn, p.path, p.activeDays, p.days, f(p.accuracy), f(p.avgMs)].join(' ');

  /** Tagesaufgaben eines Tages und Rückblick auf eine Woche */
  const questLine = (s, day) => `${day} ` + quests(s, day).map((q, i) => `${questText(q, i % 2 === 1)} ${q.kind} ${q.value}/${q.goal} ${q.done ? 1 : 0}`).join(' ; ');
  const weekLine = (s, today) => {
    const from = lastWeek(s, today);
    if (!from) return `${today} -`;
    const w = weekReview(s, from);
    const t = w.topic;
    const about = !t ? '-' : t.better ? `besser ${t.id} ${t.title} ${t.unit} ${f(t.early.acc)} ${f(t.recent.acc)} ${f(t.early.ms)} ${f(t.recent.ms)}` : `stark ${t.id} ${t.title} ${t.unit} ${f(t.acc)} ${t.answers}`;
    return `${today} ${isFresh(from, today) ? 1 : 0} ${from} ${w.to} | ${per(w.now)} | ${w.before ? per(w.before) : '-'} | ${about} | ${w.title} ${w.text}`;
  };

  /** Alle Kennzahlen als Textzeilen, damit sie sich leicht vergleichen lassen */
  const report = (s, today) => {
    const out = [];
    for (const r of ['week', 'month', 'all']) {
      const x = Sta.summary(s, r, today);
      out.push(`summary ${r} ${x.from} | ${per(x.now)} | ${x.before ? per(x.before) : '-'}`);
      out.push(`series ${r} ` + Sta.series(s, r, today).map((p) => `${p.id} ${p.label} ${p.detail} ${p.current ? 1 : 0} ${per(p.stats)}`).join(' ; '));
    }
    const i = Sta.improvement(s);
    out.push(i ? `improvement ${i.earlyFrom} ${i.earlyTo} ${i.recentFrom} ${i.recentTo} | ${per(i.early)} | ${per(i.recent)}` : 'improvement -');
    out.push('trends ' + Sta.skillTrends(s).map((t) => `${t.id} ${f(t.early.acc)} ${f(t.early.ms)} ${f(t.recent.acc)} ${f(t.recent.ms)}`).sort().join(' ; '));
    out.push('skills ' + Sta.skillStats(s).map((x) => `${x.id} ${x.lv} ${x.answers} ${f(x.acc)} ${x.basis} ${f(x.avgMs)}`).join(' ; '));
    out.push('weak ' + Sta.weaknesses(s).map((x) => f(x.acc) + ' ' + x.answers).join(' ') + ' strong ' + Sta.strengths(s).map((x) => f(x.acc) + ' ' + x.answers).join(' '));
    out.push('units ' + Sta.unitStats(s).map((u) => `${u.answers} ${f(u.acc)} ${f(u.avgMs)} ${f(u.progress)}`).join(' ; '));
    const p = Sta.pathStats(s);
    out.push(`path ${p.lessonsDone} ${p.lessonsTotal} ${p.mastered} ${p.started} ${p.unitsDone} ${p.reviewsDone} ${p.levels.join(' ')}`);
    const c = Sta.forecast(s, today);
    out.push(c ? `forecast ${c.remaining} ${f(c.perDay)} ${f(c.daysPerWeek)} ${c.learnDays} ${c.calendarDays} ${c.finish} ${c.measured ? 1 : 0}` : 'forecast -');
    const r = Sta.records(s);
    const rec = (x) => (x ? `${x.day} ${x.value}` : '-');
    out.push(`records ${r.bestStreak} ${rec(r.bestXP)} ${rec(r.mostAnswers)} ${rec(r.longestTime)} ${rec(r.fastestDay)} ${r.comboBest} ${r.blitzBest} ${r.perfect} ${r.totalMs} ${r.totalAnswers} ${r.activeDays} ${r.examBest} ${r.questDays}`);
    out.push('quests ' + questLine(s, today));
    out.push('week ' + weekLine(s, today));
    out.push('parts ' + Sta.dayParts(s).map((x) => x.lessons).join(' '));
    out.push('calendar ' + Sta.calendar(s, 16, today).flat().map((d) => `${d.id} ${d.xp} ${d.level} ${d.future ? 1 : 0}`).join(' ; '));
    out.push(`basics ${St.totalXP(s)} ${St.lessonsDone(s)} ${f(St.accuracy(s))} ${St.streak(s, today)} ${St.bestStreak(s)} ${St.currentNode(s)} ${St.currentUnit(s)} ${St.openMistakes(s)} ${s.examBest}`);
    out.push(shield(s, today));
    out.push('custom ' + C.presets(s, today).map((x) => {
      const c = C.makeChoice(s, new Set(x.skills), 20, 'easy');
      return `${x.id} ${x.skills.join(',')} ${C.choiceName(s, c)} ${C.choiceXP(s, c)}`;
    }).join(' ; ') + ` | ${C.firstChoice(s).skills.join(',')}`);
    return out;
  };

  const KINDS = ['skill', 'skill', 'skill', 'train', 'skill', 'mistakes', 'blitz', 'practice', 'exam'];
  /** Eine Lektion nach Drehbuch spielen: seed legt Aufgaben, Fehler und Zeiten fest */
  const play = (s, step) => {
    const now = new Date(+step.day.slice(0, 4), +step.day.slice(5, 7) - 1, +step.day.slice(8), step.hour).getTime();
    setSeed(step.seed);
    const opts = { now, today: step.day };
    const node = NODES[St.currentNode(s)];
    let l = null;
    if (step.kind === 'jump') l = L.jumpLesson(2, St.currentUnit(s), opts);
    else if (step.kind === 'train') l = L.dailyLesson(s, opts);
    else if (step.kind === 'mistakes') l = L.mistakesLesson(s, opts);
    else if (step.kind === 'blitz') l = L.blitzLesson(s, opts);
    else if (step.kind === 'exam') l = L.examLesson(s, opts);
    else if (step.kind === 'custom') {
      const list = C.presets(s, step.day);
      if (list.length) l = L.customLesson(s, C.makeChoice(s, new Set(list[step.seed % list.length].skills), C.COUNTS[step.seed % 3], C.MODES[(step.seed >> 1) % 3].id), opts);
    } else if (step.kind === 'practice' && St.startedSkills(s).length) l = L.practiceLesson(St.startedSkills(s)[0], s, opts);
    if (!l) l = node.type === 'skill' ? L.skillLesson(node.skill, s, opts) : L.reviewLesson(node.unit, opts);
    let t = now;
    for (let k = 0; k < 60; k++) {
      const q = l.question;
      const ok = (k * 7 + step.seed) % step.miss !== 0;
      // Jede dritte Aufgabe mit Tipp, abwechselnd einer oder zwei
      if (step.hint && (k + step.seed) % 3 === 0) for (let n = 0; n <= k % 2; n++) l.hint();
      if (q.type === 'input') for (const c of ok ? String(q.answer).replace('.', ',') : '9999999') l.key(c);
      else l.choose(ok ? q.correct : q.type === 'tf' ? !q.correct : (q.correct + 1) % q.options.length);
      t += 1500 + ((k * 977 + step.seed) % 9000);
      const r = l.submit(t);
      if (r.exam) {
        if (r.end) break;
        continue;
      }
      if (r.flash !== undefined) {
        if (l.timeLeft(t) <= 0) break;
        continue;
      }
      t += 800;
      if (l.next(t)) break;
    }
    const r = l.finish(s, t, step.day);
    setSeed(null);
    return `${r.kind} ${r.xp} ${r.perfect ? 1 : 0} ${r.right}/${r.answered} ${r.ms} ${r.failed ? 1 : 0} ${r.score} ${r.streakStarted ? 1 : 0} ${r.goalReached ? 1 : 0} ${r.fixed} ${r.accuracy} ${r.examBest} ${r.missed.map((m) => m.given.replaceAll(' ', '_')).join('|')} ${r.achievements.map((a) => a.id).join(',')} ${r.quests.map((q) => q.kind + q.goal).join(',')} ${r.questsDone ? 1 : 0}`;
  };
  const plan = (n, seed, day0, gap, miss, kinds = KINDS) => {
    const steps = [];
    let day = day0;
    for (let k = 0; k < n; k++) {
      steps.push({ kind: k === 0 && seed % 2 ? 'jump' : kinds[(k + seed) % kinds.length], seed: seed * 1000 + k, day, hour: 6 + ((k * 5 + seed) % 16), miss });
      if (k % gap === gap - 1) day = addDays(day, 1 + (k % 5 === 4 ? 2 : 0));
    }
    return steps;
  };
  const body = (s) => ({ ...St.compact(s), updatedAt: 0 }); // hängt von der Zeitzone ab

  const runs = [];
  for (const [n, seed, gap, miss, kinds, hint] of [[9, 1, 2, 5], [40, 2, 3, 6], [90, 3, 2, 9], [150, 4, 1, 4], [60, 8, 1, 5, ['skill', 'custom', 'skill', 'skill', 'custom']], [60, 8, 2, 12, , true]]) {
    const s = St.defaultState(START);
    const steps = plan(n, seed, START, gap, miss, kinds).map((x) => ({ ...x, hint }));
    const results = steps.map((x) => play(s, x));
    const today = addDays(steps.at(-1).day, seed % 3);
    runs.push({ start: START, steps, results, today, state: body(s), report: report(s, today) });
  }

  // Abgleich: gemeinsamer Stand, danach lernen beide Geräte getrennt weiter
  const syncs = [];
  for (const [seed, both] of [[5, true], [6, false], [7, true]]) {
    const base = St.defaultState(START);
    plan(12, seed, START, 3, 5).forEach((x) => play(base, x));
    const a = St.normalize(St.compact(base));
    const b = St.normalize(St.compact(base));
    const day = addDays(START, 9);
    plan(3, seed + 10, day, 2, 4).forEach((x) => play(a, x));
    if (both) plan(4, seed + 20, day, 2, 7).forEach((x) => play(b, x));
    a.updatedAt = 2000;
    b.updatedAt = both ? 3000 : 1000;
    base.updatedAt = 1000;
    if (seed === 7) {
      a.settings.goal = 50;
      b.settings.sound = false;
    }
    syncs.push({ base: St.compact(base), a: St.compact(a), b: St.compact(b), merged: St.compact(St.merge(a, b)), ab: St.compact(St.mergeSync(a, b, base)), ba: St.compact(St.mergeSync(b, a, base)) });
  }
  // Eine Runde Abgleich: gleicher Ausgangspunkt, gleiche Datei, gleiches Ergebnis
  const plans = [];
  const one = (local, file, rec) => {
    const p = plan2(local, file, rec, 'neu');
    plans.push({ local: St.compact(local), file, rec, state: St.compact(p.state), out: p.file, next: p.rec });
    return p;
  };
  for (const { a, b, base } of syncs.map((x) => ({ a: St.normalize(x.a), b: x.b, base: x.base }))) {
    a.settings.reminder = true;
    const file = (acks) => ({ app: 'kopfkapital', v: 1, acks, state: b });
    const rec = { device: 'web', ack: 'w1', base, push: null };
    one(a, null, { device: 'web', ack: null, base: null, push: null });
    one(a, file({ web: 'w1', phone: 'p1' }), rec);
    one(a, file({ web: 'w0' }), rec);
    one(a, file({ web: 'w2' }), { ...rec, push: { id: 'w2', state: base } });
    const p = one(a, file({ web: 'w1' }), rec);
    // Gleich danach noch einmal: nichts mehr zu tun
    one(p.state, p.file, p.rec);
  }
  const file = new URL('../ios/KopfkapitalCore/Tests/KopfkapitalCoreTests/Fixtures/progress.json', import.meta.url);
  // Serienschutz: zufällige Muster aus Lerntagen (x) und Lücken (.), das letzte Zeichen ist heute
  const streaks = [];
  setSeed(4711);
  for (let k = 0; k < 250; k++) {
    const pattern = Array.from({ length: 1 + Math.floor(rand() * 45) }, () => (rand() < 0.8 + (k % 5) * 0.04 ? 'x' : '.')).join('');
    const s = St.defaultState(START);
    [...pattern].forEach((c, i) => c === 'x' && St.addDay(s, { xp: 10, n: 1 }, addDays(START, i)));
    streaks.push({ pattern, out: shield(s, addDays(START, pattern.length - 1)) });
  }
  // Tagesaufgaben und Wochenrückblicke: zufällige Lerntage über anderthalb Jahre, dazu ein Tag in der Zukunft (Uhr verstellt)
  const habits = [];
  setSeed(815);
  for (let k = 0; k < 6; k++) {
    const n = (max) => Math.floor(rand() * max);
    const from = addDays(START, 7 * k + k);
    const s = St.defaultState(from);
    const days = k === 0 ? 0 : k === 1 ? 5 : 540;
    for (let d = 0; d < days; d++) {
      if (rand() < 0.15 + k * 0.12 || n(30) === 0) d += n(12); // auch ganze Wochen Pause
      const t = 5 + n(45);
      St.addDay(s, { xp: 5 + n(65), n: 1 + n(6), c: t - n(Math.ceil(t / 3)), t, ms: 30000 + n(500000), rt: t * (3000 + n(6000)), rn: t, p: n(4) }, addDays(from, d));
    }
    if (k > 1) St.addDay(s, { xp: 90, n: 9, c: 60, t: 60, ms: 900000 }, '2031-05-05');
    for (const id of ids.slice(0, 5 * k)) {
      const list = () => Array.from({ length: 10 }, () => 2 * (20 + n(80)) + (rand() < 0.85 ? 1 : 0));
      const t = 6 + n(50);
      s.skills[id] = { ...St.newSkill(), lv: 1 + n(3), t, c: t - n(4), last: addDays(from, n(560)), ms: t * 5000, k: t, e: list(), r: list() };
    }
    const at = [...Array.from({ length: k ? 400 : 60 }, (_, d) => addDays(from, d)), '0001-01-01', '1969-12-31', '1970-01-01', '2028-02-29', '2031-05-05', '9999-12-31'];
    habits.push({ state: St.compact(s), quests: at.map((d) => questLine(s, d)), days: questDays(s), weeks: Array.from({ length: k ? 84 : 3 }, (_, w) => weekLine(s, addDays(from, 7 * w + (w % 7)))) });
  }
  setSeed(null);
  writeFileSync(file, JSON.stringify({ runs, syncs, plans, streaks, habits }));
  console.log(`${runs.length} Lernstände, ${syncs.length + plans.length} Abgleiche → ${file.pathname}`);
}

// ---------- Sprachen: dieselben Texte müssen in beiden Apps gleich übersetzt werden ----------
if (FULL) {
  const texts = [...(await allTexts(400)).values()].map((x) => x.ex);
  const long = ['de', 'en', 'pl'];
  const EXTRA = ['', '5', '12 %', '12\u00a0%', '1.250 €', '0,5 %', '−3.400,75 €', '1.234.567,89 €', '100 USD', '100 USDX', '1 Tag', '1 Tag, 1 Monat', '21 Tage', '1.001 Tage', '2,5 Jahre', '01.02.', '31.12. bis 05.01.', '7 · 8 = 56',
    '(· 3) : 4', '360 : 12 · 3', '… €', '7 · … = 56 €', '= … %', '15 ct', '15 ct · 3', '250 XP', 'Antwort: 12 %', 'Antwort: Stimmt', 'Stimmt nicht – richtig ist 1.250 €', 'Stimmt nicht – richtig ist Briefkurs', 'Das gibt es nicht 5 €', '😀 5 €', '1.2.3', '1,2,3', '12.345,6.7',
    '10:05', '100 %/5', '1 Teil von 3 Teilen', '11 Tage', '1 Tagesziel', '0,1 Prozentpunkte', '1 Prozentpunkt', '5 % − 4 % = … Prozentpunkt', '… Monat', '… Tagesziel', '2 · … Tag'];
  const list = [...new Set([...texts, ...EXTRA])];
  const samples = list.map((de) => [de]);
  const cards = {};
  const days = ['2026-01-05', '2026-12-31', '2027-03-08', '2028-02-29', '2026-05-01', '2026-09-20', '2026-10-10'];
  for (const id of long) {
    T.useLang(id, id === 'de' ? null : JSON.parse(readFileSync(langFile(id), 'utf8')));
    if (id !== 'de') list.forEach((de, k) => samples[k].push(T.tr(de)));
    const q = [...new Set([...found.map((x) => x.q).filter((_, i) => i % 7 === 0), ...TYPED, ...Object.values(T.extra('words') ?? {}).flat(), ...UNITS.flatMap((u) => [T.tr(u.title), ...u.skills.map((x) => T.tr(x.title))]), '36,000', '36 000', '1 200', '€1,234', 'how do i calculate interest', 'jak obliczyć odsetki', 'ŻÓŁĆ'])];
    cards[id] = {
      missing: [...T.missing],
      dates: days.map((d) => [T.shortDate(d), T.shortDateYear(d), T.longDate(d), T.monthDate(d), T.dayName(d), T.dayShort(d), T.monthName(+d.slice(5, 7))]),
      numbers: [0, 5, 1234, 1234567, 0.5, 1234.25].map((n) => T.num(n)),
      counts: [0, 1, 2, 5, 12, 22, 1000].map((n) => T.count(n, 'Aufgabe', 'Aufgaben')),
      times: [0, 45000, 60000, 3600000, 3900000, 7500000].map((ms) => T.duration(ms)).concat([0, 6400, 12345].map((ms) => T.seconds(ms))),
      typing: ['', '0,', '1250', '1250,5', '1234567,891'].map((x) => T.typing(x)),
      spoken: ['**Zinsen** · 100 : 12', 'K × p ÷ 100', 'a − b ≈ c → d', 'qⁿ', 'K₁ · K₂'].map((x) => T.spoken(x)),
      search: q.map((x) => ({ q: x, hits: search(x).map((h) => `${h.id} ${h.kind} ${show(h.title)} | ${show(h.text)}`) })),
      formulas: formulas().flatMap((g) => g.topics.map((t) => [String(g.unit), t.id, ...t.formulas])),
    };
  }
  T.useLang('de');
  writeFileSync(new URL('../ios/KopfkapitalCore/Tests/KopfkapitalCoreTests/Fixtures/lang.json', import.meta.url), JSON.stringify({ samples, days, cards }));
  console.log(`${samples.length} Texte in ${long.length} Sprachen`);
}
