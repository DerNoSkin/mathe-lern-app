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

// ---------- Datum (lokal, nie UTC) ----------
const pad = (n) => String(n).padStart(2, '0');

export function dayStr(d = new Date()) {
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
}

export function parseDay(s) {
  const [y, m, d] = s.split('-').map(Number);
  return new Date(y, m - 1, d, 12);
}

export function addDays(s, n) {
  const d = parseDay(s);
  d.setDate(d.getDate() + n);
  return dayStr(d);
}

export const WEEKDAYS = ['So', 'Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa'];
const MONTHS = ['Januar', 'Februar', 'März', 'April', 'Mai', 'Juni', 'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember'];

export function longDate(s) {
  const d = parseDay(s);
  return `${d.getDate()}. ${MONTHS[d.getMonth()]} ${d.getFullYear()}`;
}

export function mmss(ms) {
  const s = Math.max(0, Math.round(ms / 1000));
  return `${Math.floor(s / 60)}:${pad(s % 60)}`;
}
