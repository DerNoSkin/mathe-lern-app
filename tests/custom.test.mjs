// Eigenes Training: Auswahl, Mischung, XP und offene Fehler. Dieselben Fälle prüft CustomTrainingTests.swift.
import test from 'node:test';
import assert from 'node:assert/strict';
import * as St from '../js/state.js';
import * as L from '../js/lesson.js';
import { customLesson } from '../js/engine.js';
import { readChoice, firstChoice, makeChoice, choicePool, choiceXP, choiceName, presets } from '../js/custom.js';
import { SKILLS, UNITS } from '../js/curriculum/index.js';
import { setSeed } from '../js/util.js';

const T = Date.parse('2026-12-21T12:00:00');
/** Lernstand mit diesen Themen: { add: 2 } = Addieren bis Stufe 2 */
const state = (lv) => {
  const s = St.defaultState();
  for (const [id, n] of Object.entries(lv)) St.setSkillLevel(s, id, n);
  return s;
};
const choice = (s, ids, count = 10, mode = 'reached') => makeChoice(s, new Set(ids), count, mode);
const answer = (l, ok) => {
  const q = l.question;
  if (q.type === 'input') for (const c of ok ? String(q.answer).replace('.', ',') : '9999999') l.key(c);
  else l.choose(ok ? q.correct : q.type === 'tf' ? !q.correct : (q.correct + 1) % q.options.length);
};
const play = (l, wrong = [], t = l.start) => {
  for (let k = 0; ; k++) {
    answer(l, !wrong.includes(k));
    l.submit((t += 2000));
    if (l.next((t += 1000))) return t;
  }
};
const text = (q) => q.prompt + q.story + (q.claim || '');
const tally = (qs) => qs.reduce((n, q) => ({ ...n, [q.skill]: (n[q.skill] || 0) + 1 }), {});

test('Themen gleichmäßig gemischt, keine Aufgabe doppelt', () => {
  setSeed(5);
  for (const count of [10, 20, 30]) {
    const list = customLesson(['add', 'sub', 'mul', 'pw'].map((id) => ({ id, lv: 2 })), count);
    assert.equal(list.length, count);
    assert.equal(new Set(list.map(text)).size, count);
    const n = Object.values(tally(list));
    assert.equal(n.length, 4);
    assert.ok(Math.max(...n) - Math.min(...n) <= 1);
    for (let i = 1; i < count; i++) assert.notEqual(list[i].skill, list[i - 1].skill);
  }
});

test('Mehr Themen als Aufgaben: jedes höchstens einmal', () => {
  setSeed(6);
  const list = customLesson(Object.keys(SKILLS).map((id) => ({ id, lv: 3 })), 10);
  assert.equal(Object.keys(tally(list)).length, 10);
});

test('Gibt ein Thema nichts Neues mehr her, springen die anderen ein; allein wird die Runde kürzer', () => {
  for (let seed = 1; seed <= 20; seed++) {
    setSeed(seed);
    const both = customLesson([{ id: 'r72', lv: 1 }, { id: 'add', lv: 3 }], 30);
    assert.equal(both.length, 30);
    assert.equal(new Set(both.map(text)).size, 30);
    const one = customLesson([{ id: 'r72', lv: 1 }], 30);
    assert.ok(one.length >= L.FULL_LENGTH && one.length <= 30, `${one.length} Aufgaben`);
    assert.equal(new Set(one.map(text)).size, one.length);
  }
  assert.deepEqual(customLesson([], 10), []);
});

test('Schwierigkeit: leicht, wie erreicht, schwer', () => {
  const s = state({ add: 1, sub: 2, mul: 3 });
  const lv = (mode) => choicePool(s, choice(s, ['mul', 'add', 'sub'], 10, mode)).map((p) => [p.id, p.lv].join());
  assert.deepEqual(lv('easy'), ['add,1', 'sub,1', 'mul,1']);
  assert.deepEqual(lv('reached'), ['add,1', 'sub,2', 'mul,3']);
  assert.deepEqual(lv('hard'), ['add,3', 'sub,3', 'mul,3']);
});

test('XP: je Aufgabe einer, leichter als geschafft die Hälfte, fehlerfrei fünf dazu', () => {
  for (const [mode, count, xp] of [['reached', 10, 10], ['reached', 20, 20], ['hard', 30, 30], ['easy', 10, 5], ['easy', 30, 15]]) {
    const s = state({ add: 3, sub: 2, mul: 1 });
    const c = choice(s, ['add', 'sub', 'mul'], count, mode);
    assert.equal(choiceXP(s, c), xp);
    const l = L.customLesson(s, c);
    const r = l.finish(s, play(l, [1]));
    assert.deepEqual([r.kind, r.xp, r.slots, r.topics, r.answered, r.perfect], ['custom', xp, count, 3, count + 1, false]);
    const p = L.customLesson(s, c);
    assert.equal(p.finish(s, play(p)).xp, xp + 5);
  }
  // Wer überall erst Stufe 1 hat, bekommt auch bei „Leicht“ alles
  const s = state({ add: 1, sub: 1 });
  assert.equal(choiceXP(s, choice(s, ['add', 'sub'], 20, 'easy')), 20);
});

test('Eigenes Training zählt nicht für den Lernpfad und ändert keine Stufe', () => {
  const s = state({ add: 1, sub: 1 });
  const l = L.customLesson(s, choice(s, ['add', 'sub'], 10, 'hard'));
  l.finish(s, play(l), '2026-12-21');
  assert.deepEqual([St.skillLv(s, 'add'), St.skillLv(s, 'sub'), s.days['2026-12-21'].p || 0], [1, 1, 0]);
});

test('Offene Fehler: gemischt erledigt, in einem Training zu nur einem Thema nicht', () => {
  const s = state({ add: 1, sub: 1 });
  St.addMistake(s, 'add', 1);
  const one = L.customLesson(s, choice(s, ['add']));
  assert.equal(one.finish(s, play(one)).fixed, 0);
  assert.equal(St.openMistakes(s), 1);
  const both = L.customLesson(s, choice(s, ['add', 'sub']));
  assert.equal(both.finish(s, play(both)).fixed, 1);
  assert.equal(St.openMistakes(s), 0);
  const bad = L.customLesson(s, choice(s, ['add', 'sub']));
  const t = play(bad, [0]);
  assert.equal(bad.items.length, 11);
  assert.equal(bad.items[10].q.skill, bad.items[0].q.skill);
  bad.finish(s, t);
  assert.equal(St.openMistakes(s), 1);
});

test('Gemerkte Auswahl: nur begonnene Themen, nach dem Zurücksetzen verworfen, Unsinn ergibt nichts', () => {
  const s = state({ add: 1, sub: 1 });
  const c = { skills: ['sub', 'pw', 'gibtsnicht', 'add', 'add'], count: 20, mode: 'hard', resetAt: 0 };
  assert.deepEqual(readChoice(c, s), { skills: ['add', 'sub'], count: 20, mode: 'hard', resetAt: 0 });
  assert.deepEqual(readChoice(JSON.parse(JSON.stringify(c)), s).skills, ['add', 'sub']);
  for (const bad of [null, undefined, 7, 'x', [], {}, { ...c, skills: 'add' }, { ...c, skills: ['pw'] }, { ...c, skills: [] }, { ...c, count: 15 }, { ...c, count: '20' }, { ...c, mode: 'x' }]) {
    assert.equal(readChoice(bad, s), null);
    assert.equal(L.customLesson(s, bad), null);
  }
  // Nach dem Zurücksetzen ist Addieren wieder begonnen, die alte Auswahl gilt trotzdem nicht mehr
  assert.equal(readChoice(c, { ...s, resetAt: T }), null);
  assert.equal(readChoice(c, St.defaultState()), null);
});

test('Vorschlag beim ersten Öffnen: eine Einheit ganz, sonst nichts', () => {
  assert.deepEqual(firstChoice(St.defaultState()).skills, []);
  assert.deepEqual(firstChoice(state({ add: 1 })), { skills: ['add'], count: 10, mode: 'reached', resetAt: 0 });
  assert.deepEqual(firstChoice(state({ add: 3, sub: 1 })).skills, ['add', 'sub']);
  assert.deepEqual(firstChoice(state({ add: 3, [UNITS[1].skills[0].id]: 1 })).skills, []);
});

test('Auswahl in Worten', () => {
  const [a, b] = UNITS;
  const ids = (u) => u.skills.map((x) => x.id);
  const s = state(Object.fromEntries([...ids(a), ...ids(b)].map((id) => [id, 1])));
  const name = (list) => choiceName(s, choice(s, list));
  assert.equal(name([...ids(a), ...ids(b)]), 'Alle Themen');
  assert.equal(name([...ids(a), ids(b)[0]]), `${a.title}, ${b.skills[0].title}`);
  assert.equal(name(ids(a).slice(0, 2)), `${a.skills[0].title}, ${a.skills[1].title}`);
  const one = state({ add: 1 });
  assert.equal(choiceName(one, choice(one, ['add'])), SKILLS.add.title);
});

test('Schnellauswahl: Schwächen und lange nicht Geübtes, Leeres fehlt', () => {
  const s = state({ add: 1, sub: 1, mul: 1, div: 1 });
  const day = '2026-12-21';
  for (const [id, last] of [['add', day], ['sub', '2026-12-08'], ['mul', '2026-12-07']]) for (let k = 0; k < 10; k++) St.recordAnswer(s, id, id !== 'sub' || k > 4, 2000, last);
  const got = () => Object.fromEntries(presets(s, day).map((p) => [p.id, p.skills]));
  assert.deepEqual(got(), { all: ['add', 'sub', 'mul', 'div'], weak: ['sub'], stale: ['mul', 'div'] });
  const fresh = state({ add: 1 });
  St.recordAnswer(fresh, 'add', true, 2000, day);
  assert.deepEqual(presets(fresh, day).map((p) => p.id), ['all']);
});

test('Alles geschafft: 30 schwere Aufgaben aus allen Themen', () => {
  const s = state(Object.fromEntries(Object.keys(SKILLS).map((id) => [id, 3])));
  const l = L.customLesson(s, choice(s, Object.keys(SKILLS), 30, 'hard'));
  const r = l.finish(s, play(l));
  assert.deepEqual([r.slots, r.topics, r.xp], [30, 30, 35]);
});
