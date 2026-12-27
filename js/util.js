// Kleine Helfer: Zufall, deutsche Zahlenformate, Eingabe, Datum.

// ---------- Zufall (optional mit Seed für Tests) ----------
let seeded = false;
let s0 = 0;

export function setSeed(n) {
  seeded = n !== null && n !== undefined;
  s0 = (n >>> 0) || 1;
}

export function rand() {
  if (!seeded) return Math.random();
  // mulberry32
  s0 = (s0 + 0x6d2b79f5) >>> 0;
  let t = s0;
  t = Math.imul(t ^ (t >>> 15), t | 1);
  t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
}

/** Ganzzahl zwischen a und b (inklusive). */
export const ri = (a, b) => a + Math.floor(rand() * (b - a + 1));
export const pick = (arr) => arr[Math.floor(rand() * arr.length)];
export const chance = (p) => rand() < p;

export function shuffle(arr) {
  const a = arr.slice();
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(rand() * (i + 1));
    [a[i], a[j]] = [a[j], a[i]];
  }
  return a;
}

/** Gewichtete Auswahl: items = [[wert, gewicht], ...] */
export function weighted(items) {
  const total = items.reduce((s, [, w]) => s + w, 0);
  let r = rand() * total;
  for (const [v, w] of items) {
    if ((r -= w) <= 0) return v;
  }
  return items[items.length - 1][0];
}

// ---------- Mathe ----------
/** Entfernt Gleitkomma-Rauschen (0,1 + 0,2 → 0,3). */
export const clean = (x) => Math.round(x * 1e6) / 1e6;

export function gcd(a, b) {
  a = Math.abs(a);
  b = Math.abs(b);
  while (b) [a, b] = [b, a % b];
  return a || 1;
}

/** Kürzt a/b; funktioniert auch für Dezimalzahlen mit bis zu 4 Stellen. */
export function reduce(a, b) {
  const k = 10000;
  let x = Math.round(a * k);
  let y = Math.round(b * k);
  const g = gcd(x, y);
  return [x / g, y / g];
}

/** Anzahl der Nachkommastellen (max. 6). */
export function decimals(x) {
  const s = String(clean(x));
  const i = s.indexOf('.');
  return i < 0 ? 0 : s.length - i - 1;
}

/** true, wenn x höchstens d Nachkommastellen hat. */
export const hasMaxDec = (x, d = 2) => Math.abs(x * 10 ** d - Math.round(x * 10 ** d)) < 1e-6;

// ---------- Formatierung (deutsch) ----------
const NB = '\u00a0'; // geschütztes Leerzeichen

/** Zahl im deutschen Format: 1234.5 → "1.234,5". dec = feste Nachkommastellen. */
export function fmt(x, dec) {
  x = clean(x);
  let s = dec === undefined ? x.toFixed(4).replace(/\.?0+$/, '') : x.toFixed(dec);
  let neg = false;
  if (s.startsWith('-')) {
    neg = true;
    s = s.slice(1);
  }
  let [i, f] = s.split('.');
  i = i.replace(/\B(?=(\d{3})+(?!\d))/g, '.');
  return (neg ? '−' : '') + i + (f ? ',' + f : '');
}

/** Eurobetrag: ganze Beträge ohne Cent, sonst immer zwei Nachkommastellen. */
export function eur(x) {
  x = clean(x);
  return (Number.isInteger(x) ? fmt(x) : fmt(x, 2)) + NB + '€';
}

export const pc = (x) => fmt(x) + NB + '%';

/** Zahl mit Einheit formatieren. */
export function withUnit(x, u = '') {
  if (u === '€') return eur(x);
  if (u === '%') return pc(x);
  return fmt(x) + (u ? NB + u : '');
}

/** Formatiert die Tastatureingabe (Ziffern + Komma) mit Tausenderpunkten. */
export function fmtTyping(s) {
  if (!s) return '';
  const [i, f] = s.split(',');
  const ii = i.replace(/\B(?=(\d{3})+(?!\d))/g, '.');
  return f !== undefined ? ii + ',' + f : ii;
}

/** "1250,5" → 1250.5 ; leere Eingabe → NaN */
export function parseInput(s) {
  if (s === null || s === undefined) return NaN;
  const t = String(s).trim().replace(/\./g, '').replace(',', '.');
  if (t === '' || t === '.') return NaN;
  if (!/^-?\d*\.?\d*$/.test(t)) return NaN;
  return Number(t);
}

/** HTML-Escape für Text aus Daten. */
export function esc(s) {
  return String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
}

/** Escape + **fett** für eigene Lerntexte. */
export function rich(s) {
  return esc(s).replace(/\*\*(.+?)\*\*/g, '<b>$1</b>');
}

// ---------- Einzahl ----------
const SINGULAR = [['Monate', 'Monat'], ['Tage', 'Tag'], ['Jahre', 'Jahr'], ['Raten', 'Rate'], ['Teile', 'Teil'], ['Prozentpunkte', 'Prozentpunkt']].map(
  ([pl, sg]) => [new RegExp('(^|[^0-9.,])1([ \u00a0])' + pl + '(?![A-Za-zÄÖÜäöüß])', 'g'), sg],
);

/** Einzahl nach einer alleinstehenden 1: „1 Monat“ statt „1 Monate“. „21 Tage“ und „1 Tagen“ bleiben. */
export function singular(s) {
  if (!s || !s.includes('1')) return s;
  for (const [re, sg] of SINGULAR) s = s.replace(re, (_, before, gap) => `${before}1${gap}${sg}`);
  return s;
}

export const plural = (n, one, many) => `${fmt(n)}${NB}${n === 1 ? one : many}`;

/** Ganze Prozent. 100 nur, wenn wirklich alles stimmt, und 0 nur, wenn nichts stimmt (249 von 250 sind 99 %). */
export function wholePercent(v) {
  const n = Math.round(v * 100);
  if (n >= 100 && v < 1) return 99;
  if (n <= 0 && v > 0) return 1;
  return n;
}

// ---------- Zeiten ----------
/** Dauer: "45 Sek.", "24 Min.", "1 Std. 5 Min." */
export function duration(ms) {
  const s = Math.round(Math.max(0, ms) / 1000);
  if (s < 60) return `${s}${NB}Sek.`;
  const m = Math.round(s / 60);
  if (m < 60) return `${m}${NB}Min.`;
  const h = Math.floor(m / 60);
  const r = m % 60;
  return r === 0 ? `${fmt(h)}${NB}Std.` : `${fmt(h)}${NB}Std. ${r}${NB}Min.`;
}

/** Sekunden mit einer Nachkommastelle: 6400 → "6,4 s" */
export const seconds = (ms) => fmt(Math.round(Math.max(0, ms) / 100) / 10, 1) + NB + 's';

export function mmss(ms) {
  const s = Math.max(0, Math.round(ms / 1000));
  return `${Math.floor(s / 60)}:${pad(s % 60)}`;
}

// ---------- Datum: lokaler Kalendertag "JJJJ-MM-TT" (nie UTC) ----------
const pad = (n) => String(n).padStart(2, '0');

export function dayStr(d = new Date()) {
  return `${String(d.getFullYear()).padStart(4, '0')}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
}

const monthLength = (m, y) => (m === 2 ? ((y % 4 === 0 && y % 100 !== 0) || y % 400 === 0 ? 29 : 28) : [4, 6, 9, 11].includes(m) ? 30 : 31);

/** Fortlaufende Nummer eines Kalendertags (0 = 1. Januar 1970); null, wenn s kein gültiges Datum ist. */
export function dayNumber(s) {
  const p = /^(\d{4})-(\d{2})-(\d{2})$/.exec(s);
  if (!p) return null;
  const y = +p[1];
  const m = +p[2];
  const d = +p[3];
  if (y < 1 || m < 1 || m > 12 || d < 1 || d > monthLength(m, y)) return null;
  const a = m <= 2 ? y - 1 : y; // Rechenjahr beginnt im März, dann liegt der Schalttag am Ende
  const era = Math.floor(a / 400);
  const yoe = a - era * 400;
  const doy = Math.floor((153 * (m > 2 ? m - 3 : m + 9) + 2) / 5) + d - 1;
  const doe = yoe * 365 + Math.floor(yoe / 4) - Math.floor(yoe / 100) + doy;
  return era * 146097 + doe - 719468;
}

/** Umkehrung von dayNumber: 0 → "1970-01-01" */
export function dayFrom(number) {
  const z = number + 719468;
  const era = Math.floor(z / 146097);
  const doe = z - era * 146097;
  const yoe = Math.floor((doe - Math.floor(doe / 1460) + Math.floor(doe / 36524) - Math.floor(doe / 146096)) / 365);
  const doy = doe - (365 * yoe + Math.floor(yoe / 4) - Math.floor(yoe / 100));
  const mp = Math.floor((5 * doy + 2) / 153);
  const d = doy - Math.floor((153 * mp + 2) / 5) + 1;
  const m = mp < 10 ? mp + 3 : mp - 9;
  const y = Math.max(0, yoe + era * 400 + (m <= 2 ? 1 : 0));
  return `${String(y).padStart(4, '0')}-${pad(m)}-${pad(d)}`;
}

export const validDay = (s) => typeof s === 'string' && dayNumber(s) !== null;
export const addDays = (s, n) => dayFrom((dayNumber(s) ?? 0) + n);
/** Wochentag 0 = Sonntag … 6 = Samstag */
export const weekday = (s) => (((dayNumber(s) + 4) % 7) + 7) % 7;
/** Anzahl Kalendertage von a bis b (beide mitgezählt); 0, wenn b vor a liegt */
export const dayCount = (a, b) => Math.max(0, dayNumber(b) - dayNumber(a) + 1);
/** Montag der Woche, in der s liegt */
export const monday = (s) => addDays(s, -((weekday(s) + 6) % 7));

export const WEEKDAYS = ['So', 'Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa'];
export const MONTHS = ['Januar', 'Februar', 'März', 'April', 'Mai', 'Juni', 'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember'];
export const MONTHS_SHORT = ['Jan', 'Feb', 'Mär', 'Apr', 'Mai', 'Jun', 'Jul', 'Aug', 'Sep', 'Okt', 'Nov', 'Dez'];

const parts = (s) => s.split('-').map(Number);
/** "2026-12-21" → "21.12." */
export const shortDate = (s) => `${parts(s)[2]}.${parts(s)[1]}.`;
/** "2026-12-21" → "Dezember 2026" */
export const monthDate = (s) => `${MONTHS[parts(s)[1] - 1]} ${parts(s)[0]}`;
/** "2026-12-21" → "21. Dezember 2026" */
export const longDate = (s) => `${parts(s)[2]}. ${MONTHS[parts(s)[1] - 1]} ${parts(s)[0]}`;
