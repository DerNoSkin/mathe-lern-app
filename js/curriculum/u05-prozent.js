import { ri, pick, chance, fmt, eur, pc, clean, shuffle, hasMaxDec } from '../util.js';
import { pctSteps } from './helpers.js';

const FR = {
  1: [[1, 2], [1, 4], [3, 4], [1, 5], [2, 5], [1, 10], [3, 10], [7, 10]],
  2: [[1, 8], [1, 20], [3, 20], [3, 5], [4, 5], [9, 10], [1, 25]],
  3: [[3, 8], [5, 8], [7, 8], [1, 40], [1, 50], [1, 16], [3, 25], [7, 20]],
};
const DEC = {
  1: [0.5, 0.25, 0.1, 0.75, 0.2, 0.3, 0.9],
  2: [0.07, 0.125, 0.05, 1.5, 0.35, 0.02],
  3: [0.005, 1.19, 0.015, 0.625, 1.07, 0.035],
};
const ALLFR = [[1, 2], [1, 3], [1, 4], [1, 5], [1, 6], [1, 8], [1, 10], [1, 20], [2, 3], [3, 4], [2, 5], [3, 8], [3, 5], [5, 8]];

/** Bruch → Prozent: 100 % durch den Nenner, mal den Zähler (7/8 = 100 % − 1/8). */
function fracSteps(n, d) {
  const one = clean(100 / d);
  const p = clean((n / d) * 100);
  const S = d === 16 ? ['1/8 = 12,5 %', '1/16 = die Hälfte davon = 6,25 %'] : [`1/${d} = 100 % : ${d} = ${pc(one)}`];
  if (n > 1) S.push(n === d - 1 ? `${n}/${d} = 100 % − ${pc(one)} = ${pc(p)}` : `${n}/${d} = ${n} · ${pc(one)} = ${pc(p)}`);
  return S;
}

const THIRDS = {
  '1/3': ['1/3 = 100 % : 3 ≈ 33,3 %'],
  '2/3': ['1/3 = 100 % : 3 ≈ 33,3 %', '2/3 = 200 % : 3 ≈ 66,7 %'],
  '1/6': ['1/3 ≈ 33,3 %', '1/6 = die Hälfte davon ≈ 16,7 %'],
  '5/6': ['1/6 = 100 % : 6 ≈ 16,7 %', '5/6 ≈ 100 % − 16,7 % = 83,3 %'],
};

const frac = {
  id: 'frac',
  title: 'Brüche & Prozent',
  sym: '¼',
  desc: 'Die wichtigsten Entsprechungen',
  card: [
    { p: 'Prozent heißt **von Hundert**: 25 % = 25/100 = 1/4 = 0,25.' },
    {
      table: [
        ['1/2', '50 %'],
        ['1/4', '25 %'],
        ['3/4', '75 %'],
        ['1/5', '20 %'],
        ['1/8', '12,5 %'],
        ['1/10', '10 %'],
        ['1/20', '5 %'],
        ['1/3', '≈ 33,3 %'],
      ],
    },
    { p: 'Bruch → Prozent: 100 % durch den Nenner, mal den Zähler. 3/8 = 3 · 12,5 % = 37,5 %.' },
    { tip: 'Wer diese Tabelle kann, rechnet viele Prozentaufgaben blitzschnell: 25 % von 840 € = 840 € : 4 = 210 €.' },
    { p: 'Dezimalzahl → Prozent: Komma zwei Stellen nach rechts (0,35 = 35 %). Prozent → Dezimalzahl: zwei Stellen nach links (7 % = 0,07).' },
  ],
  gen(lv) {
    const k = lv === 1 ? pick(['f2p', 'f2p', 'd2p', 'p2f']) : pick(['f2p', 'd2p', 'p2d', 'p2f', 'third']);
    if (k === 'third') {
      const [n, d] = pick(lv === 2 ? [[1, 3], [2, 3]] : [[1, 6], [1, 3], [2, 3], [5, 6]]);
      const val = Math.round((n / d) * 1000) / 10;
      const all = [[1, 3, 33.3], [2, 3, 66.7], [1, 6, 16.7], [5, 6, 83.3]].map((x) => x[2]);
      const wrongs = shuffle([...all.filter((v) => v !== val), 30, 3.3, 60]).slice(0, 3);
      const opts = shuffle([val, ...wrongs]);
      return {
        label: 'Wie viel Prozent sind das ungefähr?',
        q: `${n}/${d}`,
        options: opts.map((v) => '≈ ' + pc(v)),
        correct: opts.indexOf(val),
        a: val,
        unit: '%',
        steps: THIRDS[`${n}/${d}`],
      };
    }
    if (k === 'f2p') {
      const [n, d] = pick(FR[lv]);
      const p = clean((n / d) * 100);
      return {
        label: 'Wie viel Prozent sind das?',
        q: `${n}/${d}`,
        a: p,
        unit: '%',
        steps: fracSteps(n, d),
        wrong: [clean(p * 2 > 100 ? 100 - p : p * 2), clean(p / 2), clean(p + 5), n * 10 + d === p ? p + 10 : n * 10 + d],
      };
    }
    if (k === 'd2p') {
      const x = pick(DEC[lv]);
      const p = clean(x * 100);
      return { label: 'Schreibe als Prozentsatz', q: fmt(x), a: p, unit: '%', steps: [`· 100 → Komma zwei Stellen nach rechts`, `${fmt(x)} = ${pc(p)}`], wrong: [clean(p * 10 > 100 ? p + 10 : p * 10), clean(p / 10), clean(p + 1)] };
    }
    if (k === 'p2d') {
      const x = pick(DEC[lv]);
      const p = clean(x * 100);
      return { label: 'Schreibe als Dezimalzahl', q: pc(p), a: x, dec: 4, steps: [`: 100 → Komma zwei Stellen nach links`, `${pc(p)} = ${fmt(x)}`], wrong: [clean(x * 10), clean(x / 10), p] };
    }
    // p2f: Prozent → Bruch (Auswahl)
    const [n, d] = pick(FR[lv]);
    const p = clean((n / d) * 100);
    const others = shuffle(ALLFR.filter(([a, b]) => Math.abs(a / b - n / d) > 1e-9)).slice(0, 3);
    const opts = shuffle([[n, d], ...others]);
    return {
      label: 'Welcher Bruch entspricht diesem Prozentsatz?',
      q: pc(p),
      options: opts.map(([a, b]) => `${a}/${b}`),
      correct: opts.findIndex(([a, b]) => a === n && b === d),
      a: p,
      steps: fracSteps(n, d),
    };
  },
};

const p10 = {
  id: 'p10',
  title: '10 %, 5 % und 1 %',
  sym: '10%',
  desc: 'Die Bausteine der Prozentrechnung',
  card: [
    { f: '10 % → Komma eine Stelle nach links' },
    { f: '1 % → Komma zwei Stellen nach links' },
    { table: [['5 %', 'Hälfte von 10 %'], ['20 %', '2 · 10 % (ein Fünftel)'], ['25 %', 'ein Viertel'], ['50 %', 'die Hälfte'], ['0,5 %', 'Hälfte von 1 %']] },
    { ex: '5 % von 260 €', steps: ['10 % von 260 € = 26 €', '5 % = die Hälfte = 13 €'] },
  ],
  gen(lv) {
    let p, G;
    if (lv === 1) {
      const k = pick(['10', '10', '50', '1']);
      if (k === '10') [p, G] = [10, 10 * ri(5, 99) * pick([1, 1, 10])];
      else if (k === '50') [p, G] = [50, 2 * ri(13, 499)];
      else [p, G] = [1, 100 * ri(2, 99)];
    } else if (lv === 2) {
      const k = pick(['5', '25', '20', '1']);
      if (k === '5') [p, G] = [5, 20 * ri(2, 100)];
      else if (k === '25') [p, G] = [25, 4 * ri(5, 250)];
      else if (k === '20') [p, G] = [20, 10 * ri(3, 99)];
      else [p, G] = [1, 10 * ri(21, 999)];
    } else {
      const k = pick(['10c', '5c', '05', '2', '1c']);
      if (k === '10c') [p, G] = [10, clean(ri(12, 99) + pick([0.5, 0.2, 0.8, 0.4]))];
      else if (k === '5c') [p, G] = [5, 2 * ri(11, 99)];
      else if (k === '05') [p, G] = [0.5, 200 * ri(2, 60)];
      else if (k === '2') [p, G] = [2, 50 * ri(3, 99)];
      else [p, G] = [1, 50 * ri(21, 299)];
    }
    const W = clean((G * p) / 100);
    const q = `${pc(p)} von ${eur(G)}`;
    return { q, expr: true, a: W, unit: '€', steps: pctSteps(p, G, '€'), wrong: [clean(W * 10), clean(W / 10), clean(W * 2), clean(W / 2)] };
  },
};

const G2 = [20, 40, 50, 60, 80, 100, 120, 150, 160, 200, 240, 250, 300, 320, 360, 400, 480, 500, 600, 640, 750, 800, 900, 1200, 1500, 2000, 2400];
const G3 = [25, 50, 75, 150, 200, 250, 300, 350, 400, 450, 500, 600, 640, 700, 750, 800, 840, 900, 1200, 1600, 2000, 2400, 3000];

function pickPW(lv) {
  const P = lv === 1 ? [20, 30, 40, 60, 70, 80, 90] : lv === 2 ? [15, 25, 35, 45, 75, 2, 3, 4] : [12, 18, 19, 7, 2.5, 12.5, 16, 8, 9, 11];
  for (let t = 0; t < 400; t++) {
    const p = pick(P);
    const G = lv === 1 ? 10 * ri(3, 99) * pick([1, 1, 10]) : lv === 2 ? pick(G2) : pick(G3);
    const W = clean((G * p) / 100);
    if (W > 0 && Number.isInteger(W)) return [p, G, W];
    if (lv === 3 && hasMaxDec(W, 1) && W > 1) return [p, G, W];
  }
  return [15, 240, 36];
}

const pw = {
  id: 'pw',
  title: 'Prozentwert',
  sym: '%',
  desc: 'p % von einem Betrag',
  card: [
    { f: 'Prozentwert = Grundwert · Prozentsatz : 100' },
    { p: 'Im Kopf geht es mit der **Baukasten-Methode**: Zerlege den Prozentsatz in 10 %, 5 % und 1 %.' },
    { ex: '15 % von 240 €', steps: ['10 % = 24 €', '5 % = 12 €', '15 % = 24 € + 12 € = 36 €'] },
    { tip: '**Tauschtrick:** p % von G = G % von p. 8 % von 50 = 50 % von 8 = 4.' },
    { tip: '19 % (Mehrwertsteuer) = 20 % − 1 %: 19 % von 300 € = 60 € − 3 € = 57 €.' },
  ],
  gen(lv) {
    const [p, G, W] = pickPW(lv);
    const steps = pctSteps(p, G, '€');
    const wrong = [clean(W * 10), clean(W + G / 100), clean(Math.abs(W - G / 10)) || clean(W + G / 10), clean((G * (p + 1)) / 100)];
    if (chance(0.35) && G >= 100) {
      const list = [[`Ein Fonds besteht zu ${pc(p)} aus Anleihen. Der Anleger hat ${eur(G)} investiert.`, 'Wie viel Euro stecken in Anleihen?']];
      if (p < 10) list.push([`Die Bank zahlt einem Vermittler ${pc(p)} Provision auf ${eur(G)}.`, 'Wie hoch ist die Provision?']);
      if (p <= 30 && G >= 1200 && G <= 5000) list.push([`Ein Kunde legt ${pc(p)} seines Monatsgehalts von ${eur(G)} zurück.`, 'Wie viel ist das?']);
      if (p === 19 || p === 7) list.push([`Zu einem Nettobetrag von ${eur(G)} kommen ${pc(p)} Mehrwertsteuer hinzu.`, 'Wie hoch ist die Mehrwertsteuer?']);
      const ctx = pick(list);
      return { story: ctx[0], q: ctx[1], a: W, unit: '€', steps, wrong };
    }
    return { q: `${pc(p)} von ${eur(G)}`, expr: true, a: W, unit: '€', steps, wrong };
  },
};

export default {
  id: 'u5',
  title: 'Prozent-Grundlagen',
  desc: 'Brüche, Prozente und die wichtigsten Abkürzungen.',
  color: '#be185d',
  skills: [frac, p10, pw],
};
