// Tagesaufgaben: Verteilung übers Jahr, Machbarkeit, Abschluss einer Lektion, Erfolg
import test from 'node:test';
import assert from 'node:assert/strict';
import * as St from '../js/state.js';
import * as L from '../js/lesson.js';
import { quests, questDays, questText } from '../js/quests.js';
import { NODES, UNITS } from '../js/curriculum/index.js';
import { addDays, weekday } from '../js/util.js';

const day = (add = {}) => ({ ...St.newDay(), ...add });
const FULL = day({ xp: 60, n: 6, c: 50, t: 55, ms: 480000, p: 3 });
/** Lernstand, der schon länger besteht */
const old = (days = {}) => {
  const s = St.defaultState('2020-01-01');
  s.days = { '2020-01-01': day({ xp: 10, n: 1 }), ...days };
  return s;
};
const year = Array.from({ length: 366 }, (_, i) => addDays('2027-06-01', i));
const goal = (qs, kind) => qs.find((q) => q.kind === kind)?.goal ?? 0;

test('Ein Jahr Tagesaufgaben: abwechslungsreich, machbar, nichts doppelt', () => {
  const s = old();
  const count = {};
  const perWeekday = Array.from({ length: 7 }, () => new Set());
  let prev = null;
  for (const d of year) {
    const qs = quests(s, d);
    const kinds = qs.map((q) => q.kind);
    const id = kinds.join('');
    assert.equal(new Set(kinds).size, 3, `${d}: drei verschiedene Arten`);
    for (const k of kinds) count[k] = (count[k] || 0) + 1;
    perWeekday[weekday(d)].add(id);
    // Was Lernpfad- und Trainingsziel ohnehin bringen, verlangt kein anderes Ziel noch einmal
    const lessons = goal(qs, 'p') + goal(qs, 't');
    assert.ok(lessons >= 1 && lessons <= 5, `${d}: ein Ziel für Lernpfad oder Training`);
    if (kinds.includes('x')) assert.ok(goal(qs, 'x') > 10 * lessons, d);
    if (kinds.includes('l')) assert.ok(goal(qs, 'l') > lessons, d);
    assert.ok(!(kinds.includes('x') && kinds.includes('l')), `${d}: XP und Lektionen sind fast dasselbe`);
    // Am nächsten Tag nie dasselbe Ziel noch einmal
    if (prev) for (const q of qs) assert.notEqual(goal(prev, q.kind), q.goal, `${d}: ${questText(q)}`);
    prev = qs;
  }
  for (const k of 'xlcmpt') assert.ok(count[k] >= 60, `${k}: ${count[k]} Tage`);
  for (const w of perWeekday) assert.ok(w.size >= 50);
});

test('Tagesaufgaben hängen nur vom Datum ab', () => {
  const a = old();
  const b = old({ '2027-06-03': day({ xp: 30, n: 3 }) });
  b.settings.goal = 60;
  b.onboarded = true;
  const plain = (s, d) => quests(s, d).map((q) => q.kind + q.goal).join();
  for (const d of year) assert.equal(plain(a, d), plain(b, d));
  assert.equal(quests(a, '2027-06-01').length, 3);
  assert.equal(quests(a, '0001-01-01').length, 3); // weit vor 1970: gültig bleiben
});

test('Der allererste Lerntag ist leichter und bleibt es', () => {
  const s = St.defaultState('2027-06-01');
  const first = quests(s, '2027-06-01').map((q) => [q.kind, q.goal]);
  assert.deepEqual(first, [['p', 1], ['x', 20], ['c', 20]]);
  s.days['2027-06-01'] = day({ xp: 10, n: 1, c: 8, t: 8, p: 1 });
  assert.deepEqual(quests(s, '2027-06-01').map((q) => [q.kind, q.goal]), first);
  assert.deepEqual(quests(s, '2027-06-01').map((q) => q.done), [true, false, false]);
  assert.notDeepEqual(quests(s, '2027-06-02').map((q) => [q.kind, q.goal]), first);
  // Uhr zurückgestellt: Vor dem ersten Lerntag gilt derselbe leichte Tag
  assert.deepEqual(quests(s, '2027-05-20').map((q) => [q.kind, q.goal]), first);
});

test('Fortschritt aus dem Lerntag', () => {
  const s = old();
  for (const d of year) s.days[d] = day({ xp: 21, n: 3, c: 13, t: 20, ms: 239999, p: 1 });
  const seen = {};
  for (const d of year) for (const q of quests(s, d)) seen[q.kind] = q.value;
  assert.deepEqual(seen, { x: 21, l: 3, c: 13, m: 3, p: 1, t: 2 });
  // Nach einem Abgleich kann p größer sein als n: nie negativ
  s.days[year[0]] = day({ n: 1, p: 3 });
  assert.ok(quests(s, year[0]).every((q) => q.value >= 0));
});

test('Mit dem Tagesstand sind alle drei an jedem Tag erreichbar', () => {
  const s = old(Object.fromEntries(year.map((d) => [d, FULL])));
  for (const d of year) assert.ok(quests(s, d).every((q) => q.done), d);
  assert.equal(questDays(s), year.length);
});

test('Texte: Einzahl, Mehrzahl und Lernpfad durchgespielt', () => {
  const t = (kind, goal, finished) => questText({ kind, goal }, finished).replaceAll('\u00a0', ' ');
  assert.equal(t('x', 30), 'Sammle 30 XP');
  assert.equal(t('l', 3), 'Schließe 3 Lektionen ab');
  assert.equal(t('c', 25), 'Löse 25 Aufgaben richtig');
  assert.equal(t('m', 6), 'Lerne 6 Minuten');
  assert.equal(t('p', 1), 'Mach 1 Lektion im Lernpfad');
  assert.equal(t('p', 2, true), 'Wiederhole 2 Tresore');
  assert.equal(t('t', 2, true), 'Mach 2 Lektionen im Training');
});

/** Lektion fehlerfrei durchspielen und am Tag today abschließen */
function play(l, S, today) {
  let t = l.start;
  do {
    const q = l.question;
    if (q.type === 'input') for (const c of String(q.answer).replace('.', ',')) l.key(c);
    else l.choose(q.correct);
    l.submit((t += 2000));
  } while (!l.next((t += 1000)));
  return l.finish(S, t, today);
}

test('Abschluss einer Lektion meldet jede geschaffte Tagesaufgabe genau einmal', () => {
  const S = St.defaultState('2027-06-01'); // erster Tag: 1 Lektion im Lernpfad, 20 XP, 20 richtig
  const got = Array.from({ length: 4 }, () => play(L.skillLesson('add', S), S, '2027-06-01'));
  assert.deepEqual(got.map((r) => r.quests.map((q) => q.kind).join('')), ['p', 'x', 'c', '']);
  assert.deepEqual(got.map((r) => r.questsDone), [false, false, true, false]);
  assert.equal(questDays(S), 1);
});

test('Mitternacht: Die Lektion zählt für den Tag, an dem sie endet', () => {
  const S = old({ '2027-06-01': FULL });
  const r = play(L.skillLesson('add', S), S, '2027-06-02');
  assert.equal(r.today, '2027-06-02');
  assert.equal(r.questsDone, false);
  assert.ok(quests(S, '2027-06-01').every((q) => q.done));
  assert.ok(quests(S, '2027-06-02').some((q) => q.value > 0));
});

test('Erfolg „Dreierpack“ nach sieben Tagen mit allen drei Aufgaben', () => {
  const s = old();
  const test7 = St.ACHIEVEMENTS.find((a) => a.id === 'quests7').test;
  year.slice(0, 6).forEach((d) => (s.days[d] = FULL));
  assert.equal(test7(s), false);
  s.days[year[20]] = FULL; // nicht hintereinander nötig
  assert.equal(test7(s), true);
});

test('Lernpfad durchgespielt: Ein wiederholter Tresor zählt weiter als Lernpfad', () => {
  const S = old();
  St.completeUnitsBefore(S, UNITS.length, '2026-01-01');
  assert.equal(St.currentNode(S), NODES.length);
  play(L.reviewLesson(0), S, '2027-06-01');
  assert.equal(S.days['2027-06-01'].p, 1);
});

test('Abgleich: Geschaffte Aufgaben bleiben geschafft', () => {
  const base = old();
  const a = St.normalize(base);
  const b = St.normalize(base);
  a.days[year[0]] = day({ xp: 25, n: 2, c: 18, t: 20, ms: 150000, p: 2 });
  b.days[year[0]] = day({ xp: 30, n: 3, c: 20, t: 30, ms: 200000, p: 1 });
  for (const m of [St.merge(a, b), St.mergeSync(a, b, base)]) {
    const now = quests(m, year[0]);
    quests(a, year[0]).forEach((q, i) => assert.ok(!q.done || now[i].done, questText(q)));
    quests(b, year[0]).forEach((q, i) => assert.ok(!q.done || now[i].done, questText(q)));
  }
});
