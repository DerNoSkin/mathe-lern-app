// Prüft alle Aufgabengeneratoren: richtige, glatte Ergebnisse und passende Lösungswege.
import test from 'node:test';
import assert from 'node:assert/strict';
import { UNITS, SKILLS, NODES, LEVELS } from '../js/curriculum/index.js';
import { finalize, check, skillLesson, reviewLesson, jumpLesson, mixedLesson } from '../js/engine.js';
import { setSeed, fmt, hasMaxDec, withUnit, clean } from '../js/util.js';

const N = Number(process.env.SAMPLES || 300);
const BAD = /NaN|undefined|Infinity|null|\[object/;

/** Wertet einen deutschen Rechenausdruck aus ("12,50 € + 7,50 €", "15 % von 240 €", "4.500 : 6"). */
function evalExpr(q) {
  let s = q.replace(/\u00a0/g, ' ').replace(/€/g, '').replace(/\s*≈\s*\?$/, '');
  s = s.replace(/(\d)\.(?=\d{3}(\D|$))/g, '$1'); // Tausenderpunkte
  s = s.replace(/(\d),(\d)/g, '$1.$2');
  s = s.replace(/([\d.]+)\s*%\s*von\s*([\d.]+)/g, '($1/100*$2)');
  s = s.replace(/·/g, '*').replace(/:/g, '/').replace(/−/g, '-');
  if (!/^[\d\s.+\-*/()]+$/.test(s)) return null;
  // eslint-disable-next-line no-new-func
  return Function(`return (${s});`)();
}

for (const u of UNITS) {
  for (const s of u.skills) {
    for (let lv = 1; lv <= LEVELS; lv++) {
      test(`${u.id}/${s.id} Stufe ${lv}`, () => {
        setSeed(1000 * lv + s.id.length * 7 + u.index);
        for (let i = 0; i < N; i++) {
          const raw = s.gen(lv);
          const ctx = `${s.id} L${lv}: ${JSON.stringify(raw)}`;
          assert.ok(typeof raw.q === 'string' && raw.q.length > 0, 'Frage fehlt: ' + ctx);
          assert.ok(Array.isArray(raw.steps) && raw.steps.length > 0, 'Lösungsweg fehlt: ' + ctx);
          const texts = [raw.q, raw.story || '', raw.label || '', ...raw.steps, ...(raw.options || [])];
          for (const t of texts) {
            assert.equal(typeof t, 'string', 'Text ist kein String: ' + ctx);
            assert.ok(!BAD.test(t), 'Ungültiger Text: ' + t + ' | ' + ctx);
          }
          if (raw.options) {
            assert.ok(raw.options.length >= 2, 'Zu wenige Optionen: ' + ctx);
            assert.equal(new Set(raw.options).size, raw.options.length, 'Doppelte Optionen: ' + ctx);
            assert.ok(raw.correct >= 0 && raw.correct < raw.options.length, 'Korrekt-Index falsch: ' + ctx);
          } else if (raw.tf !== undefined) {
            assert.equal(typeof raw.tf, 'boolean', ctx);
          } else {
            assert.ok(Number.isFinite(raw.a), 'Antwort keine Zahl: ' + ctx);
            assert.ok(raw.a >= 0, 'Negative Antwort: ' + ctx);
            assert.ok(hasMaxDec(raw.a, raw.dec || 2), 'Zu viele Nachkommastellen: ' + ctx);
            // Der Lösungsweg muss das Ergebnis enthalten
            const all = raw.steps.join(' ');
            assert.ok(all.includes(fmt(raw.a)) || all.includes(withUnit(raw.a, raw.unit || '')), 'Ergebnis fehlt im Lösungsweg: ' + ctx);
            // Rechenausdrücke unabhängig nachrechnen
            if (raw.expr) {
              const v = evalExpr(raw.q);
              assert.ok(v !== null, 'Ausdruck nicht auswertbar: ' + raw.q);
              assert.ok(Math.abs(clean(v) - raw.a) < 1e-6, `Falsches Ergebnis: ${raw.q} = ${v}, erwartet ${raw.a}`);
            }
            // Finalisierte Aufgabe muss mit der richtigen Antwort bestehen
            const q = finalize(raw, s, lv, { forceInput: true });
            assert.equal(q.type, 'input');
            assert.ok(check(q, fmt(raw.a).replace(/\./g, '')), 'Prüfung schlägt fehl: ' + ctx);
            assert.ok(!check(q, String(raw.a + 1).replace('.', ',')), 'Falsche Antwort wird akzeptiert: ' + ctx);
          }
          // Varianten (Auswahl / Stimmt das?) müssen konsistent sein
          const fq = finalize(raw, s, lv);
          if (fq.type === 'choice') {
            assert.equal(new Set(fq.options).size, fq.options.length, 'Doppelte Optionen nach finalize: ' + JSON.stringify(fq));
            assert.ok(check(fq, fq.correct));
          } else if (fq.type === 'tf') {
            assert.ok(check(fq, fq.correct));
            assert.ok(!check(fq, !fq.correct));
          }
        }
      });
    }
  }
}

test('Lernpfad hat für jede Einheit eine Wiederholung', () => {
  assert.equal(NODES.filter((n) => n.type === 'review').length, UNITS.length);
  assert.equal(NODES.filter((n) => n.type === 'skill').length, Object.keys(SKILLS).length);
});

test('Lektionen haben eindeutige Aufgaben und starten mit Eingabe', () => {
  setSeed(42);
  for (const id of Object.keys(SKILLS)) {
    for (let lv = 1; lv <= LEVELS; lv++) {
      const l = skillLesson(id, lv);
      assert.ok(l.length >= 6, `${id} L${lv}: nur ${l.length} Aufgaben`);
      const keys = l.map((q) => q.prompt + q.story + (q.claim || ''));
      assert.equal(new Set(keys).size, keys.length, `${id}: doppelte Aufgaben`);
    }
  }
  for (let u = 0; u < UNITS.length; u++) {
    const r = reviewLesson(u, 10, u > 0 ? UNITS[u - 1].skills.map((s) => s.id) : []);
    assert.ok(r.length >= 8);
  }
  const j = jumpLesson(0, 3);
  assert.ok(j.length >= 6 && j.every((q) => q.type === 'input' || q.type === 'choice' || q.type === 'tf'));
  const m = mixedLesson([{ id: 'add', lv: 2, w: 1 }, { id: 'pw', lv: 1, w: 3 }], 10);
  assert.equal(m.length, 10);
});
