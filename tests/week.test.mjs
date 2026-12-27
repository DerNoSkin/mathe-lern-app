// Wochenrückblick: Wochen- und Jahreswechsel, Zeitumstellung, Vergleich, Thema und Satz
import test from 'node:test';
import assert from 'node:assert/strict';
import * as St from '../js/state.js';
import { records } from '../js/stats.js';
import { lastWeek, isFresh, weekReview } from '../js/week.js';
import { addDays, dayStr } from '../js/util.js';

const day = (add = {}) => ({ ...St.newDay(), n: 2, xp: 20, c: 16, t: 20, ms: 180000, rt: 100000, rn: 20, ...add });
const state = (days) => {
  const s = St.defaultState(Object.keys(days).sort()[0] ?? '2026-12-01');
  s.days = days;
  return s;
};
/** Woche ab Montag from mit n Lerntagen */
const week = (from, n, add) => Object.fromEntries(Array.from({ length: n }, (_, i) => [addDays(from, i), day(add)]));

test('Rückblick gibt es ab Montag, und nur nach einer Woche mit Lerntagen', () => {
  const s = state({ '2026-12-20': day() }); // Sonntag
  assert.equal(lastWeek(s, '2026-12-20'), null); // Woche läuft noch
  assert.equal(lastWeek(s, '2026-12-21'), '2026-12-14');
  assert.equal(isFresh('2026-12-14', '2026-12-21'), true);
  assert.equal(isFresh('2026-12-14', '2026-12-27'), true);
  // Eine Woche später: in der Statistik noch da, im Lernpfad nicht mehr
  assert.equal(lastWeek(s, '2026-12-28'), '2026-12-14');
  assert.equal(isFresh('2026-12-14', '2026-12-28'), false);
  assert.equal(lastWeek(St.defaultState('2026-12-21'), '2026-12-21'), null);
  assert.equal(lastWeek(state({ '2026-12-15': St.newDay() }), '2026-12-21'), null); // leerer Tag zählt nicht
});

test('Jahreswechsel und Zeitumstellung verschieben keinen Tag', () => {
  // Montag, 28.12.2026 bis Sonntag, 3.1.2027
  const s = state({ '2026-12-28': day(), '2026-12-31': day(), '2027-01-01': day(), '2027-01-03': day(), '2027-01-04': day() });
  assert.equal(lastWeek(s, '2027-01-04'), '2026-12-28');
  const r = weekReview(s, '2026-12-28');
  assert.deepEqual([r.to, r.now.activeDays, r.now.xp, r.now.days], ['2027-01-03', 4, 80, 7]);
  for (const sunday of ['2026-03-29', '2026-10-25']) {
    const mon = addDays(sunday, 1);
    // Montag 0:30 und Sonntag 23:30 örtlicher Zeit
    assert.equal(dayStr(new Date(+mon.slice(0, 4), +mon.slice(5, 7) - 1, +mon.slice(8), 0, 30)), mon);
    const x = state(week(addDays(sunday, -6), 7));
    assert.equal(lastWeek(x, sunday), null);
    assert.equal(lastWeek(x, mon), addDays(sunday, -6));
    assert.equal(weekReview(x, addDays(sunday, -6)).now.activeDays, 7);
  }
});

test('Verstellte Uhr: Tage in der Zukunft stören nicht', () => {
  const s = state({ ...week('2026-12-14', 3), '2031-05-05': day({ xp: 900 }) });
  assert.equal(lastWeek(s, '2026-12-24'), '2026-12-14');
  assert.equal(weekReview(s, '2026-12-14').now.xp, 60);
});

test('Vergleich mit der Woche davor', () => {
  const s = state({ ...week('2026-12-07', 4), ...week('2026-12-14', 3) });
  const r = weekReview(s, '2026-12-14');
  assert.equal(r.before.activeDays, 4);
  assert.equal(r.now.activeDays, 3);
  // Davor nicht gelernt: kein Vergleich mit null
  assert.equal(weekReview(s, '2026-12-07').before, null);
});

test('Der Satz passt zu den Zahlen', () => {
  const title = (before, now, more = {}) => weekReview(state({ ...more, ...before, ...now }), '2026-12-14').title;
  const a = '2026-12-07';
  const b = '2026-12-14';
  assert.equal(title(week(a, 5), week(b, 7)), 'Jeden Tag gelernt!');
  assert.equal(title({}, week(b, 2)), 'Der Anfang ist gemacht!');
  assert.equal(title({}, week(b, 2), week('2026-11-02', 3)), 'Schön, dass du wieder da bist!');
  assert.equal(title(week(a, 3), week(b, 4)), 'Mehr geschafft als davor!');
  assert.equal(title(week(a, 4), week(b, 4)), 'Schön drangeblieben!');
  assert.equal(title(week(a, 5), week(b, 2)), 'Eine ruhigere Woche');
  assert.equal(title(week(a, 5), week(b, 2, { c: 18 })), 'Sicherer geworden!');
  assert.equal(title(week(a, 5), week(b, 2, { rt: 60000 })), 'Schneller geworden!');
  assert.equal(title(week(a, 5), week(b, 5, { c: 19, rt: 60000 })), 'Sicherer und schneller geworden!');
  // Zu wenige Antworten beweisen noch nichts
  assert.equal(title(week(a, 5), week(b, 1, { t: 4, c: 4 })), 'Eine ruhigere Woche');
});

test('Thema: die größte Verbesserung, sonst die Stärke – nur wenn seither geübt', () => {
  const s = state(week('2026-12-14', 3));
  assert.equal(weekReview(s, '2026-12-14').topic, null);
  const skill = (last, e, r) => ({ ...St.newSkill(), lv: 2, c: 18, t: 20, k: 20, ms: 60000, last, e: Array(10).fill(e), r: Array(10).fill(r) });
  s.skills.add = skill('2026-12-15', 61, 61); // gleich geblieben, alles richtig
  assert.deepEqual([weekReview(s, '2026-12-14').topic.id, weekReview(s, '2026-12-14').topic.better], ['add', false]);
  s.skills.sub = skill('2026-12-16', 160, 81);
  assert.deepEqual([weekReview(s, '2026-12-14').topic.id, weekReview(s, '2026-12-14').topic.better], ['sub', true]);
  s.skills.sub.last = '2026-12-10';
  assert.equal(weekReview(s, '2026-12-14').topic.id, 'add');
});

test('Rekorde kennen die beste Probeprüfung', () => {
  const s = state(week('2026-12-14', 1));
  s.examBest = 88;
  assert.equal(records(s).examBest, 88);
  assert.equal(records(s).questDays, 0);
});
