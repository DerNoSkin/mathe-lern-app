// Nachschlagen: Suche in den Lernkarten und Formelsammlung.
// Gegenstück: ios/KopfkapitalCore/…/Search.swift – beide liefern dieselben Treffer (Vergleichsdaten in tools/ios-fixtures.mjs).
import { UNITS, SKILLS } from './curriculum/index.js';
import { tr, lang, rules, extra } from './i18n.js';

/** Übliche Begriffe, die so nicht auf der Karte stehen. Ein Thema ohne Eintrag wird über seine Texte gefunden. */
export const WORDS = {
  add: ['Addition', 'Plus', 'Summe'],
  sub: ['Subtraktion', 'Minus', 'Differenz'],
  mul: ['Multiplikation', 'Mal', 'Produkt'],
  div: ['Division', 'Geteilt', 'Quotient'],
  dbl: ['Doppelt', 'Halb'],
  est: ['Schätzen', 'Näherung', 'Überschlagsrechnung'],
  eadd: ['Addition', 'Geld', 'Summe'],
  chg: ['Kasse', 'Restgeld', 'Herausgeben'],
  dmul: ['Dezimalzahl', 'Multiplikation'],
  ddiv: ['Division', 'Dividieren', 'Geld'],
  prop: ['Direkter Dreisatz', 'Verhältnis'],
  anti: ['Antiproportional', 'Indirekter Dreisatz'],
  avg: ['Mittel', 'Gewichteter Durchschnitt', 'Durchschnittskurs'],
  split: ['Verteilungsschlüssel', 'Aufteilung', 'Gewinnverteilung', 'Gesellschafter'],
  frac: ['Bruchrechnen', 'Anteil'],
  p10: ['Prozentrechnen'],
  pw: ['Prozentrechnen', 'Provision', 'Anteil'],
  ps: ['Prozentrechnen', 'Prozentsätze', 'Anteil'],
  gw: ['Prozentrechnen', 'Ausgangswert'],
  bn: ['Mehrwertsteuer', 'Umsatzsteuer', 'USt', 'Nachlass', 'Preisnachlass', 'Zuschlag', 'Preiserhöhung', 'Kalkulation'],
  pp: ['Steigerung', 'Rückgang', 'Zunahme', 'Wachstum', 'Zinserhöhung'],
  zj: ['p.a.', 'Guthabenzinsen', 'Habenzinsen', 'Sparbuch', 'Festgeld', 'Zinsformel'],
  zm: ['Quartal', 'Festgeld', 'Zinsformel', 'Teiler 1.200'],
  zt: ['Datum', 'Tageberechnung', 'act/360'],
  ztz: ['Dispokredit', 'Dispozinsen', 'Überziehungszinsen', 'Sollzinsen', 'Verzugszinsen', 'Tagesgeld', 'Zinsformel', 'Teiler 36.000'],
  zzz: ['Zinsdivisor', 'Dispokredit', 'Dispozinsen', 'Überziehungszinsen', 'Sollzinsen', 'Kontoabschluss', 'Kaufmännische Zinsformel'],
  zp: ['Zinssätze', 'Effektivzins', 'Zinsfuß', 'Verzinsung', 'Rendite'],
  zk: ['Startkapital', 'Anfangskapital', 'Anlagebetrag'],
  zd: ['Dauer', 'Zeitraum', 'Anlagedauer'],
  zz: ['Zinseszinsformel', 'Aufzinsen', 'Sparen'],
  r72: ['Regel 72', 'Kapital verdoppeln', 'Geldentwertung'],
  akt: ['Börse', 'Wertpapiere', 'Depot', 'Kursgewinn', 'Ausschüttung'],
  anl: ['Wertpapiere', 'Rentenpapiere', 'Bundesanleihe', 'Pfandbrief', 'Obligation', 'Schuldverschreibung', 'Bond', 'Rendite'],
  fx1: ['Wechselkurs', 'Währung umrechnen', 'Dollar', 'Franken', 'Pfund', 'Devisenkurs'],
  fx2: ['Wechselkurs', 'Währung umrechnen', 'Dollar', 'Franken', 'Pfund', 'Devisenkurs'],
  fx3: ['Wechselkurs', 'Ankaufskurs', 'Verkaufskurs', 'Spread', 'Währung'],
  rate: ['Ratenkredit', 'Konsumentenkredit', 'Effektivzins', 'Finanzierung', 'Sparrate'],
  ann: ['Anuität', 'Hypothek', 'Immobilienkredit', 'Baufinanzierung', 'Tilgungsplan'],
  bel: ['Hypothek', 'Immobilienkredit', 'Grundschuld', 'Hauskauf', 'Kreditsicherheit'],
  fon: ['ETF', 'Fonds', 'Agio', 'Wertpapiere', 'Depot', 'Fondssparplan', 'Ausgabepreis'],
  abg: ['Kapitalertragsteuer', 'KESt', 'Solidaritätszuschlag', 'Sparerpauschbetrag', 'Freibetrag', 'Zinsabschlag', 'Steuern'],
  skt: ['Skontoabzug', 'Zahlungsziel', 'Lieferantenkredit', 'Verkäuferkredit', 'Effektivzins'],
  kez: ['EK-Quote', 'Rentabilität', 'Rendite', 'Bilanzanalyse', 'Return on Investment', 'ROI'],
};
/** Füllwörter in ganzen Fragen („Wie berechne ich den Grundwert?“) */
const FILLER =
  'wie was viel der die das den dem des ein eine einen ist sind und oder von vom fur mit in im zu zum zur ich man berechne berechnet berechnen berechnung rechne rechnet rechnen formel formeln';

// ---------- Vergleichen ----------
// ä → a, × → · …: immer ein Zeichen für ein Zeichen, damit die Fundstellen zum Text passen
const SAME = { ä: 'a', ö: 'o', ü: 'u', ß: 's', '\u00a0': ' ', '\u202f': ' ', '\t': ' ', '\n': ' ', '−': '-', '–': '-', '×': '·', '*': '·', '÷': ':', '„': '"', '“': '"', '”': '"', ą: 'a', ć: 'c', ę: 'e', ł: 'l', ń: 'n', ó: 'o', ś: 's', ź: 'z', ż: 'z' };
export const fold = (s) => s.normalize('NFC').toLowerCase().replace(/[^a-z0-9 ]/g, (c) => SAME[c] ?? c);
const digit = (c) => c >= '0' && c <= '9';
const letter = (c) => (c >= 'a' && c <= 'z') || digit(c);

/** Steht an Stelle i ein Tausendertrennzeichen? 1.250, englisch 1,250, polnisch 1 250 */
const grouped = (t, i) => t[i] === fold(rules.group) && digit(t[i - 1] ?? '') && (t[i] !== ' ' || /^\d{3}(?!\d)/.test(t.slice(i + 1, i + 5)));
/** Steht word im Text t ab Stelle i? Ergebnis: Ende der Fundstelle oder -1. „ae“ und „ss“ gelten auch für ä und ß, 36000 auch für 36.000. */
function at(t, i, word) {
  let k = i;
  for (let j = 0; j < word.length; j++) {
    const c = word[j];
    if (k > i && digit(c) && grouped(t, k)) k++;
    if (t[k] === c) k++;
    else if (!(j && ((c === 'e' && 'aou'.includes(word[j - 1])) || (c === 's' && word[j - 1] === 's')))) return -1;
  }
  return k;
}

const comma = (t, i) => (t[i] === ' ' ? grouped(t, i) : (t[i] === '.' || t[i] === ',') && digit(t[i - 1] ?? '') && digit(t[i + 1] ?? ''));

/** Alle Fundstellen [von, bis, ganzesWort]. Kurze Wörter zählen nur am Wortanfang, Zahlen nur ganz: „5“ steckt weder in 250 noch in 5.000. */
function places(t, word) {
  const out = [];
  const number = digit(word[0]);
  const anywhere = !letter(word[0]) || (!number && word.length > 3);
  for (let i = 0; i < t.length; i++) {
    const inside = i > 0 && (letter(t[i - 1]) || (number && comma(t, i - 1)));
    if (inside && !anywhere) continue;
    const end = at(t, i, word);
    if (end < 0) continue;
    const more = end < t.length && letter(t[end]);
    if (digit(word[word.length - 1]) && ((more && digit(t[end])) || comma(t, end))) continue;
    out.push([i, end, !inside && !more]);
    i = end - 1;
  }
  return out;
}

/** Suchtext (schon vereinheitlicht) → einzelne Wörter. „19%“ zählt wie „19 %“, „US-Dollar“ wie zwei Wörter, „x“ allein als Malzeichen. */
function split(typed) {
  const all = typed
    .replace(/([0-9])([%€])/g, '$1 $2')
    .replace(/([a-z0-9])-(?=[a-z])/g, '$1 ')
    .split(' ')
    .map((w) => (w === 'x' ? '·' : w.replace(/^["'(]+|[.,;:!?"')]+$/g, '') || w))
    .filter(Boolean);
  const filler = (extra('filler') ?? FILLER).split(' ');
  const main = all.filter((w) => !filler.includes(w));
  return main.length ? main : all;
}

// ---------- Suchen ----------
/** Gewicht einer Fundstelle je nach Art des Textes */
const WEIGHT = { title: 10, word: 8, f: 6, desc: 6, ex: 3, table: 3, tip: 3, p: 3, step: 2, unit: 2 };
let topics = null;
let topicsLang = '';
const plain = (s) => s.replaceAll('**', '');
function index() {
  const words = extra('words') ?? WORDS;
  const text = (kind, s) => ({ kind, text: plain(s), t: fold(plain(s)) });
  const block = (b) => {
    if (b.ex) return [text('ex', tr(b.ex)), ...b.steps.map((s) => text('step', tr(s)))];
    if (b.table) return b.table.map((r) => text('table', r.map((c) => tr(c)).join(': ')));
    return Object.entries(b).map(([kind, s]) => text(kind, tr(s)));
  };
  return Object.values(SKILLS).map((s) => ({
    id: s.id,
    texts: [text('title', tr(s.title)), text('desc', tr(s.desc)), ...s.card.flatMap(block), ...(words[s.id] || []).map((w) => text('word', w)), text('unit', tr(`Einheit ${s.unit + 1} · %a`, tr(UNITS[s.unit].title)))],
  }));
}

/** Findet sich ein Wort nirgends, fallen hinten Buchstaben weg, bis es passt („Prozentsätze“ → „Prozentsatz“) – mindestens fünf und drei Fünftel bleiben. */
function known(word) {
  for (let n = word.length; n === word.length || (n >= 5 && n * 5 >= word.length * 3); n--) {
    const w = word.slice(0, n);
    if (topics.some((x) => x.texts.some((p) => places(p.t, w).length))) return w;
  }
  return null;
}

/**
 * Lernkarten zum Suchtext, die passendste zuerst: [{ id, kind, title, text }].
 * title und text sind in Stücke [Text, Fundstelle?] zerlegt; kind sagt, woher text stammt ('f' = Formel).
 * Gezeigt werden die Themen, in denen die meisten Wörter vorkommen.
 */
export function search(query) {
  if (topicsLang !== lang) {
    topics = index();
    topicsLang = lang;
  }
  const typed = fold(query).replace(/^ +/, '').slice(0, 60).replace(/ +$/, '');
  const words = split(typed).map(known).filter(Boolean);
  if (!words.length) return [];
  const hits = topics.map((x, order) => {
    const best = words.map(() => 0);
    let show = null;
    for (const p of x.texts) {
      const found = words.map((w) => places(p.t, w));
      const value = found.map((f) => (f.length ? WEIGHT[p.kind] * (f.some((r) => r[2]) ? 5 : 4) : 0));
      value.forEach((v, i) => (best[i] = Math.max(best[i], v)));
      const count = value.filter(Boolean).length;
      if (!count || p.kind === 'title') continue;
      // Am liebsten eine Formel zeigen; Stichwort und Einheit stehen nicht auf der Karte: nur, wenn sonst nichts passt
      const rank = count * 1000 + (p.kind === 'word' || p.kind === 'unit' ? 0 : value.reduce((a, b) => a + b, p.kind === 'f' ? 500 : 0));
      if (!show || rank > show.rank) show = { rank, p, found };
    }
    // „Fremdwährung in Euro“ ist nicht „Euro in Fremdwährung“: der Reihe nach getippter Titel zuerst
    const start = words.length > 1 && x.texts[0].t.startsWith(typed) ? 100 : 0;
    return { order, x, count: best.filter(Boolean).length, score: best.reduce((a, b) => a + b, start), show };
  });
  const most = Math.max(...hits.map((h) => h.count));
  return hits
    .filter((h) => h.count === most)
    .sort((a, b) => b.score - a.score || a.order - b.order)
    .map(({ x, show }) => {
      const [title, desc] = x.texts;
      const kind = show ? show.p.kind : 'desc';
      const cut = kind === 'f' ? repeated(title.text, show.p.text) : 0;
      const text = show ? pieces(show.p.text.slice(cut), marks(show.p.t, show.found).map(([a, b]) => [Math.max(0, a - cut), b - cut]).filter(([, b]) => b > 0)) : [[desc.text, false]];
      return { id: x.id, kind, title: pieces(title.text, marks(title.t, words.map((w) => places(title.t, w)))), text: kind === 'word' ? [[desc.text + ' · ', false], ...text] : text };
    });
}

/** Fundstellen aller Wörter der Reihe nach; benachbarte („19“ und „%“) werden eine */
function marks(t, found) {
  const out = [];
  for (const [a, b] of found.flat().sort((x, y) => x[0] - y[0] || x[1] - y[1])) {
    const last = out[out.length - 1];
    if (last && (a <= last[1] || (a === last[1] + 1 && t[last[1]] === ' '))) last[1] = Math.max(last[1], b);
    else out.push([a, b]);
  }
  return out;
}

const LONG = 90;
/** Text in Stücke teilen. Lange Texte werden auf die Umgebung der ersten Fundstelle gekürzt. */
function pieces(text, marks) {
  const first = marks[0]?.[0] ?? 0;
  let from = 0;
  let to = text.length;
  if (to > LONG && first > 40) {
    const gap = text.indexOf(' ', first - 30);
    from = gap < 0 || gap >= first ? first : gap + 1;
  }
  if (to - from > LONG) {
    to = text.lastIndexOf(' ', from + LONG);
    if (to <= first) to = from + LONG;
  }
  const out = [];
  const add = (a, b, hit) => a < b && out.push([text.slice(a, b), hit]);
  let k = from;
  for (const [a, b] of marks) {
    if (a >= to) break;
    add(k, a, false);
    add(a, Math.min(b, to), true);
    k = b;
  }
  add(k, to, false);
  if (from > 0) out.unshift(['… ', false]);
  if (to < text.length) out.push([' …', false]);
  return out;
}

// ---------- Formelsammlung ----------
/** Unter dem Titel „Grundwert“ genügt „= Prozentwert · 100 : Prozentsatz“: so viele Zeichen der Formel wiederholen den Titel */
const repeated = (title, f) => (f.startsWith(title + ' = ') ? title.length + 1 : 0);

/** Alle Formeln der Lernkarten nach Einheiten: [{ unit, topics: [{ id, formulas }] }]. Was keine Formel hat, fehlt. */
export const formulas = () =>
  UNITS.map((u, unit) => ({
    unit,
    topics: u.skills.map((s) => ({ id: s.id, formulas: s.card.filter((b) => b.f).map((b) => plain(tr(b.f))).map((f) => f.slice(repeated(tr(s.title), f))) })).filter((x) => x.formulas.length),
  })).filter((g) => g.topics.length);
