// Übersetzungen: vollständig, Zahlen und Formen richtig, und auf Deutsch bleibt alles, wie es ist
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import en from '../js/lang/en.js';
import pl from '../js/lang/pl.js';
import * as I from '../js/i18n.js';
import { SKILLS } from '../js/curriculum/index.js';
import { finalize } from '../js/engine.js';
import { hints } from '../js/hints.js';
import { search } from '../js/search.js';
import { setSeed } from '../js/util.js';
import { check, learnTexts, uiTexts } from '../tools/lang.mjs';

const texts = new Map([...learnTexts(300), ...(await uiTexts())]);
const NB = '\u00a0';
/** In einer Sprache rechnen und danach zurück auf Deutsch */
const using = (id, dict, fn) => {
  I.useLang(id, dict);
  try {
    return fn();
  } finally {
    I.useLang('de');
  }
};

for (const [id, dict] of [['en', en], ['pl', pl]]) {
  test(`${id}: jeder Text ist übersetzt, Platzhalter und Formen passen`, () => {
    assert.deepEqual(check(id, dict, texts).bad, []);
  });

  test(`${id}: ganze Aufgaben ohne deutsche Reste und offene Platzhalter`, () => {
    using(id, dict, () => {
      for (const s of Object.values(SKILLS)) {
        for (let i = 0; i < 90; i++) {
          setSeed(9e6 + i);
          const q = finalize(s.gen(1 + (i % 3)), s, 1 + (i % 3));
          for (const x of [q.label, q.story, q.prompt, q.claim, q.unit, q.answerText, ...(q.options || []), ...q.steps, ...hints(q)].filter(Boolean)) {
            const y = I.tr(x);
            assert.ok(!/[{}#@]|undefined|NaN/.test(y.replace('(#)', '')), `${x} → ${y}`);
            // Jede Zahl der Aufgabe kommt auch in der Übersetzung vor
            const digits = (t) => (t.match(/\d+/g) || []).join('');
            const have = new Set(y.replace(/(\d)[,. \u00a0](?=\d)/g, '$1').match(/\d+/g));
            if (!(dict.free || []).includes(I.split(x).key)) for (const n of x.replace(/\d{2}\.\d{2}\./g, '').match(/\d[\d.,]*/g) || []) assert.ok([...have].some((h) => h.includes(digits(n))) || digits(n).length < 2, `${n} fehlt: ${x} → ${y}`);
          }
        }
      }
      setSeed(null);
      assert.deepEqual([...I.missing], []);
    });
  });

  test(`${id}: übersetzte Zeichen der Themen gibt es wirklich`, () => {
    const have = new Set(Object.values(SKILLS).map((s) => s.sym));
    for (const k of Object.keys(dict.symbols)) assert.ok(have.has(k), k);
  });

  test(`${id}: Suchwörter gehören zu echten Themen, jedes Thema findet sich über seinen Titel`, () => {
    assert.deepEqual(Object.keys(dict.words).filter((k) => !SKILLS[k]), []);
    using(id, dict, () => {
      for (const s of Object.values(SKILLS)) assert.ok(search(I.tr(s.title)).slice(0, 3).some((h) => h.id === s.id), `${s.id}: ${I.tr(s.title)}`);
    });
  });
}

test('Zahlen, Beträge und Datum in der Schreibweise der Sprache', () => {
  using('en', en, () => {
    assert.equal(I.tr(`1.234,50${NB}€ · 12${NB}% : 4`), '€1,234.50 × 12% ÷ 4');
    assert.equal(I.typing('1250,5'), '1,250.5');
    assert.deepEqual([I.shortDate('2026-03-05'), I.longDate('2026-03-05'), I.dayName('2026-03-05')], [`5${NB}Mar`, '5 March 2026', 'Thu']);
    assert.equal(I.duration(65 * 60000), `1${NB}hr 5${NB}min`);
  });
  using('pl', pl, () => {
    assert.equal(I.tr(`1.234,50${NB}€ · 12${NB}%`), `1${NB}234,50${NB}€ · 12%`);
    assert.equal(I.typing('1250,5'), `1${NB}250,5`);
    assert.deepEqual([I.shortDate('2026-03-05'), I.longDate('2026-03-05'), I.dayName('2026-03-05')], ['5.03', '5 marca 2026', 'czw.']);
  });
});

test('Formen nach der Zahl', () => {
  using('en', { text: { '# Tage': '{1} {1:day|days}' } }, () => assert.deepEqual(['1 Tag', '2 Tage', '21 Tage', '2,5 Tage'].map((x) => I.tr(x)), [`1${NB}day`, `2${NB}days`, `21${NB}days`, `2.5${NB}days`]));
  using('pl', { text: { '# Tage': '{1} {1:dzień|dni|dni|dnia}' } }, () => assert.deepEqual(['1 Tag', '2 Tage', '5 Tage', '2,5 Tage'].map((x) => I.tr(x)), [`1${NB}dzień`, `2${NB}dni`, `5${NB}dni`, `2,5${NB}dnia`]));
  using('pl', { text: { '# Jahre': '{1} {1:rok|lata|lat|roku}' } }, () => assert.deepEqual([1, 4, 5, 12, 22, 25, 112].map((n) => I.tr(`${n} Jahre`).split(NB)[1]), ['rok', 'lata', 'lat', 'lat', 'lata', 'lat', 'lat']));
});

test('Auf Deutsch bleibt jeder Text unverändert', () => {
  for (const { ex } of texts.values()) assert.equal(I.tr(ex), ex);
  assert.deepEqual([I.shortDate('2026-03-05'), I.shortDateYear('2026-12-21'), I.longDate('2026-12-21'), I.monthDate('2026-12-21')], ['5.3.', '21.12.2026', '21. Dezember 2026', 'Dezember 2026']);
});

test('Unbekannter Text erscheint auf Deutsch und wird gemerkt', () => {
  using('en', { text: {} }, () => {
    assert.equal(I.tr('Gibt es nicht 5'), 'Gibt es nicht 5');
    assert.deepEqual([...I.missing], ['Gibt es nicht #']);
  });
});

test('Wörterbücher laden auch offline', async () => {
  const sw = await readFile(new URL('../sw.js', import.meta.url), 'utf8');
  for (const { id } of I.LANGS.slice(1)) assert.ok(sw.includes(`js/lang/${id}.js`), id);
});
