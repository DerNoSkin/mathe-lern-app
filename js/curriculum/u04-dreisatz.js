import { ri, pick, chance, fmt, eur, clean, gcd } from '../util.js';
import { F, mulSteps, divTo } from './helpers.js';

// Proportionale Kontexte: Einheitswerte passend zum Thema
const PROP = [
  {
    one: 'Monat',
    u: '€',
    vals: [[50, 100, 200], [25, 75, 125, 150, 250], [35, 45, 60, 85, 120, 175]],
    text: (a, X, b) => [`In einen Sparplan fließen in ${a} Monaten ${eur(X)}.`, `Wie viel sind es in ${b} Monaten?`],
  },
  {
    one: 'Rolle',
    u: '€',
    vals: [[25, 50, 20], [25, 50, 20, 8, 4], [2.5, 8, 4, 20, 50]],
    text: (a, X, b) => [`${a} gleiche Münzrollen enthalten ${eur(X)}.`, `Wie viel enthalten ${b} solcher Rollen?`],
  },
  {
    one: 'Tag',
    u: '€',
    vals: [[2, 3, 4, 5], [1.5, 2.5, 0.5, 1.2], [0.75, 1.25, 1.8, 2.4]],
    text: (a, X, b) => [`Für ${a} Tage fallen auf einem überzogenen Konto ${eur(X)} Zinsen an.`, `Wie viel sind es für ${b} Tage bei gleichem Kontostand?`],
  },
  {
    one: 'Minute',
    u: 'Scheine',
    vals: [[200, 300, 500], [600, 800, 1000, 1200], [450, 750, 900, 1250]],
    text: (a, X, b) => [`Eine Zählmaschine zählt in ${a} Minuten ${fmt(X)} Scheine.`, `Wie viele Scheine zählt sie in ${b} Minuten?`],
  },
  {
    one: 'Stunde',
    u: '€',
    vals: [[20, 30, 40, 50], [35, 45, 55, 65], [42.5, 37.5, 47.5, 52.5]],
    text: (a, X, b) => [`${a} Beratungsstunden kosten ${eur(X)}.`, `Wie viel kosten ${b} Stunden?`],
  },
];

const prop = {
  id: 'prop',
  title: 'Dreisatz',
  sym: '↑↑',
  desc: 'Je mehr, desto mehr',
  card: [
    { p: 'Beim **Dreisatz** schließt du in drei Schritten von einer bekannten auf eine gesuchte Größe. **Proportional** heißt: je mehr, desto mehr.' },
    { ex: '3 Stück kosten 12 €. Was kosten 5 Stück?', steps: ['Bekannt: 3 Stück → 12 €', 'Auf 1 schließen: 12 € : 3 = 4 €', 'Auf 5 schließen: 5 · 4 € = 20 €'] },
    { tip: 'Manchmal geht es direkt: Von 3 auf 6 Stück ist es das Doppelte – also auch der doppelte Preis.' },
  ],
  gen(lv) {
    if (lv === 3 && chance(0.3)) {
      // Devisen als Dreisatz
      const per100 = pick([92, 88, 95, 85, 90]);
      const b = pick([150, 250, 300, 400, 50, 350]);
      const X = per100;
      const k = clean(b / 100);
      const r = clean(k * X);
      return {
        story: `100 US-Dollar kosten heute ${eur(X)}.`,
        q: `Wie viel kosten ${b} US-Dollar?`,
        a: r,
        unit: '€',
        steps: b === 50 ? ['50 US-Dollar sind die Hälfte von 100 US-Dollar', `${eur(X)} : 2 = ${eur(r)}`] : [`${b} US-Dollar sind ${fmt(k)} · 100 US-Dollar`, ...mulSteps(k, X, '€')],
        wrong: [clean(r * 10), clean(r + X), clean(Math.round((b * 10000) / X) / 100)],
      };
    }
    const c = pick(PROP);
    const u = pick(c.vals[lv - 1]);
    let a, b;
    if (lv === 1) {
      a = ri(2, 5);
      do b = ri(2, 10);
      while (b === a);
    } else if (lv === 2) {
      a = ri(3, 8);
      do b = ri(2, 12);
      while (b === a);
    } else {
      a = ri(6, 12);
      do b = ri(5, 15);
      while (b === a);
    }
    const X = clean(a * u);
    const r = clean(b * u);
    const [s1, s2] = c.text(a, X, b);
    const f = (x) => F(x, c.u);
    return {
      story: s1,
      q: s2,
      a: r,
      unit: c.u,
      steps: [`1 ${c.one}: ${f(X)} : ${a} = ${f(u)}`, `${b} ${c.one === 'Monat' ? 'Monate' : c.one === 'Tag' ? 'Tage' : c.one === 'Rolle' ? 'Rollen' : c.one === 'Minute' ? 'Minuten' : 'Stunden'}: ${b} · ${f(u)} = ${f(r)}`],
      wrong: [clean(r + u), clean(r - u), clean((X * a) / b), clean(X + b)],
    };
  },
};

const ANTI = [
  {
    kind: 'work',
    text: (a, X, b) => [`${a} Mitarbeiter bearbeiten einen Stapel Kreditanträge in ${X} Stunden.`, `Wie viele Stunden brauchen ${b} Mitarbeiter?`],
    u: 'Std.',
    steps: (a, X, b, T, r) => [`1 Mitarbeiter bräuchte ${a} · ${X} = ${T} Stunden`, `${b} Mitarbeiter: ${T} : ${b} = ${r} Stunden`],
  },
  {
    kind: 'machine',
    text: (a, X, b) => [`${a} Zählmaschinen brauchen für den Tagesumsatz ${X} Minuten.`, `Wie viele Minuten brauchen ${b} Maschinen?`],
    u: 'Min.',
    steps: (a, X, b, T, r) => [`1 Maschine bräuchte ${a} · ${X} = ${T} Minuten`, `${b} Maschinen: ${T} : ${b} = ${r} Minuten`],
  },
];

const anti = {
  id: 'anti',
  title: 'Umgekehrter Dreisatz',
  sym: '↑↓',
  desc: 'Je mehr, desto weniger',
  card: [
    { p: '**Umgekehrt proportional** heißt: je mehr, desto weniger. Mehr Mitarbeiter → weniger Zeit. Höhere Sparrate → weniger Monate.' },
    { ex: '4 Mitarbeiter brauchen 6 Stunden. Wie lange brauchen 3?', steps: ['1 Mitarbeiter bräuchte 4 · 6 = 24 Stunden', '3 Mitarbeiter: 24 : 3 = 8 Stunden'] },
    { tip: 'Erkennungsmerkmal: Das Produkt bleibt gleich (4 · 6 = 3 · 8 = 24). Erst malnehmen, dann teilen.' },
  ],
  gen(lv) {
    const k = lv === 1 ? pick(['ctx', 'ctx', 'save']) : pick(['ctx', 'save', 'loan']);
    if (k === 'save' || k === 'loan') {
      const goals = lv === 1 ? [1200, 1800, 2400, 3600] : lv === 2 ? [2400, 3000, 3600, 4800, 6000] : [4500, 5400, 7200, 9000, 10800, 12000];
      let T, a, b;
      let tries = 0;
      do {
        T = pick(goals);
        const rates = lv === 1 ? [50, 100, 150, 200, 300, 400, 600] : [50, 75, 100, 120, 150, 180, 200, 225, 250, 300, 360, 400, 450, 500, 600, 750, 900];
        a = pick(rates);
        b = pick(rates);
        tries++;
      } while ((a === b || T % a || T % b || T / a > 60 || T / b > 60 || T / a < 2 || T / b < 2) && tries < 500);
      if (tries >= 500) [T, a, b] = [3600, 150, 200];
      const X = T / a;
      const r = T / b;
      if (k === 'save')
        return {
          story: `Bei einer Sparrate von ${eur(a)} im Monat dauert es ${X} Monate bis zum Sparziel.`,
          q: `Wie viele Monate sind es bei ${eur(b)} im Monat?`,
          a: r,
          unit: 'Monate',
          steps: [`Sparziel: ${X} · ${eur(a)} = ${eur(T)}`, ...divTo(T, b, 'Monate')],
          wrong: [r + 1, Math.max(1, r - 1), Math.round((X * b) / a) || X + 2],
        };
      return {
        story: `Ein Kredit wird in ${X} gleichen Raten zu je ${eur(a)} getilgt (ohne Zinsen).`,
        q: `Wie viele Raten wären es bei ${eur(b)} pro Rate?`,
        a: r,
        unit: 'Raten',
        steps: [`Kreditbetrag: ${X} · ${eur(a)} = ${eur(T)}`, ...divTo(T, b, 'Raten')],
        wrong: [r + 1, Math.max(1, r - 1), Math.round((X * b) / a) || X + 2],
      };
    }
    const c = pick(ANTI);
    let a, b, m;
    if (lv === 1) [a, b, m] = [ri(2, 6), ri(2, 6), ri(1, 4)];
    else if (lv === 2) [a, b, m] = [ri(3, 8), ri(2, 9), ri(2, 6)];
    else [a, b, m] = [ri(4, 12), ri(3, 10), ri(2, 8)];
    if (a === b) b = a + 1;
    const T = a * b * m;
    const X = T / a;
    const r = T / b;
    const [s1, s2] = c.text(a, X, b);
    return { story: s1, q: s2, a: r, unit: c.u, steps: c.steps(a, X, b, T, r), wrong: [clean((X * b) / a) || r + 2, r + 1, Math.max(1, r - 1), X] };
  },
};

const avg = {
  id: 'avg',
  title: 'Durchschnitt',
  sym: 'Ø',
  desc: 'Mittelwert und gewogener Durchschnitt',
  card: [
    { f: 'Durchschnitt = Summe aller Werte : Anzahl der Werte' },
    { ex: 'Kontostände: 300 €, 500 €, 400 €', steps: ['Summe: 300 + 500 + 400 = 1.200', '1.200 : 3 = 400 €'] },
    { tip: '**Gewogener Durchschnitt:** Jeder Wert zählt so oft, wie er gilt – z. B. Kontostände nach Tagen. 10 Tage 1.200 € und 20 Tage 600 € ergeben (12.000 + 12.000) : 30 = 800 €. Kürzer: 10 und 20 Tage sind 1 : 2, also (1.200 + 2 · 600) : 3 = 800 €.' },
  ],
  gen(lv) {
    if (lv === 3) {
      const d1 = pick([5, 6, 10, 12, 15, 18, 20, 24]);
      const d2 = 30 - d1;
      let b1, b2, sum;
      let t = 0;
      do {
        b1 = 100 * ri(2, 30);
        b2 = 100 * ri(2, 30);
        sum = d1 * b1 + d2 * b2;
        t++;
      } while ((b1 === b2 || sum % 30 !== 0 || (sum / 30) % 10 !== 0) && t < 400);
      if (t >= 400) [b1, b2, sum] = [1200, 600, d1 * 1200 + d2 * 600];
      const r = sum / 30;
      // Tage kürzen: 18 : 12 = 3 : 2
      const g = gcd(d1, d2);
      const [k1, k2] = [d1 / g, d2 / g];
      const steps = [`Tage kürzen: ${d1} : ${d2} = ${k1} : ${k2}`];
      if (k1 > 1) steps.push(`${k1} · ${eur(b1)} = ${eur(k1 * b1)}`);
      if (k2 > 1) steps.push(`${k2} · ${eur(b2)} = ${eur(k2 * b2)}`);
      steps.push(`${eur(k1 * b1)} + ${eur(k2 * b2)} = ${eur(sum / g)}`, `${eur(sum / g)} : ${k1 + k2} = ${eur(r)}`);
      return {
        story: `Ein Konto hatte ${d1} Tage lang ${eur(b1)} Guthaben und ${d2} Tage lang ${eur(b2)}.`,
        q: 'Wie hoch war das durchschnittliche Guthaben in diesen 30 Tagen?',
        a: r,
        unit: '€',
        steps,
        wrong: [clean((b1 + b2) / 2), r + 100, Math.abs(r - 100) || r + 200],
      };
    }
    const n = lv === 1 ? 2 : pick([3, 4]);
    const m = lv === 1 ? 10 * ri(10, 90) : 10 * ri(20, 90);
    const devs = [];
    let sumDev = 0;
    for (let i = 0; i < n - 1; i++) {
      const d = 10 * ri(-15, 15);
      devs.push(d);
      sumDev += d;
    }
    devs.push(-sumDev);
    const vals = devs.map((d) => m + d);
    // Ausreißer wie „380, 420 und 10 Besucher“ wirken erfunden
    if (vals.some((v) => v < m / 3) || new Set(vals).size < 2) return avg.gen(lv);
    const sum = vals.reduce((a, b) => a + b, 0);
    const ctx = pick([
      ['Kontostände', '€'],
      ['Tagesumsätze am Schalter', '€'],
      ['Besucherzahlen der Filiale', ''],
    ]);
    const fv = vals.map((v) => F(v, ctx[1]));
    const list = fv.slice(0, -1).join(', ') + ' und ' + fv[fv.length - 1] + '.';
    return {
      story: `${ctx[0]}: ${list}`,
      q: 'Wie hoch ist der Durchschnitt?',
      a: m,
      unit: ctx[1],
      steps: [`Summe: ${vals.map((v) => fmt(v)).join(' + ')} = ${fmt(sum)}`, `${fmt(sum)} : ${n} = ${F(m, ctx[1])}`],
      wrong: [m + 10, m - 10, clean(sum / (n + 1)), clean(sum / (n - 1))],
    };
  },
};

const split = {
  id: 'split',
  title: 'Verteilungsrechnung',
  sym: '2:3',
  desc: 'Aufteilen nach Anteilen',
  card: [
    { p: 'Bei der **Verteilungsrechnung** wird ein Betrag nach einem Schlüssel aufgeteilt – z. B. nach Kapitalanteilen oder einem Verhältnis.' },
    { ex: '1.000 € im Verhältnis 2 : 3', steps: ['2 + 3 = 5 Teile', '1 Teil = 1.000 € : 5 = 200 €', '2 Teile = 400 €, 3 Teile = 600 €'] },
    { tip: 'Probe: Alle Anteile zusammen ergeben wieder den Gesamtbetrag.' },
  ],
  gen(lv) {
    if (lv === 3) {
      const caps = pick([[20000, 30000], [10000, 40000], [15000, 25000], [30000, 50000], [12000, 18000], [40000, 60000], [25000, 75000]]);
      const g = gcd(caps[0], caps[1]);
      const ra = caps[0] / g;
      const rb = caps[1] / g;
      const parts = ra + rb;
      const unitPart = pick([100, 200, 250, 500, 1000, 1500]);
      const X = parts * unitPart;
      const who = chance(0.5) ? 0 : 1;
      const r = (who === 0 ? ra : rb) * unitPart;
      return {
        story: `A ist mit ${eur(caps[0])}, B mit ${eur(caps[1])} an einem Unternehmen beteiligt. Der Gewinn von ${eur(X)} wird nach Kapitalanteilen verteilt.`,
        q: `Wie viel erhält ${who === 0 ? 'A' : 'B'}?`,
        a: r,
        unit: '€',
        steps: [`Verhältnis ${fmt(caps[0])} : ${fmt(caps[1])} = ${ra} : ${rb}`, `${ra} + ${rb} = ${parts} Teile`, `1 Teil: ${eur(X)} : ${parts} = ${eur(unitPart)}`, (who === 0 ? ra : rb) === 1 ? `Anteil: 1 Teil = ${eur(r)}` : `${who === 0 ? ra : rb} Teile: ${who === 0 ? ra : rb} · ${eur(unitPart)} = ${eur(r)}`],
        wrong: [X / 2, (who === 0 ? rb : ra) * unitPart, r + unitPart],
      };
    }
    let ratio;
    if (lv === 1) ratio = pick([[1, 2], [1, 3], [2, 3], [3, 2], [1, 4], [3, 1]]);
    else ratio = pick([[1, 2, 3], [2, 3, 5], [1, 1, 2], [3, 4, 5], [2, 2, 1], [1, 2, 2]]);
    const parts = ratio.reduce((a, b) => a + b, 0);
    const unitPart = pick(lv === 1 ? [50, 100, 200, 250, 500] : [100, 150, 200, 250, 400, 500]);
    const X = parts * unitPart;
    const idx = ri(0, ratio.length - 1);
    const r = ratio[idx] * unitPart;
    const names = ['der erste', 'der zweite', 'der dritte'];
    const ctx = pick([
      [`Ein Gewinn von ${eur(X)} wird im Verhältnis ${ratio.join(' : ')} verteilt.`, 'Beteiligte'],
      [`${ratio.length === 2 ? 'Zwei' : 'Drei'} Erben teilen ${eur(X)} im Verhältnis ${ratio.join(' : ')}.`, 'Erbe'],
    ]);
    return {
      story: ctx[0],
      q: `Wie viel erhält ${names[idx]} ${ctx[1]}?`,
      a: r,
      unit: '€',
      steps: [`Teile: ${ratio.join(' + ')} = ${parts}`, `1 Teil: ${eur(X)} : ${parts} = ${eur(unitPart)}`, ratio[idx] === 1 ? `Anteil: 1 Teil = ${eur(r)}` : `${ratio[idx]} Teile: ${ratio[idx]} · ${eur(unitPart)} = ${eur(r)}`],
      wrong: [clean(X / ratio.length), r + unitPart, Math.abs(r - unitPart) || r * 2],
    };
  },
};

export default {
  id: 'u4',
  title: 'Dreisatz & Verteilung',
  desc: 'Der Klassiker im kaufmännischen Rechnen – plus Durchschnitt und Verteilung.',
  color: '#6d28d9',
  skills: [prop, anti, avg, split],
};
