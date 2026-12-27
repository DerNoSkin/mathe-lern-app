// Sprachen. Gerechnet, gespeichert und abgeglichen wird immer auf Deutsch; übersetzt wird erst beim Anzeigen.
// Schlüssel im Wörterbuch (js/lang/…) ist der deutsche Text, in dem jede Zahl (samt €, % oder USD) durch # und jedes Datum
// durch @ ersetzt ist: „In # Monaten fließen #.“ So passt ein Eintrag auf jede Aufgabe dieser Art, auch auf gespeicherte Lektionen.
// In der Übersetzung stehen {1}, {2} … für die Zahlen der Reihe nach, {1:Tag|Tage} wählt die Form passend zur ersten Zahl.

import * as U from './util.js';

export const LANGS = [
  { id: 'de', name: 'Deutsch' },
  { id: 'en', name: 'English' },
  { id: 'pl', name: 'Polski' },
];

const NB = '\u00a0';
const NBSP = /[\u00a0\u202f]/g;
const NUMBER = '\\d+(?:\\.\\d{3}(?!\\d))*(?:,\\d+)?';
const CODES = '(?:USD|CHF|GBP|SEK|DKK|NOK|PLN|CZK|JPY)'; // Währungen der Aufgaben
const UNIT = `(?: (?:[€%]|${CODES}(?![A-Za-zÄÖÜäöüß])))?`;
const TOKEN = new RegExp(`\\d{2}\\.\\d{2}\\.(?!\\d)|${NUMBER}${UNIT}`, 'g');
const GAPS = new RegExp(`\\d{2}\\.\\d{2}\\.(?!\\d)|(?:${NUMBER}|…)${UNIT}`, 'g');
const isDate = (x) => /^\d{2}\.\d{2}\.$/.test(x);

/** „1 Monat“ und „3 Monate“ teilen sich einen Eintrag, in Tipps auch „… Monat“ */
const ONE = [['Monat', 'Monate'], ['Tag', 'Tage'], ['Jahr', 'Jahre'], ['Rate', 'Raten'], ['Teil', 'Teile'], ['Prozentpunkt', 'Prozentpunkte']].map(
  ([one, many]) => [new RegExp('(^|[^0-9.,])(1) ' + one + '(?![A-Za-zÄÖÜäöüß])', 'g'), new RegExp('()(…) ' + one + '(?![A-Za-zÄÖÜäöüß])', 'g'), `$1$2 ${many}`],
);
function many(s, gaps) {
  if (s.includes('1 ')) for (const [re, , to] of ONE) s = s.replace(re, to);
  if (gaps && s.includes('… ')) for (const [, re, to] of ONE) s = s.replace(re, to);
  return s;
}

/** Deutscher Text → { key, slots } */
export function split(s, gaps = false) {
  const slots = [];
  const key = many(s.replace(NBSP, ' '), gaps).replace(gaps ? GAPS : TOKEN, (x) => {
    slots.push(x);
    return isDate(x) ? '@' : '#';
  });
  return { key, slots };
}

/** Reine Rechnung: nichts zu übersetzen, nur Zahlen und Rechenzeichen anders zu schreiben */
const SAME = new RegExp(`(^|[^A-Za-zÄÖÜäöüß])(?:${CODES}|XP|ct)(?![A-Za-zÄÖÜäöüß])`, 'g');
export const isMath = (key) => !/[A-Za-zÄÖÜäöüß]/.test(key.replace(/%[a-d]/g, '').replace(SAME, '$1'));

// ---------- Eigenheiten der Sprachen ----------
const EN_MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const PL_MONTHS = ['styczeń', 'luty', 'marzec', 'kwiecień', 'maj', 'czerwiec', 'lipiec', 'sierpień', 'wrzesień', 'październik', 'listopad', 'grudzień'];
const PL_OF = ['stycznia', 'lutego', 'marca', 'kwietnia', 'maja', 'czerwca', 'lipca', 'sierpnia', 'września', 'października', 'listopada', 'grudnia'];
const short = (list) => list.map((m) => m.slice(0, 3));

const RULES = {
  de: {
    group: '.',
    comma: ',',
    weekdays: U.WEEKDAYS,
    months: U.MONTHS,
    monthsShort: U.MONTHS_SHORT,
    dayMonth: (d, m) => `${d}.${m}.`,
    dayYear: (d, m, y) => `${d}.${m}.${y}`,
    spoken: { ' · ': ' mal ', ' : ': ' geteilt durch ', ' − ': ' minus ', ' ≈ ': ' ungefähr ', ' → ': ', also ', ⁿ: ' hoch n', '₁': ' 1', '₂': ' 2' },
    long: (d, m, y) => `${d}. ${U.MONTHS[m - 1]} ${y}`,
  },
  en: {
    group: ',',
    comma: '.',
    weekdays: ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'],
    months: EN_MONTHS,
    monthsShort: short(EN_MONTHS),
    dayMonth: (d, m) => `${d}${NB}${EN_MONTHS[m - 1].slice(0, 3)}`,
    dayYear: (d, m, y) => `${d}${NB}${EN_MONTHS[m - 1].slice(0, 3)}${NB}${y}`,
    spoken: { ' × ': ' times ', ' ÷ ': ' divided by ', ' − ': ' minus ', ' ≈ ': ' approximately ', ' → ': ', so ', ⁿ: ' to the power of n', '₁': ' 1', '₂': ' 2' },
    long: (d, m, y) => `${d} ${EN_MONTHS[m - 1]} ${y}`,
    form: (n) => (n === 1 ? 0 : 1),
    math: (s) => s.replace(/ · /g, ' × ').replace(/ : /g, ' ÷ ').replace(/(^|\()· /g, '$1× ').replace(/(^|\(): /g, '$1÷ '),
    // 1.234,50 € → €1,234.50 und 12 % → 12%
    polish: (s) => s.replace(/(\d(?:[\d.,]*\d)?|…) ?€/g, '€$1').replace(/(\d|…) %/g, '$1%').replace(/(\d) ct(?![a-z])/g, '$1c'),
  },
  pl: {
    group: NB,
    comma: ',',
    weekdays: ['nd.', 'pon.', 'wt.', 'śr.', 'czw.', 'pt.', 'sob.'],
    days: ['nd', 'pn', 'wt', 'śr', 'cz', 'pt', 'so'],
    months: PL_MONTHS,
    monthsShort: ['sty', 'lut', 'mar', 'kwi', 'maj', 'cze', 'lip', 'sie', 'wrz', 'paź', 'lis', 'gru'],
    dayMonth: (d, m) => `${d}.${String(m).padStart(2, '0')}`,
    dayYear: (d, m, y) => `${d}.${String(m).padStart(2, '0')}.${y}`,
    spoken: { ' · ': ' razy ', ' : ': ' podzielić przez ', ' − ': ' minus ', ' ≈ ': ' około ', ' → ': ', więc ', ⁿ: ' do potęgi n', '₁': ' 1', '₂': ' 2' },
    long: (d, m, y) => `${d} ${PL_OF[m - 1]} ${y}`,
    // 1 dzień, 2 dni, 5 dni, 22 dni; 2,5 dnia (vierte Form, sonst wie die dritte)
    form: (n, count) => {
      if (!Number.isInteger(n)) return Number.isNaN(n) ? 2 : count > 3 ? 3 : 2;
      if (n === 1) return 0;
      return n % 10 >= 2 && n % 10 <= 4 && !(n % 100 >= 12 && n % 100 <= 14) ? 1 : 2;
    },
    math: (s) => s,
    // 12 % → 12%; „ze 120 €“, aber „z 20 €“; kurze Wörter („w“, „z“, „i“) bleiben nicht allein am Zeilenende stehen
    polish: (s) => s.replace(/(\d|…) %/g, '$1%').replace(/(^|[ \u00a0(„])([zZ])(?=[ \u00a0]1\d\d(?!\d))/g, '$1$2e').replace(/(^|[ („])([aiouwzAIOUWZ]) (?=\S)/g, `$1$2${NB}`),
  },
};

// ---------- Aktuelle Sprache ----------
export let lang = 'de';
export let rules = RULES.de;
let dict = { text: {} };
const cache = new Map();
/** Texte ohne Übersetzung (für die Tests); angezeigt wird dann der deutsche Text */
export const missing = new Set();

/** Wörterbuch einsetzen; d ist der Inhalt von js/lang/<id>.js */
export function useLang(id, d) {
  lang = id;
  rules = RULES[id];
  dict = d || { text: {} };
  cache.clear();
  missing.clear();
}

/** Zusätze eines Wörterbuchs, z. B. Suchwörter */
export const extra = (name) => (lang === 'de' ? undefined : dict[name]);

const value = (x) => Number(x.replace(/[^\d,]/g, '').replace(',', '.') || NaN);
const show = (x) => (isDate(x) ? rules.dayMonth(+x.slice(0, 2), +x.slice(3, 5)) : x.replace(/[.,]/g, (c) => (c === '.' ? rules.group : rules.comma)));
const tidy = (s) => rules.polish(s).replace(/(\d) (?=[\p{L}€])/gu, `$1${NB}`);

/** Übersetzung mit Platzhaltern + Zahlen → fertiger Text */
export function fill(pattern, slots) {
  return tidy(
    pattern.replace(/\{(\d+)(?::([^}]*))?\}/g, (all, k, forms) => {
      const x = slots[k - 1];
      if (x === undefined) return all;
      if (forms === undefined) return show(x);
      const list = forms.split('|');
      return list[Math.min(rules.form(value(x), list.length), list.length - 1)];
    }),
  );
}

/** Anfänge, hinter denen ein eigener Text folgt */
const LEAD = ['Antwort: ', 'Stimmt nicht – richtig ist '];

function find(s) {
  for (const gaps of s.includes('…') ? [false, true] : [false]) {
    const { key, slots } = split(s, gaps);
    if (dict.text[key] !== undefined) return fill(dict.text[key], slots);
  }
  const plain = s.replace(NBSP, ' ');
  if (isMath(split(s, true).key)) return tidy(rules.math(plain).replace(GAPS, show));
  for (const a of LEAD) if (s.startsWith(a) && dict.text[a + '%a']) return dict.text[a + '%a'].replace('%a', () => tr(s.slice(a.length)));
  return null;
}

/** Deutschen Text in die gewählte Sprache übersetzen. %a, %b … in s stehen für words: schon übersetzte Namen und Ähnliches. */
export function tr(s, ...words) {
  let out = s;
  if (lang !== 'de' && s) {
    out = cache.get(s);
    if (out === undefined) {
      out = find(s);
      if (out === null) {
        missing.add(split(s).key);
        out = s;
      }
      if (cache.size > 3000) cache.clear();
      cache.set(s, out);
    }
  }
  return words.length ? out.replace(/%([a-d])/g, (_, c) => words['abcd'.indexOf(c)]) : out;
}

/** Markiert einen deutschen Text, der erst beim Anzeigen mit tr() übersetzt wird (für tools/lang.mjs) */
export const T = (s) => s;

/** Wörterbuch laden und einsetzen. Es wird nur geholt, wenn man es braucht. */
export async function loadLang(id) {
  useLang(id, id === 'de' ? null : (await import(`./lang/${id}.js`)).default);
}

const LANG_KEY = 'kopfkapital.sprache'; // je Gerät, nicht im Lernstand
export function saveLang(id) {
  try {
    localStorage.setItem(LANG_KEY, id);
  } catch {
    /* gilt dann bis zum Neuladen */
  }
}
/** Sprache beim Start: die gewählte, sonst die des Geräts. Wer schon auf Deutsch lernt (german), behält Deutsch. */
export function firstLang(german) {
  try {
    const id = localStorage.getItem(LANG_KEY);
    if (RULES[id]) return id;
  } catch {
    /* kein Speicher */
  }
  const own = (navigator.languages ?? [navigator.language]).map((x) => String(x).slice(0, 2).toLowerCase()).find((x) => RULES[x]);
  const id = german ? 'de' : own ?? 'en';
  saveLang(id);
  return id;
}

// ---------- Zahlen, Zeiten und Datum für die Oberfläche ----------
// Innerhalb von tr(`…`) stehen Zahlen immer deutsch (fmt aus util.js), außerhalb nimmt man diese hier.
export const num = (v) => tr(U.fmt(v));
export const count = (n, one, many) => tr(U.plural(n, one, many));
export const duration = (ms) => tr(U.duration(ms));
export const seconds = (ms) => tr(U.seconds(ms));
/** Getippte Ziffern („1250,5“) mit Trennzeichen der Sprache */
export const typing = (s) => (lang === 'de' ? U.fmtTyping(s) : show(U.fmtTyping(s)));
const ymd = (s) => s.split('-').map(Number);
const dated = (name) => (s) => {
  const [y, m, d] = ymd(s);
  return rules[name](d, m, y);
};
/** "2026-12-21" → „21.12.“, „21.12.2026“, „21. Dezember 2026“, „Dezember 2026“ */
export const shortDate = dated('dayMonth');
export const shortDateYear = dated('dayYear');
export const longDate = dated('long');
export const monthDate = (s) => `${rules.months[ymd(s)[1] - 1]} ${ymd(s)[0]}`;
export const monthName = (m) => rules.monthsShort[m - 1];
/** Kurzer Name des Wochentags, an dem s liegt */
export const dayName = (s) => rules.weekdays[U.weekday(s)];
/** Zwei Buchstaben, für den engen Lernkalender */
export const dayShort = (s) => (rules.days || rules.weekdays)[U.weekday(s)].slice(0, 2);
/** Formeln so vorlesen, wie man sie spricht (VoiceOver) */
export const spoken = (s) => Object.entries(rules.spoken).reduce((x, [a, b]) => x.replaceAll(a, b), ` ${s.replaceAll('**', '')} `).trim();
