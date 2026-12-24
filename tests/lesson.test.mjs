// Tests für den Ablauf einer Lektion und die Statistik. Dass Web-App und iPhone-App auf denselben Stand kommen,
// prüft zusätzlich WebParityTests.swift mit den Daten aus tools/ios-fixtures.mjs.
import test from 'node:test';
import assert from 'node:assert/strict';
import * as St from '../js/state.js';
import * as L from '../js/lesson.js';
import * as Sta from '../js/stats.js';
import { singular, duration, seconds, wholePercent, addDays } from '../js/util.js';
import { SKILLS, UNITS } from '../js/curriculum/index.js';

const answer = (l, ok) => {
  const q = l.question;
  if (q.type === 'input') for (const c of ok ? String(q.answer).replace('.', ',') : '9999999') l.key(c);
  else l.choose(ok ? q.correct : q.type === 'tf' ? !q.correct : (q.correct + 1) % q.options.length);
};
/** Lektion bis zum Ende spielen; wrong: Nummern der falsch beantworteten Aufgaben */
const play = (l, wrong = [], t = l.start) => {
  for (let k = 0; ; k++) {
    answer(l, !wrong.includes(k));
    l.submit((t += 2000));
    if (l.next((t += 1000))) return t;
  }
};

test('Fehlerfreie Lektion: 15 XP, Stufe, Serie, erster Erfolg', () => {
  const s = St.defaultState();
  const l = L.skillLesson('add', s);
  const r = l.finish(s, play(l));
  assert.equal(r.xp, 15);
  assert.ok(r.perfect && r.streakStarted && !r.goalReached);
  assert.equal(r.accuracy, 100);
  assert.deepEqual(r.achievements.map((a) => a.id), ['first']);
  assert.equal(St.skillLv(s, 'add'), 1);
  assert.equal(s.skills.add.k, 8);
  assert.equal(s.skills.add.ms, 16000);
  assert.equal(s.comboBest, 8);
  assert.equal(s.hours.reduce((a, b) => a + b), 1);
});

test('Falsches kommt als wirklich neue Aufgabe am Ende wieder und zählt als offener Fehler', () => {
  const s = St.defaultState();
  const l = L.skillLesson('add', s);
  const t = play(l, [2]);
  assert.equal(l.items.length, 9);
  const texts = l.items.map((x) => x.q.prompt + x.q.story + (x.q.claim || ''));
  assert.equal(new Set(texts).size, 9);
  assert.equal(l.log.at(-1).retry, true);
  const r = l.finish(s, t);
  assert.equal(r.xp, 10);
  assert.equal(St.openMistakes(s), 1);
  const m = L.mistakesLesson(s);
  assert.equal(m.slots, 1);
  const done = m.finish(s, play(m));
  assert.equal(done.fixed, 1);
  assert.equal(done.xp, 2);
  assert.equal(St.openMistakes(s), 0);
  assert.equal(L.mistakesLesson(s), null);
});

test('Einstufungstest: dritter Fehler beendet ihn, bestanden schaltet er frei', () => {
  const s = St.defaultState();
  const a = L.jumpLesson(3, 0);
  play(a, [0, 1, 2]);
  assert.ok(a.failed);
  assert.equal(a.log.length, 3);
  assert.equal(a.finish(s).xp, 5);
  const b = L.jumpLesson(3, 0);
  const r = b.finish(s, play(b, [1]));
  assert.equal(r.xp, 20);
  assert.equal(St.currentUnit(s), 3);
});

test('Blitzrunde: Punkte, Nachschub, Spielzeit höchstens 60 Sekunden', () => {
  const s = St.defaultState();
  St.setSkillLevel(s, 'add', 2);
  const l = L.blitzLesson(s, { now: 1e12 });
  for (let k = 0; k < 45; k++) {
    answer(l, k !== 3);
    const r = l.submit(1e12 + (k + 1) * 1000);
    assert.equal(r.flash, k !== 3 ? '+1' : r.flash);
  }
  assert.ok(l.items.length > 45);
  assert.equal(l.timeLeft(1e12 + 45000), 15000);
  const r = l.finish(s, 1e12 + 90000);
  assert.equal(r.score, 44);
  assert.equal(r.xp, 20);
  assert.equal(r.ms, 60000);
  assert.ok(r.record);
});

test('Eingabe: Nullen, Komma, Länge', () => {
  const l = L.skillLesson('add', St.defaultState());
  const type = (keys) => {
    l.input = '';
    for (const k of keys) l.key(k);
    return l.input;
  };
  assert.equal(type(['0', '5']), '5');
  assert.equal(type([',', '5', ',']), '0,5');
  assert.equal(type([...'12345678901']), '1234567890');
  assert.equal(type(['1', ',', '1', '2', '3', '4', '5']), '1,1234');
  assert.equal(type(['7', 'del', 'del']), '');
  assert.equal(l.submit(), null);
});

test('Zeit: weggelegtes Handy verfälscht die Statistik nicht', () => {
  const s = St.defaultState();
  const l = L.skillLesson('add', s, { now: 0 });
  answer(l, true);
  l.submit(3600000);
  assert.equal(l.log[0].ms, L.ANSWER_CAP);
  l.next(7200000);
  assert.equal(l.activeTime(7200000), L.ANSWER_CAP + L.DWELL_CAP);
});

test('Statistik eines leeren Standes', () => {
  const s = St.defaultState('2026-12-20');
  const x = Sta.summary(s, 'week', '2026-12-22');
  assert.equal(x.now.accuracy, null);
  assert.equal(x.before, null);
  assert.equal(Sta.series(s, 'all', '2026-12-22').length, 4);
  assert.equal(Sta.improvement(s), null);
  assert.equal(Sta.forecast(s, '2026-12-22').remaining, 147);
  assert.deepEqual(Sta.skillTrends(s), []);
  assert.equal(Sta.records(s).bestXP, null);
  St.completeUnitsBefore(s, UNITS.length);
  assert.equal(Sta.forecast(s, '2026-12-22'), null);
  assert.equal(Sta.pathStats(s).fraction, 1);
});

test('Zeitraum davor nur, wenn es ihn gab', () => {
  const s = St.defaultState('2026-12-01');
  for (let k = 0; k < 20; k++) s.days[addDays('2026-12-01', k)] = { ...St.newDay(), xp: 10, n: 1, c: 6, t: 8, ms: 60000 };
  const w = Sta.summary(s, 'week', '2026-12-20');
  assert.equal(w.now.answers, 56);
  assert.equal(w.before.answers, 56);
  assert.equal(Sta.summary(s, 'month', '2026-12-20').before, null);
  assert.equal(Sta.improvement(s).earlyTo, '2026-12-05');
});

test('Texte: Einzahl, Dauer, Sekunden, Prozent', () => {
  assert.equal(singular('nach 1 Monate und 21 Tage, 1 Tage'), 'nach 1 Monat und 21 Tage, 1 Tag');
  assert.equal(singular('0,1 Prozentpunkte, 1 Tagen, 11 Jahre'), '0,1 Prozentpunkte, 1 Tagen, 11 Jahre');
  assert.equal(duration(45400), '45\u00a0Sek.');
  assert.equal(duration(3900000), '1\u00a0Std. 5\u00a0Min.');
  assert.equal(seconds(6440), '6,4\u00a0s');
  assert.equal(wholePercent(249 / 250), 99);
  assert.equal(wholePercent(0.001), 1);
  for (const id of Object.keys(SKILLS)) assert.ok(L.practiceLesson(id, St.defaultState()).items.length === 8, id);
});

const solve = (l, ok) => {
  const q = l.question;
  if (q.type === 'input') for (const c of ok ? String(q.answer).replace('.', ',') : '9999999') l.key(c);
  else l.choose(ok ? q.correct : q.type === 'tf' ? !q.correct : (q.correct + 1) % q.options.length);
};

test('Probeprüfung: erst ab vier Themen, ohne Rückmeldung, mit Note und Fehlerliste', () => {
  const s = St.defaultState('2026-12-01');
  for (const id of ['add', 'sub', 'mul']) St.setSkillLevel(s, id, 1);
  assert.equal(L.examLesson(s), null);
  St.setSkillLevel(s, 'div', 3);
  let t = 1e12;
  const l = L.examLesson(s, { now: t });
  assert.equal(l.slots, L.EXAM_LENGTH);
  // Alle Themen gleich oft, auf der geschafften Stufe
  for (const id of ['add', 'sub', 'mul', 'div']) assert.equal(l.items.filter((x) => x.q.skill === id).length, 5, id);
  assert.ok(l.items.every((x) => x.q.level === (x.q.skill === 'div' ? 3 : 1)));
  St.addMistake(s, 'div', 3);
  for (let k = 0; k < 20; k++) {
    solve(l, k !== 3 && k !== 7);
    const r = l.submit((t += 4000));
    assert.deepEqual([r.exam, r.end, r.flash], [true, k === 19, undefined]);
  }
  assert.equal(l.phase, 'over');
  assert.equal(l.submit(t), null);
  assert.equal(l.next(t), false);
  assert.equal(l.progress, 1);
  const r = l.finish(s, t, '2026-12-01');
  assert.deepEqual([r.accuracy, r.xp, r.perfect, r.record, r.examBest, r.ms, s.examBest], [90, 20, false, true, 90, 80000, 90]);
  assert.equal(r.missed.length, 2);
  assert.match(r.missed[0].given, /^9\.999\.999/);
  assert.equal(St.openMistakes(s), 2);
  assert.deepEqual(L.grade(r.accuracy), { n: 2, text: 'gut', passed: true });
});

test('Noten nach dem IHK-Schlüssel', () => {
  const n = (p) => L.grade(p).n;
  assert.deepEqual([100, 92, 91, 81, 80, 67, 66, 50, 49, 30, 29, 0].map(n), [1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6]);
  assert.deepEqual([L.grade(50).passed, L.grade(49).passed], [true, false]);
});

test('Fehlerliste: auch in der Blitzrunde, mit der gegebenen Antwort', () => {
  const s = St.defaultState();
  St.setSkillLevel(s, 'add', 2);
  const l = L.blitzLesson(s);
  solve(l, false);
  l.submit();
  solve(l, true);
  l.submit();
  assert.equal(l.missed.length, 1);
  assert.ok(l.missed[0].q.steps.length);
  const p = L.practiceLesson('frac', s);
  while (p.question.type === 'input') p.i++;
  solve(p, false);
  const { given } = (p.submit(), p.missed[0]);
  assert.ok(['Stimmt', 'Stimmt nicht', ...(p.question.options ?? [])].includes(given));
});
