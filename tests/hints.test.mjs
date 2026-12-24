// Tests für Tipps in der Lektion (js/hints.js und die Regeln dazu in js/lesson.js)
import test from 'node:test';
import assert from 'node:assert/strict';
import * as St from '../js/state.js';
import * as L from '../js/lesson.js';
import { hints } from '../js/hints.js';
import { makeQuestion } from '../js/engine.js';
import { SKILLS, UNITS } from '../js/curriculum/index.js';
import { setSeed } from '../js/util.js';

const q = (prompt, answerText, steps, more = {}) => ({ type: 'input', story: '', prompt, answerText, steps, ...more });
const right = (l) => {
  const { type, answer, correct } = l.question;
  if (type === 'input') for (const c of String(answer).replace('.', ',')) l.key(c);
  else l.choose(correct);
};
const wrong = (l) => {
  const { type, correct } = l.question;
  if (type === 'input') for (const c of '9999999') l.key(c);
  else l.choose(type === 'tf' ? !correct : correct ? 0 : 1);
};

test('Tipps zeigen den Lösungsweg, aber nie das Ergebnis', () => {
  // Der letzte Schritt nennt das Ergebnis: Dort steht „…“
  assert.deepEqual(hints(q('20 % von 50 €', '10 €', ['10 % = 5 €', '20 % = 2 · 5 € = 10 €'])), ['10 % = 5 €', '20 % = 2 · 5 € = … €']);
  // Nach dem Ergebnis kommt nichts mehr (Probe, Merksatz)
  assert.deepEqual(hints(q('375 : 1,25', '300', ['1.500 : 5 = 300', 'Probe: 300 · 1,25 = 375'])), ['1.500 : 5 = …']);
  // Sagt der einzige Schritt nur die Aufgabe noch einmal, gibt es keinen Tipp
  assert.deepEqual(hints(q('6 · 8', '48', ['6 · 8 = 48', 'Kleines Einmaleins'])), []);
  // Umkehraufgabe: Das Ergebnis steht links vom Gleichheitszeichen
  assert.deepEqual(hints(q('18 : 6', '3', ['6 · 3 = 18', 'also 18 : 6 = 3'])), ['6 · … = 18']);
  assert.deepEqual(hints(q('16 : 4', '4', ['4 · 4 = 16', 'also 16 : 4 = 4'])), ['4 · … = 16']);
  // Dieselbe Zahl als gegebener Wert bleibt stehen
  assert.deepEqual(hints(q('6 Leute brauchen 5 Stunden. Wie lange brauchen 5?', '6 Std.', ['1 bräuchte 6 · 5 = 30 Stunden', '30 : 5 = 6 Stunden'])), ['1 bräuchte 6 · 5 = 30 Stunden', '30 : 5 = … Stunden']);
  // Ergebnis in Worten, und „Stimmt das?“ mit richtiger, falscher und ohne Lösung
  assert.deepEqual(hints(q('Kunde kauft Devisen', 'Geldkurs', ['Die Bank verkauft sie', 'Es gilt der Geldkurs'], { type: 'choice' })), ['Die Bank verkauft sie']);
  assert.deepEqual(hints(q('28 : 4 = 7', 'Stimmt', ['4 · 7 = 28', 'also 28 : 4 = 7'], { type: 'tf', correct: true, expr: true })), ['4 · … = 28']);
  assert.deepEqual(hints(q('28 : 4 = 8', 'Stimmt nicht – richtig ist 7', ['4 · 7 = 28', 'also 28 : 4 = 7'], { type: 'tf', correct: false, expr: true })), ['4 · … = 28']);
  assert.deepEqual(hints(q('297 − 199 = 198', 'Stimmt nicht', ['300 − 200 = 100', 'Genau: 98', '198 kann nicht stimmen.'], { type: 'tf', correct: false })), ['300 − 200 = 100']);
  // Hundertstel sind Prozent
  assert.deepEqual(hints(q('Rendite?', '8 %', ['3 € von 37,50 € = 2/25 = 8/100', '= 8 %'])), ['3 € von 37,50 € = 2/25 = …/100']);
  assert.deepEqual(hints(q('Auslauf?', '90 %', ['Anteil: 9/10', '9/10 = 90/100 = 90 %'])), ['Anteil: 9/10', '9/10 = …/100 = … %']);
  assert.deepEqual(hints(q('Rate?', '8 €', ['Anteil: 8/100', '100 € · 8/100 = 8 €'])), ['Anteil: 8/100', '100 € · 8/100 = … €']);
  // Ein Datum ist nicht das Ergebnis
  assert.deepEqual(hints(q('31.10. bis 01.12.', '31 Tage', ['Der 31. zählt wie der 30.', '60 − 29 = 31 Tage'])), ['Der 31. zählt wie der 30.', '60 − 29 = … Tage']);
  // „= … %“ allein hilft nicht
  assert.deepEqual(hints(q('50 € von 100 €', '50 %', ['50 € ist die Hälfte von 100 €', '= 50 %'])), ['50 € ist die Hälfte von 100 €']);
});

test('„Stimmt das?“: Die Tipps sind dieselben, ob es stimmt oder nicht', () => {
  setSeed(6);
  for (const id of Object.keys(SKILLS)) for (const lv of [1, 2, 3]) for (let i = 0; i < 80; i++) {
    const x = makeQuestion(id, lv);
    if (x.type !== 'tf') continue;
    const res = x.answerText.split('richtig ist ')[1] ?? (x.claim ?? (x.expr ? x.prompt.split(' = ')[1] : '')).replace('Antwort: ', '');
    // Dieselbe Aufgabe mit der anderen Antwort (die Behauptung selbst spielt für die Tipps nur bei „Stimmt“ eine Rolle)
    const yes = { ...x, correct: true, answerText: 'Stimmt', ...(x.claim ? { claim: `Antwort: ${res}` } : x.expr ? { prompt: `${x.prompt.split(' = ')[0]} = ${res}` } : {}) };
    const no = { ...x, correct: false, answerText: res ? `Stimmt nicht – richtig ist ${res}` : 'Stimmt nicht' };
    assert.deepEqual(hints(yes), hints(no), `${id}/${lv}: ${x.prompt}`);
  }
});

test('Kein Tipp verrät das Ergebnis, und fast jede Aufgabe hat einen', () => {
  setSeed(5);
  let none = 0;
  let n = 0;
  for (const id of Object.keys(SKILLS)) for (const lv of [1, 2, 3]) for (let i = 0; i < 60; i++) {
    const x = makeQuestion(id, lv);
    const list = hints(x);
    n++;
    none += !list.length;
    assert.ok(list.length <= x.steps.length && !/undefined|NaN/.test(list.join()), id);
    // Hinter dem letzten Gleichheitszeichen darf das Ergebnis nicht stehen
    if (x.type === 'input') for (const s of list) assert.ok(!s.endsWith('= ' + x.answerText) && s !== x.answerText, `${id}/${lv}: ${x.prompt} → ${s}`);
  }
  assert.ok(none / n < 0.03, `${none} von ${n} ohne Tipp`);
});

test('Mit Tipp: kein Bonus, nicht in Folge, nicht im Tempo – sonst zählt die Aufgabe', () => {
  setSeed(3);
  const s = St.defaultState();
  St.addMistake(s, 'pw', 1);
  const l = new L.Lesson('train', Array.from({ length: 5 }, () => makeQuestion('pw', 1)), { now: 0 });
  let t = 0;
  for (let k = 0; k < 5; k++) {
    if (k < 2) {
      assert.ok(l.canHint);
      assert.equal(l.hint(), l.shownHints[0]);
      while (l.canHint) l.hint();
      assert.equal(l.hint(), null);
      right(l);
      assert.ok(l.hints > 0);
    } else right(l);
    l.submit((t += 4000));
    assert.equal(l.combo, Math.max(0, k - 1));
    assert.ok(!l.canHint);
    assert.equal(l.feedbackSub.includes('in Folge'), k === 4);
    if (!l.next((t += 1000))) assert.equal(l.hints, 0);
  }
  assert.deepEqual(l.log.map((a) => a.hint), [true, true, false, false, false]);
  const r = l.finish(s, t, '2026-12-01');
  assert.ok(!r.perfect && r.xp === 10 && r.tips === 2 && r.accuracy === 100);
  assert.equal(s.perfect, 0);
  assert.equal(s.comboBest, 3);
  const k = s.skills.pw;
  assert.deepEqual([k.t, k.c, k.k, k.ms, k.r.length], [5, 5, 3, 12000, 3]);
  const d = s.days['2026-12-01'];
  assert.deepEqual([d.t, d.c, d.rt, d.rn, d.ms], [5, 5, 12000, 3, 25000]);
  // Die drei ohne Tipp erledigen den offenen Fehler, einer mit Tipp nicht
  assert.equal(St.openMistakes(s), 0);
});

test('Ein offener Fehler ist mit Tipp nicht erledigt, eine falsche Antwort mit Tipp bleibt ein Fehler', () => {
  setSeed(4);
  const s = St.defaultState();
  St.addMistake(s, 'pw', 1);
  const m = L.mistakesLesson(s, { now: 0 });
  m.hint();
  right(m);
  m.submit(1000);
  assert.equal(m.next(2000), true);
  assert.equal(m.finish(s, 2000).fixed, 0);
  assert.equal(St.openMistakes(s), 1);
  const p = L.practiceLesson('pw', s, { now: 0 });
  p.hint();
  wrong(p);
  p.submit(1000);
  p.finish(s, 2000);
  assert.equal(St.openMistakes(s), 2);
  assert.equal(p.items.length, 9);
});

test('Tipps gibt es nicht in Blitzrunde, Probeprüfung und Einstufungstest', () => {
  const s = St.defaultState();
  for (const id of ['add', 'sub', 'pw', 'zj']) St.setSkillLevel(s, id, 2);
  for (const l of [L.blitzLesson(s), L.examLesson(s), L.jumpLesson(UNITS.length - 1, 0)]) assert.ok(!l.hasHints && !l.canHint && l.hint() === null, l.kind);
  for (const l of [L.skillLesson('pw', s), L.reviewLesson(2), L.dailyLesson(s), new L.Lesson('neu', [makeQuestion('pw', 1)])]) assert.ok(l.hasHints, l.kind);
});
