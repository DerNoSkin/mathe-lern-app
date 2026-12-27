// Tests für Fortschritt: Zusammenführen, Serie, Freischalten, Sicherungscode.
import test from 'node:test';
import assert from 'node:assert/strict';
import * as St from '../js/state.js';
import { NODES, UNITS, LEVELS } from '../js/curriculum/index.js';
import { dayStr, addDays, weekday, monday, dayCount } from '../js/util.js';

const T = dayStr();

test('Serie zählt aufeinanderfolgende Tage, heute noch offen bricht sie nicht', () => {
  const s = St.defaultState();
  s.days[addDays(T, -1)] = { xp: 10 };
  s.days[addDays(T, -2)] = { xp: 15 };
  s.days[addDays(T, -4)] = { xp: 10 };
  assert.equal(St.streak(s), 2);
  s.days[T] = { xp: 5 };
  assert.equal(St.streak(s), 3);
  assert.equal(St.bestStreak(s), 3);
  s.days[addDays(T, -3)] = { xp: 5 };
  assert.equal(St.streak(s), 5);
});

test('Serie ist 0 nach einer Lücke', () => {
  const s = St.defaultState();
  s.days[addDays(T, -2)] = { xp: 10 };
  assert.equal(St.streak(s), 0);
  assert.equal(St.bestStreak(s), 1);
});

test('addDay und todayXP', () => {
  const s = St.defaultState();
  St.addDay(s, { xp: 10, n: 1, c: 7, t: 8, ms: 1000 });
  St.addDay(s, { xp: 15, n: 1, c: 8, t: 8, ms: 2000 });
  assert.equal(St.todayXP(s), 25);
  assert.equal(St.lessonsDone(s), 2);
  assert.equal(St.accuracy(s), 15 / 16);
});

test('Knoten werden der Reihe nach freigeschaltet', () => {
  const s = St.defaultState();
  assert.equal(St.currentNode(s), 0);
  St.setSkillLevel(s, 'add', 2);
  assert.equal(St.currentNode(s), 0);
  St.setSkillLevel(s, 'add', LEVELS);
  assert.equal(St.currentNode(s), 1);
  St.setSkillLevel(s, 'add', 1); // nie zurückstufen
  assert.equal(St.skillLv(s, 'add'), LEVELS);
});

test('Einstufungstest schaltet alle Einheiten davor frei', () => {
  const s = St.defaultState();
  St.completeUnitsBefore(s, 3);
  assert.ok(St.unitDone(s, 0) && St.unitDone(s, 1) && St.unitDone(s, 2));
  assert.ok(!St.unitDone(s, 3));
  assert.equal(St.currentUnit(s), 3);
  assert.equal(NODES[St.currentNode(s)].unit, 3);
  assert.equal(St.unitProgress(s, 2), 1);
});

test('Alles geschafft: currentNode = Anzahl Knoten', () => {
  const s = St.defaultState();
  St.completeUnitsBefore(s, UNITS.length);
  assert.equal(St.currentNode(s), NODES.length);
  assert.ok(St.ACHIEVEMENTS.find((a) => a.id === 'all').test(s));
});

test('Zusammenführen verliert keinen Fortschritt', () => {
  const a = St.defaultState();
  const b = St.defaultState();
  a.updatedAt = 100;
  b.updatedAt = 200;
  a.skills.add = { lv: 3, c: 20, t: 22, last: '2026-12-01', seen: true };
  b.skills.add = { lv: 1, c: 5, t: 8, last: '2026-12-05', seen: true };
  b.skills.sub = { lv: 2, c: 9, t: 10, last: '2026-12-05', seen: true };
  a.days['2026-12-01'] = { xp: 20, n: 2, c: 15, t: 16, ms: 9000 };
  b.days['2026-12-01'] = { xp: 10, n: 1, c: 8, t: 8, ms: 4000 };
  b.days['2026-12-05'] = { xp: 15, n: 1, c: 8, t: 8, ms: 4000 };
  a.reviews.u1 = '2026-12-01';
  b.settings.goal = 50;
  a.onboarded = true;
  const m = St.merge(a, b);
  assert.equal(m.skills.add.lv, 3);
  assert.equal(m.skills.add.last, '2026-12-05');
  assert.equal(m.skills.sub.lv, 2);
  assert.equal(m.days['2026-12-01'].xp, 20);
  assert.equal(m.days['2026-12-05'].xp, 15);
  assert.equal(m.reviews.u1, '2026-12-01');
  assert.equal(m.settings.goal, 50, 'Einstellungen vom neueren Stand');
  assert.ok(m.onboarded);
  assert.deepEqual(St.merge(b, a), m);
});

test('Zurücksetzen gewinnt gegen ältere Stände, nicht gegen neuere', () => {
  const old = St.defaultState();
  old.updatedAt = 100;
  old.skills.add = { lv: 3, c: 1, t: 1, last: '', seen: true };
  const reset = St.defaultState();
  reset.resetAt = 150;
  reset.updatedAt = 160;
  assert.deepEqual(St.merge(old, reset).skills, {});
  assert.deepEqual(St.merge(reset, old).skills, {});
  const newer = St.defaultState();
  newer.updatedAt = 200;
  newer.skills.sub = { lv: 1, c: 1, t: 1, last: '', seen: true };
  assert.deepEqual(Object.keys(St.merge(reset, newer).skills), ['sub']);
});

test('Neues Gerät übernimmt den Stand aus dem Konto unverändert (kein unnötiges Zurückschreiben)', () => {
  const s = St.defaultState();
  s.onboarded = true;
  s.settings.goal = 30;
  St.recordAnswer(s, 'add', true);
  St.setSkillLevel(s, 'add', 1);
  St.addDay(s, { xp: 15, n: 1, c: 8, t: 8, ms: 60000 });
  s.ach.first = T;
  s.updatedAt = 1000;
  const json = JSON.stringify(s);
  assert.equal(JSON.stringify(St.merge(St.defaultState(), JSON.parse(json))), json);
  assert.equal(JSON.stringify(St.merge(JSON.parse(json), St.defaultState())), json);
});

test('Sicherungscode: hin und zurück, Umlaute bleiben erhalten', () => {
  const s = St.defaultState();
  s.onboarded = true;
  s.skills.add = { lv: 2, c: 3, t: 4, last: T, seen: true };
  s.days[T] = { xp: 25, n: 2, c: 7, t: 8, ms: 100 };
  s.ach.note = 'Übung macht den Meister – 100 %';
  const code = St.exportCode(s);
  assert.match(code, /^KK1:[A-Za-z0-9+/=]+$/);
  const back = St.importCode('  ' + code + '\n');
  assert.deepEqual(back, St.normalize(s));
  assert.equal(back.ach.note, s.ach.note);
  assert.throws(() => St.importCode('hallo'), /Kein gültiger Sicherungscode/);
  assert.throws(() => St.importCode('KK1:%%%'), /beschädigt/);
  assert.throws(() => St.importCode('KK1:' + btoa('{"v":2}')), /Unbekanntes Format/);
});

test('Erfolge werden nur einmal gemeldet', () => {
  const s = St.defaultState();
  St.addDay(s, { xp: 10, n: 1, c: 8, t: 8 });
  const first = St.newAchievements(s).map((a) => a.id);
  assert.ok(first.includes('first'));
  assert.deepEqual(St.newAchievements(s), []);
});

test('normalize ergänzt fehlende Felder älterer Stände', () => {
  const s = St.normalize({ v: 1, skills: { add: { lv: 1 } }, settings: { goal: 30 } });
  assert.equal(s.settings.goal, 30);
  assert.equal(s.settings.sound, true);
  assert.deepEqual(s.days, {});
  assert.equal(St.normalize(null).v, 1);
});

test('Beschädigte Einträge gehen einzeln verloren, nicht der ganze Stand', () => {
  const s = St.normalize({
    v: 1, createdAt: 'gestern', updatedAt: 1e300, settings: { goal: 0, sound: 'ja' },
    skills: { add: { lv: -2, c: 9, t: 4, e: [1, 5000], r: 'x' }, sub: 7 },
    days: { '2026-12-01': { xp: 20, n: 1 }, '2026-13-01': { xp: 5 }, x: { xp: 1 }, '2026-12-02': null },
    mistakes: { 'add:1': 2, 'add:9': 1, 'gibtsnicht:1': 1, 'sub:1': 99 }, hours: [1, -5], ach: { first: 3 },
  });
  assert.equal(s.createdAt, '2026-12-01');
  assert.equal(s.updatedAt, 0);
  assert.equal(s.settings.goal, 20);
  assert.equal(s.settings.sound, true);
  assert.deepEqual(s.skills, { add: { lv: 0, c: 4, t: 4, last: '', seen: false, ms: 0, k: 0, e: [1], r: [] } });
  assert.deepEqual(Object.keys(s.days), ['2026-12-01']);
  assert.deepEqual(s.mistakes, { 'add:1': 2 });
  assert.equal(s.hours.length, 24);
  assert.equal(s.hours[1], 0);
  assert.deepEqual(s.ach, {});
});

test('Kalenderrechnung stimmt mit Date überein (Schaltjahre, Jahreswechsel)', () => {
  for (const [a, n] of [['2024-02-28', 1], ['2025-02-28', 1], ['2026-12-31', 1], ['2000-01-01', -1], ['2026-03-29', 200], ['1999-12-31', 400]]) {
    const d = new Date(+a.slice(0, 4), +a.slice(5, 7) - 1, +a.slice(8) + n, 12);
    assert.equal(addDays(a, n), dayStr(d));
    assert.equal(weekday(addDays(a, n)), d.getDay());
  }
  assert.equal(monday('2026-12-27'), '2026-12-21');
  assert.equal(dayCount('2026-12-21', '2026-12-27'), 7);
});

/** Lernstand aus einem Muster: x = gelernt, . = verpasst; das letzte Zeichen ist heute */
const streakOf = (pattern) => {
  const s = St.defaultState();
  [...pattern].forEach((c, i) => c === 'x' && St.addDay(s, { xp: 10, n: 1 }, addDays(T, i - pattern.length + 1)));
  return St.streakInfo(s, T);
};
const short = (p) => {
  const { run, have, next, saved, earned, best } = streakOf(p);
  return `${run} ${have} ${next} ${saved.length} ${earned ? 1 : 0} ${best}`;
};

test('Serienschutz: verdienen, einsetzen, aufbrauchen', () => {
  assert.equal(short('.'), '0 0 7 0 0 0');
  assert.equal(short('xxxxxx.'), '6 0 1 0 0 6'); // heute noch offen
  assert.equal(short('xxxxxxx'), '7 1 7 0 1 7'); // siebter Tag: Schutz verdient
  assert.equal(short('xxxxxxx.'), '7 1 7 0 0 7');
  assert.equal(short('xxxxxxx..'), '7 0 7 1 0 7'); // gestern verpasst, Schutz eingesetzt
  assert.equal(short('xxxxxxx.x'), '8 0 6 1 0 8');
  assert.equal(short('xxxxxxx...'), '0 0 7 0 0 7'); // zwei Tage verpasst, nur ein Schutz
  assert.equal(short('xxxxxxx..x'), '1 0 6 0 0 7');
  assert.equal(short('xxxxxx.x'), '1 0 6 0 0 6'); // ohne Schutz bricht sie wie bisher
  assert.equal(short('x'.repeat(14)), '14 2 0 0 1 14'); // Vorrat voll
  assert.equal(short('x'.repeat(21)), '21 2 0 0 0 21');
  assert.equal(short('x'.repeat(21) + '..x'), '22 0 6 2 0 22');
  assert.equal(short('x'.repeat(21) + '.x'), '22 1 6 1 0 22');
  assert.deepEqual(streakOf('xxxxxxx.x').saved, [addDays(T, -1)]);
});

test('Serienschutz: Tage in der Zukunft zählen nur für den Rekord', () => {
  const s = St.defaultState();
  for (let k = -2; k <= 3; k++) St.addDay(s, { xp: 10, n: 1 }, addDays(T, k));
  assert.deepEqual([St.streak(s, T), St.bestStreak(s)], [3, 6]);
});

test('Bestes Prüfungsergebnis: Sicherung und Zusammenführen', () => {
  const a = St.defaultState();
  const b = St.defaultState();
  assert.ok(!('examBest' in St.compact(a)));
  a.examBest = 85;
  assert.equal(St.importCode(St.exportCode(a)).examBest, 85);
  assert.equal(St.merge(a, b).examBest, 85);
  assert.equal(St.normalize({ examBest: 700 }).examBest, 100);
});
