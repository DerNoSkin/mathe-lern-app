// Lösungswege, die mehrere Einheiten gemeinsam nutzen.
import { clean, fmt, withUnit, reduce, hasMaxDec } from '../util.js';

/** Zahl mit Einheit; Fremdwährungen wie Euro: ganze Beträge ohne, sonst mit zwei Nachkommastellen. */
export const F = (x, u = '') => (/^[A-Z]{3}$/.test(u) && !Number.isInteger(clean(x)) ? `${fmt(x, 2)} ${u}` : withUnit(x, u));

/** Zahl und Einheit bleiben in einer Zeile: „3 Jahre“, „12 %“, „50 ct“, „p. a.“ mit geschütztem Leerzeichen. */
export const nb = (s) => s.replace(/ (?=[%€])/g, '\u00a0').replace(/(\d) (?=[A-ZÄÖÜ]|ct(?![a-zäöüß]))/g, '$1\u00a0').replace(/p\. a\./g, 'p.\u00a0a.');

/** Zerlegt eine ganze Zahl in Stellenwerte: 345 → [300, 40, 5] */
export function places(n) {
  const out = [];
  let m = 1;
  while (m * 10 <= n) m *= 10;
  for (; m >= 1; m /= 10) {
    const d = Math.floor(n / m) % 10;
    if (d) out.push(d * m);
  }
  return out;
}

/** Runde Zahl knapp darüber: 38 → 40, 198 → 200; sonst 0. */
function roundUp(b) {
  if (b % 100 >= 95) return b + 100 - (b % 100);
  return b < 100 && b % 10 >= 7 ? b + 10 - (b % 10) : 0;
}

/** Zerlegen – oder mit der runden Zahl rechnen, wenn das den Übergang erspart. */
export function addSteps(a, b) {
  const up = roundUp(b);
  const m = up % 100 ? 10 : 100;
  if (up && (a % m) + (b % m) >= m) {
    const k = up - b;
    return [`${fmt(b)} = ${fmt(up)} − ${k}`, `${fmt(a)} + ${fmt(up)} = ${fmt(a + up)}`, `${fmt(a + up)} − ${k} = ${fmt(a + b)}`];
  }
  const S = [];
  let acc = a;
  for (const p of places(b)) {
    S.push(`${fmt(acc)} + ${fmt(p)} = ${fmt(acc + p)}`);
    acc += p;
  }
  return S;
}

export function subSteps(a, b) {
  const up = roundUp(b);
  const m = up % 100 ? 10 : 100;
  if (up && a % m < b % m) {
    const k = up - b;
    return [`${fmt(b)} = ${fmt(up)} − ${k}`, `${fmt(a)} − ${fmt(up)} = ${fmt(a - up)}`, `${fmt(a - up)} + ${k} = ${fmt(a - b)}`];
  }
  const S = [];
  let acc = a;
  for (const p of places(b)) {
    S.push(`${fmt(acc)} − ${fmt(p)} = ${fmt(acc - p)}`);
    acc -= p;
  }
  return S;
}

/** Ergänzen von x bis target (ganze Zahlen). */
export function ergSteps(x, target) {
  const S = [];
  const adds = [];
  let cur = x;
  if (cur % 10) {
    const k = 10 - (cur % 10);
    S.push(`${fmt(cur)} + ${k} = ${fmt(cur + k)}`);
    adds.push(k);
    cur += k;
  }
  if (cur % 100 && cur < target) {
    const k = Math.min(100 - (cur % 100), target - cur);
    S.push(`${fmt(cur)} + ${fmt(k)} = ${fmt(cur + k)}`);
    adds.push(k);
    cur += k;
  }
  if (cur < target) {
    const k = target - cur;
    S.push(`${fmt(cur)} + ${fmt(k)} = ${fmt(target)}`);
    adds.push(k);
  }
  if (adds.length > 1) S.push(`Ergänzt: ${adds.map((v) => fmt(v)).join(' + ')} = ${fmt(target - x)}`);
  return S;
}

/** Wechselgeld durch Ergänzen (Beträge in Euro). */
export function changeSteps(price, paid) {
  const S = [];
  const adds = [];
  let cur = Math.round(price * 100);
  const target = Math.round(paid * 100);
  const step = (to) => {
    const k = to - cur;
    if (k <= 0) return;
    S.push(`${F(cur / 100, '€')} + ${F(k / 100, '€')} = ${F(to / 100, '€')}`);
    adds.push(k);
    cur = to;
  };
  if (cur % 100) step(Math.min(Math.ceil(cur / 100) * 100, target));
  if (cur % 1000 && cur < target) step(Math.min(Math.ceil(cur / 1000) * 1000, target));
  if (cur % 10000 && cur < target) step(Math.min(Math.ceil(cur / 10000) * 10000, target));
  if (cur < target) step(target);
  if (adds.length > 1) S.push(`Rückgeld: ${adds.map((k) => F(k / 100, '€')).join(' + ')} = ${F((target - Math.round(price * 100)) / 100, '€')}`);
  else if (adds.length === 1) S.push(`Rückgeld: ${F((target - Math.round(price * 100)) / 100, '€')}`);
  return S;
}

export function halfSteps(x, u = '') {
  const r = clean(x / 2);
  if (Number.isInteger(x) && x % 2 === 0 && x <= 100) return [`Hälfte von ${F(x, u)} = ${F(r, u)}`];
  let a;
  if (!Number.isInteger(x)) a = Math.floor(x);
  else if (x < 100) a = x - (x % 10);
  else if (x < 1000) a = x - (x % 100);
  else a = x - (x % 1000);
  const b = clean(x - a);
  if (b === 0 || a === 0) return [`Hälfte von ${F(x, u)} = ${F(r, u)}`];
  return [`Hälfte von ${F(a, u)} = ${F(a / 2, u)}`, `Hälfte von ${F(b, u)} = ${F(b / 2, u)}`, `${F(a / 2, u)} + ${F(b / 2, u)} = ${F(r, u)}`];
}

export function dblSteps(x, u = '') {
  const r = clean(x * 2);
  let a;
  if (!Number.isInteger(x)) a = Math.floor(x);
  else if (x < 100) a = x - (x % 10);
  else a = x - (x % 100);
  const b = clean(x - a);
  if (b === 0 || a === 0) return [`${F(x, u)} · 2 = ${F(r, u)}`];
  return [`${F(a, u)} · 2 = ${F(a * 2, u)}`, `${F(b, u)} · 2 = ${F(b * 2, u)}`, `${F(a * 2, u)} + ${F(b * 2, u)} = ${F(r, u)}`];
}

/** Lösungsweg für x : d. */
export function divSteps(x, d, u = '') {
  const r = clean(x / d);
  if (d > 10 && d % 10 === 0 && Number.isInteger(x) && x % 10 === 0 && d !== 100 && d !== 1000) {
    let xx = x;
    let dd = d;
    while (dd % 10 === 0 && xx % 10 === 0) {
      dd /= 10;
      xx /= 10;
    }
    const rest = dd === 1 ? [] : divSteps(xx, dd, u);
    return [`Nullen kürzen: ${F(x, u)} : ${fmt(d)} = ${F(xx, u)} : ${fmt(dd)}`, ...(rest.length ? rest : [`= ${F(r, u)}`])];
  }
  if (d === 10 || d === 100 || d === 1000) {
    const n = Math.round(Math.log10(d));
    if (Number.isInteger(x) && Number.isInteger(r)) return [`: ${fmt(d)} → ${['eine Null', 'zwei Nullen', 'drei Nullen'][n - 1]} streichen`, `${F(x, u)} : ${fmt(d)} = ${F(r, u)}`];
    return [`: ${fmt(d)} → Komma ${n} Stelle${n > 1 ? 'n' : ''} nach links`, `${F(x, u)} : ${fmt(d)} = ${F(r, u)}`];
  }
  if (d === 2) return halfSteps(x, u);
  if (d < 10 && x && Number.isInteger(x)) {
    // Kleines Einmaleins mit Nullen: 2.400 : 8 über 24 : 8
    let y = x;
    let z = 1;
    while (y % 10 === 0) {
      y /= 10;
      z *= 10;
    }
    if (y % d && z > 1) {
      y *= 10;
      z /= 10;
    }
    if (y % d === 0 && y / d <= 10) {
      if (z === 1) return [`${F(x, u)} : ${fmt(d)} = ${F(r, u)}`, `Probe: ${fmt(d)} · ${F(r, u)} = ${F(x, u)}`];
      return [`${fmt(y)} : ${fmt(d)} = ${fmt(y / d)}`, `also ${F(x, u)} : ${fmt(d)} = ${F(r, u)}`];
    }
  }
  if (d === 4) return [`Durch 4 = zweimal halbieren`, `${F(x, u)} : 2 = ${F(x / 2, u)}`, `${F(x / 2, u)} : 2 = ${F(r, u)}`];
  if (d === 8)
    return [`Durch 8 = dreimal halbieren`, `${F(x, u)} : 2 = ${F(x / 2, u)}`, `${F(x / 2, u)} : 2 = ${F(x / 4, u)}`, `${F(x / 4, u)} : 2 = ${F(r, u)}`];
  if (d === 5) return [`Durch 5 = verdoppeln und durch 10`, `${F(x, u)} · 2 = ${F(2 * x, u)}`, `${F(2 * x, u)} : 10 = ${F(r, u)}`];
  if (d === 25) return [`Durch 25 = mal 4 und durch 100`, `${F(x, u)} · 4 = ${F(4 * x, u)}`, `${F(4 * x, u)} : 100 = ${F(r, u)}`];
  for (const m of [1000, 100, 10, 1, 0.1, 0.01]) {
    const k = Math.floor(clean(x / (d * m)));
    if (k >= 1) {
      const a = clean(k * d * m);
      const b = clean(x - a);
      if (b === 0) {
        if (m >= 10 && Number.isInteger(x)) return [`${fmt(x / m)} : ${fmt(d)} = ${fmt(k)}`, `also ${F(x, u)} : ${fmt(d)} = ${F(r, u)}`];
        return [`${F(x, u)} : ${fmt(d)} = ${F(r, u)}`, `Probe: ${fmt(d)} · ${F(r, u)} = ${F(x, u)}`];
      }
      return [
        `${F(x, u)} = ${F(a, u)} + ${F(b, u)}`,
        `${F(a, u)} : ${fmt(d)} = ${F(a / d, u)}`,
        `${F(b, u)} : ${fmt(d)} = ${F(b / d, u)}`,
        `${F(a / d, u)} + ${F(b / d, u)} = ${F(r, u)}`,
      ];
    }
  }
  return [`${F(x, u)} : ${fmt(d)} = ${F(r, u)}`];
}

/** Teilen durch einen Kurs mit Nachkommastellen: Komma verschieben, Probe. */
export function divRateSteps(amount, rate, uIn, uOut) {
  const r = clean(amount / rate);
  const probe = `Probe: ${F(r, uOut)} · ${fmt(rate)} = ${F(amount, uIn)} ✓`;
  // 250 und 750 über den Tausender: 270 USD sind ein Viertel von 1.080 USD
  if (r === 250 || r === 750) {
    const h = clean(rate * 1000);
    const S = [`Vergleichen: ${F(1000, uOut)} = ${F(h, uIn)}`];
    if (r === 250) S.push(`${F(h, uIn)} : 4 = ${F(amount, uIn)}, also ein Viertel: ${F(1000, uOut)} : 4 = ${F(250, uOut)}`);
    else S.push(`3/4 von ${F(h, uIn)} = ${F(amount, uIn)}, also auch 3/4 von ${F(1000, uOut)} = ${F(750, uOut)}`);
    return [...S, probe];
  }
  if (rate === 1.25) return [`Beides mal 4: ${fmt(amount)} : 1,25 = ${fmt(amount * 4)} : 5`, `${fmt(amount * 4)} : 5 = ${fmt(r)}`, probe];
  const S = [];
  let A = amount;
  let B = rate;
  while (!Number.isInteger(B)) {
    A = clean(A * 10);
    B = clean(B * 10);
  }
  if (B !== rate) S.push(`Komma verschieben: ${fmt(amount)} : ${fmt(rate)} = ${fmt(A)} : ${fmt(B)}`);
  if (B % 10 === 0 && A % 10 === 0) {
    S.push(`Null kürzen: ${fmt(A)} : ${fmt(B)} = ${fmt(A / 10)} : ${fmt(B / 10)}`);
    A /= 10;
    B /= 10;
  }
  // Nullen weglassen: 432 : 108 = 4, also 43.200 : 108 = 400
  let m = r;
  while (m % 10 === 0 && m > 0) m /= 10;
  if (m > 1) S.push(`${fmt(m * B)} : ${fmt(B)} = ${fmt(m)}, also ${fmt(A)} : ${fmt(B)} = ${fmt(r)}`);
  else S.push(`${fmt(A)} : ${fmt(B)} = ${fmt(r)}`);
  return [...S, probe];
}

const NAMED = { 0.5: 'die Hälfte', 0.25: 'ein Viertel', 0.75: 'drei Viertel', 0.2: 'ein Fünftel', 0.1: 'ein Zehntel' };

/** Lösungsweg für f · n (f Dezimalfaktor). */
export function mulSteps(f, n, u = '') {
  const R = clean(f * n);
  const ip = Math.floor(f);
  const fp = clean(f - ip);
  if (fp === 0) {
    if (ip >= 10 && ip % 10 === 0) return [`${F(n, u)} · ${fmt(ip / 10)} = ${F(n * ip / 10, u)}`, `· 10 = ${F(R, u)}`];
    return [`${fmt(f)} · ${F(n, u)} = ${F(R, u)}`];
  }
  if (ip === 0) {
    if (fp === 0.75) return [`${fmt(f)} · ${F(n, u)} = drei Viertel von ${F(n, u)}`, `${F(n, u)} : 4 = ${F(n / 4, u)}`, `3 · ${F(n / 4, u)} = ${F(R, u)}`];
    if (NAMED[fp]) return [`${fmt(f)} · ${F(n, u)} = ${NAMED[fp]} von ${F(n, u)}`, `= ${F(R, u)}`];
    return [`${fmt(f)} = ${fmt(fp * 100)} %`, ...pctSteps(clean(fp * 100), n, u)];
  }
  const a = clean(ip * n);
  const b = clean(fp * n);
  const second = NAMED[fp] ? `${fmt(fp)} · ${F(n, u)} = ${NAMED[fp]} = ${F(b, u)}` : `${fmt(fp)} · ${F(n, u)} = ${F(b, u)}`;
  return [`${fmt(ip)} · ${F(n, u)} = ${F(a, u)}`, second, `${F(a, u)} + ${F(b, u)} = ${F(R, u)}`];
}

/** Baukasten-Methode: p % von G. */
export function pctSteps(p, G, u = '') {
  const W = clean((G * p) / 100);
  const t10 = clean(G / 10);
  const t1 = clean(G / 100);
  const f = (x) => F(x, u);
  const S = [];
  const intP = Number.isInteger(p);
  if (p === 100) S.push(`100 % = das Ganze = ${f(G)}`);
  else if (p === 50) S.push(`50 % = die Hälfte: ${f(G)} : 2 = ${f(W)}`);
  else if (p === 25) S.push(`25 % = ein Viertel: ${f(G)} : 4 = ${f(W)}`);
  else if (p === 75) S.push(`25 % = ${f(G)} : 4 = ${f(G / 4)}`, `75 % = 3 · ${f(G / 4)} = ${f(W)}`);
  else if (p === 20) S.push(`10 % = ${f(t10)}`, `20 % = 2 · ${f(t10)} = ${f(W)}`);
  else if (p === 12.5) S.push(`12,5 % = ein Achtel: ${f(G)} : 8 = ${f(W)}`);
  else if (p === 10) S.push(`10 % → Komma eine Stelle nach links: ${f(W)}`);
  else if (p === 1) S.push(`1 % → Komma zwei Stellen nach links: ${f(W)}`);
  else if (p === 90) S.push(`10 % = ${f(t10)}`, `90 % = ${f(G)} − ${f(t10)} = ${f(W)}`);
  else if (intP && p % 10 === 0) S.push(`10 % = ${f(t10)}`, `${p} % = ${p / 10} · ${f(t10)} = ${f(W)}`);
  else if (p === 5) S.push(`10 % = ${f(t10)}`, `5 % = die Hälfte davon = ${f(W)}`);
  else if (p === 15) S.push(`10 % = ${f(t10)}`, `5 % = ${f(t10 / 2)}`, `15 % = ${f(t10)} + ${f(t10 / 2)} = ${f(W)}`);
  else if (intP && p % 10 === 5 && p < 100) {
    const a = p - 5;
    const wa = clean(t10 * (a / 10));
    S.push(`10 % = ${f(t10)}`, `${a} % = ${f(wa)}`, `5 % = ${f(t10 / 2)}`, `${p} % = ${f(wa)} + ${f(t10 / 2)} = ${f(W)}`);
  } else if (p === 2.5) S.push(`10 % = ${f(t10)}`, `2,5 % = ein Viertel davon: ${f(t10)} : 4 = ${f(W)}`);
  else if (p === 0.5) S.push(`1 % = ${f(t1)}`, `0,5 % = die Hälfte davon = ${f(W)}`);
  else if (p === 0.25) S.push(`1 % = ${f(t1)}`, `0,25 % = ein Viertel davon: ${f(t1)} : 4 = ${f(W)}`);
  else if (p === 0.75) S.push(`1 % = ${f(t1)}`, `0,25 % = ${f(t1)} : 4 = ${f(t1 / 4)}`, `0,75 % = 3 · ${f(t1 / 4)} = ${f(W)}`);
  else if (p === 19) S.push(`20 % = ${f(t10 * 2)}`, `1 % = ${f(t1)}`, `19 % = ${f(t10 * 2)} − ${f(t1)} = ${f(W)}`);
  else if (p === 9) S.push(`10 % = ${f(t10)}`, `1 % = ${f(t1)}`, `9 % = ${f(t10)} − ${f(t1)} = ${f(W)}`);
  else if (p === 18) S.push(`20 % = ${f(t10 * 2)}`, `2 % = ${f(t1 * 2)}`, `18 % = ${f(t10 * 2)} − ${f(t1 * 2)} = ${f(W)}`);
  else if (p === 8) S.push(`10 % = ${f(t10)}`, `2 % = ${f(t1 * 2)}`, `8 % = ${f(t10)} − ${f(t1 * 2)} = ${f(W)}`);
  else if (intP && p > 10 && p < 15) {
    const k = p - 10;
    S.push(`10 % = ${f(t10)}`, `${k} % = ${f(t1 * k)}`, `${p} % = ${f(t10)} + ${f(t1 * k)} = ${f(W)}`);
  } else if (intP && p > 15 && p < 18) {
    const k = p - 15;
    const w15 = clean(t10 * 1.5);
    S.push(`15 % = ${f(w15)}`, `${k} % = ${f(t1 * k)}`, `${p} % = ${f(w15)} + ${f(t1 * k)} = ${f(W)}`);
  } else if (p === 7) S.push(`5 % = ${f(t10 / 2)}`, `2 % = ${f(t1 * 2)}`, `7 % = ${f(t10 / 2)} + ${f(t1 * 2)} = ${f(W)}`);
  else if (intP && p < 10) S.push(`1 % = ${f(t1)}`, `${p} % = ${p} · ${f(t1)} = ${f(W)}`);
  else if (intP && p > 90 && p < 100) {
    const k = 100 - p;
    S.push(`${k} % = ${f(t1 * k)}`, `${p} % = ${f(G)} − ${f(t1 * k)} = ${f(W)}`);
  } else if (intP && p > 20 && p < 100) {
    const tens = p - (p % 10);
    const units = p % 10;
    const wt = clean(t10 * (tens / 10));
    const wu = clean(t1 * units);
    S.push(`10 % = ${f(t10)}`, `${tens} % = ${f(wt)}`, `${units} % = ${f(wu)}`, `${p} % = ${f(wt)} + ${f(wu)} = ${f(W)}`);
  }
  else if (!intP && p < 10) {
    const ip = Math.floor(p);
    const fp = clean(p - ip);
    const wi = clean(t1 * ip);
    const wf = clean(t1 * fp);
    if (ip === 0) S.push(`1 % = ${f(t1)}`, `${fmt(p)} % = ${fmt(p)} · ${f(t1)} = ${f(W)}`);
    else if (ip === 1) S.push(`1 % = ${f(t1)}`, `${fmt(fp)} % = ${f(wf)}`, `${fmt(p)} % = ${f(wi)} + ${f(wf)} = ${f(W)}`);
    else S.push(`1 % = ${f(t1)}`, `${ip} % = ${f(wi)}`, `${fmt(fp)} % = ${f(wf)}`, `${fmt(p)} % = ${f(wi)} + ${f(wf)} = ${f(W)}`);
  } else S.push(`1 % = ${f(t1)}`, `${fmt(p)} % = ${fmt(p)} · ${f(t1)} = ${f(W)}`);

  if (intP && p < 10 && G < 100 && (100 % G === 0 || G === 75)) {
    S.push(`Tauschtrick: ${fmt(p)} % von ${fmt(G)} = ${fmt(G)} % von ${fmt(p)} = ${fmt(W)}`);
  }
  return S;
}

/** Bruch als Text, z. B. "3/8". */
export const fr = (a, b) => `${a}/${b}`;

/** Anteil eines Jahres als gekürzter Bruch (Zähler, Nenner) für t von T. */
export function yearPart(t, T) {
  return reduce(t, T);
}

/** "a : b · c" Rechnung für Anteil am Jahr, nur wenn Zwischenschritte glatt sind. */
export function partSteps(Zj, a, b, u = '€') {
  const Z = clean((Zj * a) / b);
  if (a === 1) return [`${F(Zj, u)} : ${b} = ${F(Z, u)}`];
  const step = clean(Zj / b);
  if (hasMaxDec(step, 2)) return [`${F(Zj, u)} : ${b} = ${F(step, u)}`, `${F(step, u)} · ${a} = ${F(Z, u)}`];
  return [`${F(Zj, u)} · ${a} : ${b} = ${F(Z, u)}`];
}

/** Lösungsweg für x : d mit Wort am Ergebnis: „… = 48 Monate“. */
export function divTo(x, d, word) {
  const S = divSteps(x, d);
  if (S.length > 1 && S[S.length - 1].startsWith('Probe')) S.pop();
  return tagLast(S, word);
}

/** Hängt eine Einheit an den letzten Schritt an. */
export const tagLast = (steps, u) => steps.map((x, i) => (i === steps.length - 1 && u ? `${x} ${u}` : x));

export const dateStr = (d, m) => `${String(d).padStart(2, '0')}.${String(m).padStart(2, '0')}.`;
