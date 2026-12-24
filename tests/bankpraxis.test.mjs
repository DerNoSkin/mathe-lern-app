// Einheit 12: rechnet jede Aufgabe allein aus ihrem Text nach; dazu Weiterlernen und Abgleich mit älteren Apps.
import test from 'node:test';
import assert from 'node:assert/strict';
import { SKILLS, UNITS, NODES } from '../js/curriculum/index.js';
import { makeWrong } from '../js/engine.js';
import { setSeed, clean } from '../js/util.js';
import * as St from '../js/state.js';

/** Alle Zahlen eines Textes, „1.200,50“ → 1200.5 */
const nums = (t) => [...t.matchAll(/\d+(?:\.\d{3})*(?:,\d+)?/g)].map((m) => Number(m[0].replace(/\./g, '').replace(',', '.')));

/** Fachliche Rechnung zu einer Aufgabe: [Muster in Aufgabe oder Frage, Zahlen des Textes → Ergebnis] */
const RULES = {
  fon: [
    [/Wie hoch ist der Ausgabepreis/, ([R, p]) => R * (1 + p / 100)],
    [/\(Ausgabepreis\)/, ([B, A]) => B / A],
    [/Ausgabeaufschlag: /, ([R, p, B]) => B / (R * (1 + p / 100))],
    [/Sparplan/, ([S, , a, , b]) => S / a + S / b],
    [/Fondsanteile zu je/, ([n, A, R, x]) => n * (R + x - A)],
    [/Wie hoch ist der Rücknahmepreis/, ([A, p]) => A / (1 + p / 100)],
    [/Ertrag sind das auf den Kaufpreis/, ([A, R, x]) => ((R + x - A) / A) * 100],
  ],
  abg: [
    [/steuerpflichtig\?/, ([E, F]) => E - F],
    [/Dividende/, ([E]) => E * 0.25],
    [/noch frei\?/, ([F, u]) => F - u],
    [/Bank ein \(ohne/, ([E, F]) => (E - F) * 0.25],
    [/Solidaritätszuschlag \(/, ([T]) => T * 0.055],
    [/Gutschrift/, ([E, F]) => E - (E - F) * 0.25 * 1.055],
    [/höchstens/, ([F, p]) => (F / p) * 100],
    [/Festgeld bringen/, ([K, p, F]) => ((K * p) / 100 - F) * 0.25],
  ],
  skt: [
    [/Tage länger/, ([f, , z]) => z - f],
    [/verzichtet auf/, ([s, t]) => (s * 360) / t],
    [/Zinssatz des Lieferantenkredits/, ([f, s, z]) => (s * 360) / (z - f)],
    [/spart man/, ([G, f, s, z, kk]) => (G * s) / 100 - (G * (1 - s / 100) * kk * (z - f)) / 36000],
  ],
  kez: [
    [/Bilanzsumme eines Betriebs/, ([B, E]) => (E / B) * 100],
    [/Eine Aktie kostet/, ([K, e]) => K / e],
    [/Eine Bilanz zeigt/, ([E, F]) => (E / (E + F)) * 100],
    [/Eine GmbH|Ein Händler/, ([G, W]) => (W / G) * 100],
    [/Gesamtkapitalrentabilität/, ([G, W, Z]) => ((W + Z) / G) * 100],
    [/Eigenkapital fehlt/, ([p, B, E]) => (B * p) / 100 - E],
    [/Mio\. Aktien/, ([n, W, K]) => K / (W / n)],
  ],
};

for (const id of Object.keys(RULES)) {
  test(`Einheit 12, ${id}: Ergebnis folgt aus dem Text, Falschantworten sind brauchbar`, () => {
    const used = new Set();
    for (let lv = 1; lv <= 3; lv++) {
      for (let k = 1; k <= 600; k++) {
        setSeed(k * 31 + lv);
        const r = SKILLS[id].gen(lv);
        const text = `${r.story} ${r.q}`;
        if (r.tf !== undefined) {
          // Lohnt sich der Kontokorrentkredit? Nur, wenn er mit deutlichem Abstand billiger ist, sonst deutlich teurer
          const [f, s, z, kk] = nums(r.story);
          const year = (s * 360) / (z - f);
          assert.equal(r.tf, year > kk, text);
          assert.ok(Math.abs(year - kk) >= 1, `zu knapp: ${text}`);
          continue;
        }
        const i = RULES[id].findIndex(([re]) => re.test(text));
        assert.ok(i >= 0, `keine Regel: ${text}`);
        used.add(i);
        assert.equal(r.a, clean(RULES[id][i][1](nums(r.story))), text);
        assert.ok(r.wrong.every((w) => w > 0), text);
        assert.equal(new Set(makeWrong(r.a, r.wrong)).size, 3, text);
      }
    }
    assert.equal(used.size, RULES[id].length, 'jede Aufgabenart kommt vor');
  });
}

test('Wer elf Einheiten geschafft hat, lernt bei Einheit 12 weiter und behält alle Erfolge', () => {
  const s = St.defaultState();
  St.completeUnitsBefore(s, 11);
  s.ach.all = '2026-12-01';
  assert.deepEqual(NODES[St.currentNode(s)], { type: 'skill', unit: 11, skill: UNITS[11].skills[0].id });
  St.newAchievements(s);
  assert.ok(!s.ach.u12);
  St.completeUnitsBefore(s, 12);
  assert.equal(St.currentNode(s), NODES.length);
  assert.deepEqual(St.newAchievements(s).map((a) => a.id), ['u12']);
  assert.equal(s.ach.all, '2026-12-01');
});

test('Abgleich mit einer älteren App verliert nichts aus Einheiten, die sie nicht kennt', () => {
  const now = St.defaultState();
  now.updatedAt = 100;
  now.skills.neu = { ...St.newSkill(), lv: 2, c: 9, t: 10, seen: true };
  now.reviews.u99 = '2026-12-20';
  // Alte App: unbekannte Fertigkeiten, Tresore und Erfolge bleiben im Stand
  const old = St.normalize(JSON.parse(St.toJSON(now)));
  assert.deepEqual([old.skills.neu.lv, old.reviews.u99], [2, '2026-12-20']);
  // Offene Fehler wirft sie weg. Hat sie zu dem Thema nichts beantwortet, bleiben sie hier trotzdem offen
  const mine = structuredClone(now);
  mine.skills.fon = { ...St.newSkill(), lv: 1, c: 6, t: 8, seen: true };
  mine.mistakes = { 'fon:1': 2, 'add:1': 1 };
  mine.skills.add = { ...St.newSkill(), lv: 3, c: 20, t: 21, seen: true };
  const base = structuredClone(mine);
  const remote = structuredClone(mine);
  remote.updatedAt = 200;
  delete remote.mistakes['fon:1'];
  assert.deepEqual(St.mergeSync(mine, remote, base).mistakes, { 'add:1': 1, 'fon:1': 2 });
  // Wurde dort geübt, zählt der fremde Stand
  St.recordAnswer(remote, 'add', true);
  delete remote.mistakes['add:1'];
  assert.deepEqual(St.mergeSync(mine, remote, base).mistakes, { 'fon:1': 2 });
  // Ebenso ohne gemeinsamen Ausgangsstand, etwa mit einem Sicherungscode der alten App
  assert.deepEqual(St.merge(mine, remote).mistakes, { 'fon:1': 2 });
  assert.deepEqual(St.merge(remote, mine).mistakes, { 'fon:1': 2 });
  // Hier erledigt und dort verworfen: bleibt erledigt
  St.fixMistake(mine, 'fon', 1);
  assert.deepEqual(St.mergeSync(mine, remote, base).mistakes, { 'fon:1': 1 });
});
