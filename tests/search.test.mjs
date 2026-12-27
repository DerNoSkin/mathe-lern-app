// Tests für Suche und Formelsammlung im Tab „Wissen“
import test from 'node:test';
import assert from 'node:assert/strict';
import { search, formulas, fold, WORDS } from '../js/search.js';
import { spoken } from '../js/i18n.js';
import { SKILLS, UNITS } from '../js/curriculum/index.js';

const ids = (q) => search(q).map((h) => h.id);
const text = (pieces) => pieces.map(([t]) => t).join('');
const marked = (pieces) => pieces.filter(([, hit]) => hit).map(([t]) => t);

test('Jedes Thema wird über seinen Titel gefunden, auch klein geschrieben und halb getippt', () => {
  for (const s of Object.values(SKILLS)) {
    for (const q of [s.title, s.title.toLowerCase(), s.title.toUpperCase(), s.title.slice(0, -2)]) assert.equal(ids(q)[0], s.id, q);
    assert.ok(search(s.title)[0].title.some(([, hit]) => hit), s.title);
  }
});

test('Stichwörter: gehören zu echten Themen, jedes führt dorthin', () => {
  for (const [id, words] of Object.entries(WORDS)) {
    assert.ok(SKILLS[id], id);
    for (const w of words) assert.ok(ids(w).includes(id), `${w} → ${id}`);
  }
});

test('Ein Thema ohne Stichwörter wird über Titel, Formeln, Beispiele und Tipps gefunden', () => {
  assert.ok(!WORDS.m5 && !WORDS.m9);
  for (const q of ['Rechnen über 10', '· 1.000 : 8', '14 · 25', 'glatt teilen']) assert.equal(ids(q)[0], 'm5', q);
  assert.equal(ids('Ziffern auseinanderziehen')[0], 'm9');
});

test('Gängige Begriffe, die so nicht auf der Karte stehen', () => {
  const want = { MwSt: 'bn', Mehrwertsteuer: 'bn', umsatzsteuer: 'bn', USt: 'bn', Rabatt: 'bn', Skonto: 'bn', Dispo: 'ztz', Dispozinsen: 'ztz', Effektivzins: 'zp', Wechselkurs: 'fx1', Kontokorrent: 'zzz', 'p.a.': 'zj', Hypothek: 'ann', Anuität: 'ann', Zinsdivisor: 'zzz', Plus: 'add', 36000: 'ztz' };
  // Neue Einheiten dürfen dazwischenrutschen, aber nicht das passende Thema nach hinten drängen
  for (const [q, id] of Object.entries(want)) assert.ok(ids(q).slice(0, 3).includes(id), q);
});

test('Umlaute, ß, geschützte Leerzeichen, Tausenderpunkte und Endungen', () => {
  for (const q of ['Währung', 'waehrung', 'WÄHRUNG', 'wahrung', 'Wa\u0308hrung']) {
    assert.deepEqual(ids(q), ids('Währung'), q);
    for (const id of ['fx1', 'fx2', 'fx3']) assert.ok(ids(q).includes(id), q);
  }
  assert.deepEqual(ids('groß'), ids('gross'));
  for (const q of ['19 %', '19%', '19\u00a0%', ' 19  % ']) {
    assert.deepEqual(search(q), search('19 %'), q);
    assert.deepEqual(marked(search(q).find((h) => h.id === 'bn').text), ['19\u00a0%'], q);
  }
  assert.deepEqual(ids('12000'), ids('12.000'));
  assert.equal(ids('Prozentsätze')[0], 'ps');
  assert.equal(ids('Dreisätze')[0], 'prop');
  assert.equal(ids('Zinseszinseffekt')[0], 'zz');
});

test('Zahlen werden nur ganz gefunden: 5 steckt nicht in 250, 1.000 nicht in 11.000', () => {
  for (const q of ['5', '72', '1,1', '1.200']) {
    for (const h of search(q)) for (const m of marked([...h.title, ...h.text])) assert.equal(m, q);
  }
  assert.equal(ids('72er')[0], 'r72');
  assert.equal(ids('72er-Regel')[0], 'r72');
  assert.equal(ids('72')[0], 'r72');
});

test('Mehrere Wörter und ganze Fragen', () => {
  assert.equal(ids('Wie berechne ich den Grundwert?')[0], 'gw');
  assert.equal(ids('Monatszinsen berechnen')[0], 'zm');
  assert.ok(ids('brutto netto').includes('bn'));
  assert.deepEqual(ids('Rabatt Quantenphysik'), ids('Rabatt'));
  assert.ok(ids('Dividende Devisen').includes('akt') && ids('Dividende Devisen').includes('fx3'));
});

test('Leere, unsinnige und gefährliche Eingaben', () => {
  for (const q of ['', '   ', '\u00a0', 'Quantenphysik', 'asdf', '😀', '**', '[', '\\', '<b>', '𝄞x𝄞']) assert.deepEqual(search(q), [], JSON.stringify(q));
  for (const q of ['%', '·', '*', '×', 'x', '−', '-', ':', '€', '?', '.', 'ⁿ', '/', '„', '(', 'a'.repeat(5000)]) assert.ok(Array.isArray(search(q)), q);
  assert.deepEqual(ids('%'), ids('% %'));
  assert.deepEqual(ids('*'), ids('·'));
  assert.ok(ids('%').includes('p10') && ids('·').includes('m5'));
  assert.ok(ids('wie').length, 'nur ein Füllwort: danach wird gesucht');
});

test('Fundstellen: Stücke ergeben den Text, lange Texte sind gekürzt', () => {
  for (const q of ['Zins', 'Kapital', 'Bank', 'Prozent', '%', 'e', 'Kauf', 'Geldkurs', 'Tilgungsanteil', 'Notar']) {
    for (const h of search(q)) {
      const s = SKILLS[h.id];
      assert.equal(text(h.title), s.title);
      assert.ok(text(h.text).length <= 94 + s.desc.length, text(h.text));
      assert.ok(marked(h.title).length + marked(h.text).length > 0, `${q}: ${h.id} ohne Fundstelle`);
      assert.ok(!text(h.text).includes('**'));
      for (const [t] of [...h.title, ...h.text]) assert.ok(t.length > 0);
    }
  }
  assert.equal(marked(search('Notar')[0].text)[0], 'Notar');
  // Ein Zeichen bleibt ein Zeichen, sonst säßen die Fundstellen falsch
  for (const s of Object.values(SKILLS)) for (const t of [s.title, s.desc, JSON.stringify(s.card)]) assert.equal(fold(t).length, t.length, s.id);
});

test('Formel gesucht: Der Treffer zeigt sie gleich', () => {
  assert.deepEqual(search('Prozentwert')[0], { id: 'pw', kind: 'f', title: [['Prozentwert', true]], text: [['= Grundwert · Prozentsatz : 100', false]] });
  assert.deepEqual(search('jahreszinsen kapital')[0].text, [['= ', false], ['Kapital', true], [' · Zinssatz : 100', false]]);
});

test('Formelsammlung enthält jede Formel der Lernkarten genau einmal, nach Einheiten', () => {
  const all = Object.values(SKILLS).flatMap((s) => s.card.filter((b) => b.f).map((b) => b.f));
  const list = formulas();
  const full = (id, f) => (f.startsWith('=') ? `${SKILLS[id].title} ${f}` : f);
  assert.deepEqual(list.flatMap((g) => g.topics.flatMap((t) => t.formulas.map((f) => full(t.id, f)))), all);
  for (const g of list) for (const t of g.topics) assert.equal(SKILLS[t.id].unit, g.unit);
  assert.ok(list.every((g) => g.topics.length && UNITS[g.unit]));
});

test('Formeln werden gesprochen, wie man sie liest', () => {
  assert.equal(spoken('Prozentwert = Grundwert · Prozentsatz : 100'), 'Prozentwert = Grundwert mal Prozentsatz geteilt durch 100');
  assert.equal(spoken('· 5 = · 10 : 2'), 'mal 5 = mal 10 geteilt durch 2');
  assert.equal(spoken('**Kunde** kauft → Geldkurs'), 'Kunde kauft, also Geldkurs');
});
