// Tests für die unterbrochene Lektion (js/saved.js)
import test from 'node:test';
import assert from 'node:assert/strict';
import * as St from '../js/state.js';
import * as L from '../js/lesson.js';
import { resumable, pack, unpack, valid, resume } from '../js/saved.js';
import { setSeed } from '../js/util.js';

const NOON = new Date(2026, 11, 1, 12).getTime();
const HOUR = 3600000;
const answer = (l, ok) => {
  const q = l.question;
  if (q.type === 'input') for (const c of ok ? String(q.answer).replace('.', ',') : '9999999') l.key(c);
  else l.choose(ok ? q.correct : q.type === 'tf' ? !q.correct : (q.correct + 1) % q.options.length);
};
const learner = () => {
  const s = St.defaultState('2026-11-01');
  for (const id of ['add', 'sub', 'mul', 'pw']) St.setSkillLevel(s, id, 2);
  St.addMistake(s, 'pw', 1);
  St.addMistake(s, 'mul', 1);
  return s;
};
/** Aufgaben ab k spielen: jede vierte falsch, jede fünfte mit Tipp */
const play = (l, k, to, t) => {
  for (; k < to; k++) {
    if (k % 5 === 4) l.hint();
    answer(l, k % 4 !== 1);
    l.submit((t += 3000));
    if (l.kind === 'exam' ? l.phase === 'over' : l.next((t += 1000))) return t;
  }
  return t;
};
const KINDS = {
  skill: (s) => L.skillLesson('pw', s, { now: NOON }),
  review: () => L.reviewLesson(0, { now: NOON }),
  practice: (s) => L.practiceLesson('mul', s, { now: NOON }),
  train: (s) => L.dailyLesson(s, { now: NOON }),
  mistakes: (s) => L.mistakesLesson(s, { now: NOON }),
  exam: (s) => L.examLesson(s, { now: NOON }),
  jump: () => L.jumpLesson(3, 0, { now: NOON }),
};

test('Fortgesetzt geht es genauso weiter wie ohne Unterbrechung', () => {
  for (const [kind, make] of Object.entries(KINDS)) {
    setSeed(21);
    const s = learner();
    const l = make(s);
    const t = play(l, 0, kind === 'mistakes' ? 1 : 3, NOON);
    // Tipp und halbe Eingabe gehören dazu
    l.hint();
    if (l.question.type === 'input') l.key('1');
    const s2 = structuredClone(s);
    const saved = unpack(pack(l, s, t + 500));
    assert.ok(saved && valid(saved, s2, t + 2 * HOUR), kind);
    const again = resume(saved, t + 2 * HOUR);
    assert.deepEqual(again.items, l.items);
    assert.deepEqual([again.input, again.hints, again.shownHints, again.progress, again.combo], [l.input, l.hints, l.shownHints, l.progress, l.combo]);
    const end = (x, S, from) => {
      setSeed(99);
      x.input = '';
      return x.finish(S, play(x, 3, 60, from), '2026-12-01');
    };
    // Dieselbe Bedenkzeit vor und nach der Pause; deren zwei Stunden zählen nicht
    const a = end(l, s, t + 500);
    const b = end(again, s2, t + 2 * HOUR);
    for (const r of [a, b]) r.missed.forEach((m) => delete m.q.id);
    assert.deepEqual(b, a, kind);
    for (const S of [s, s2]) (S.updatedAt = 0), S.hours.fill(0);
    assert.equal(St.toJSON(s2), St.toJSON(s), kind);
  }
});

test('Unterbrochen auf der Rückmeldung: richtig geht es weiter, ein Fehler wird noch einmal erklärt', () => {
  const s = learner();
  const l = KINDS.skill(s);
  answer(l, true);
  l.submit(NOON + 5000);
  let r = resume(unpack(pack(l, s, NOON + 6000)), NOON + HOUR);
  assert.deepEqual([r.phase, r.i, r.activeMs, r.askedAt], ['ask', 1, 6000, NOON + HOUR]);
  l.next(NOON + 6000);
  answer(l, false);
  l.submit(NOON + 8000);
  r = resume(unpack(pack(l, s, NOON + 9000)), NOON + HOUR);
  assert.deepEqual([r.phase, r.ok, r.givenText, r.feedbackSub], ['feedback', false, l.givenText, l.feedbackSub]);
  // Auch die letzte Antwort bleibt stehen: Mit „Weiter“ kommt das Ergebnis
  const m = L.skillLesson('add', s, { now: NOON });
  let t = NOON;
  for (;;) {
    answer(m, true);
    m.submit((t += 3000));
    if (m.i + 1 === m.items.length) break;
    m.next(t);
  }
  r = resume(unpack(pack(m, s, t)), t + HOUR);
  assert.equal(r.phase, 'feedback');
  assert.equal(r.next(t + HOUR), true);
});

test('Blitzrunde und Lektionen ohne Antwort werden nicht gesichert', () => {
  const s = learner();
  const l = KINDS.train(s);
  assert.equal(resumable(l), false);
  assert.equal(unpack(pack(l, s)), null);
  const b = L.blitzLesson(s);
  answer(b, true);
  b.submit();
  assert.equal(resumable(b), false);
  assert.equal(unpack(pack(b, s)), null);
});

test('Angeboten wird sie nur am selben Tag oder kurz danach, nicht nach Zurücksetzen und nicht, wenn sie schon geschafft ist', () => {
  const s = learner();
  const l = KINDS.skill(s);
  play(l, 0, 2, NOON);
  const at = (h) => new Date(2026, 11, 1, h).getTime();
  const x = unpack(pack(l, s, at(12)));
  assert.ok(valid(x, s, at(23.9)) && !valid(x, s, at(25)) && !valid(x, s, at(-10)));
  const late = unpack(pack(l, s, at(23)));
  assert.ok(valid(late, s, at(25)) && !valid(late, s, at(27)));
  // Dieselbe Stufe inzwischen auf dem anderen Gerät geschafft
  St.setSkillLevel(s, 'pw', 3);
  assert.ok(!valid(x, s, at(13)));
  // Eine schon geschaffte Lektion, die man absichtlich noch einmal spielt, bleibt fortsetzbar
  assert.ok(valid(unpack(pack(l, s, at(12))), s, at(13)));
  s.resetAt = at(12);
  assert.ok(!valid(unpack(pack(l, learner(), at(12))), s, at(13)));
  for (const [kind, done] of [
    ['review', (S) => (S.reviews.u1 = '2026-12-01')],
    ['jump', (S) => St.completeUnitsBefore(S, 3, '2026-12-01')],
    ['mistakes', (S) => (S.mistakes = {})],
  ]) {
    const S = learner();
    const m = KINDS[kind](S);
    play(m, 0, 1, NOON);
    const y = unpack(pack(m, S, NOON));
    assert.ok(valid(y, S, NOON), kind);
    done(S);
    assert.ok(!valid(y, S, NOON), kind);
  }
});

test('Beschädigte oder ältere Daten ergeben nichts, aber nie einen Fehler', () => {
  const s = learner();
  const l = KINDS.train(s);
  play(l, 0, 3, NOON);
  const good = pack(l, s, NOON);
  assert.ok(unpack(good));
  for (const raw of ['', 'null', '7', '[]', '{}', '{"v":1}', '{"v":1,"at":1,"lesson":null}', good.slice(0, -40), good.replace('"v":1', '"v":0')]) assert.equal(unpack(raw), null, raw.slice(0, 40));
  const broken = (change) => {
    const o = JSON.parse(good);
    change(o.lesson, o);
    return unpack(JSON.stringify(o));
  };
  for (const change of [
    (x) => (x.items = []), (x) => (x.items = 5), (x) => (x.items[4] = null), (x) => (x.items[0].q.skill = 'gibtsnicht'), (x) => (x.items[0].q.skill = 'toString'),
    (x) => (x.items[1].q.steps = null), (x) => (x.items[2].q.type = 'neu'), (x) => (x.items[0].q.level = 9), (x) => (x.i = 99), (x) => (x.i = -1), (x) => (x.slots = 0),
    (x) => (x.slots = 99), (x) => (x.log = []), (x) => (x.log[0].ms = null), (x) => (x.log[0].skill = 7), (x) => (x.phase = 'over'), (x) => (x.phase = 'feedback'),
    (x) => (x.askedAt = null), (x) => (x.input = '<b>'), (x) => (x.done = 'zwei'), (x) => (x.kind = 'blitz'), (x) => (x.kind = 'skill'), (x) => (x.kind = 'review'), (x) => (x.kind = 'jump'),
    (x) => (x.unit = 99), (x) => (x.missed = [{}]), (_, o) => (o.at = 'gestern'),
    // Damit ließe sich nicht mehr tippen, oder der Lernstand bekäme unmögliche Werte
    (x) => (x.input = 12), (x) => (x.input = []), (x) => (x.blitzEnd = 0), (x) => (x.activeMs = 1.5), (x) => (x.activeMs = -1), (x) => (x.activeMs = 1e300),
    (x) => (x.right = 1e300), (x) => (x.slots = -1), (x) => (x.log[0].lv = 0), (x) => (x.log[0].ms = 1e300), (x) => (x.items[0].q.level = 0),
  ]) assert.equal(broken(change), null, String(change));
  // Jedes einzelne Feld gelöscht: Entweder passt der Anfangswert oder es gibt nichts zum Fortsetzen
  for (const k of Object.keys(JSON.parse(good).lesson)) assert.doesNotThrow(() => broken((x) => delete x[k]), k);
  assert.ok(broken((x) => (x.neuesFeld = 1)));
});
