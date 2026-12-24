import { ri, pick, chance, fmt, eur, pc, clean, shuffle, hasMaxDec, gcd, reduce } from '../util.js';
import { pctSteps } from './helpers.js';

const pa = (p) => `${pc(p)} p.\u00a0a.`;

const zz = {
  id: 'zz',
  title: 'Zinseszins',
  sym: 'q²',
  desc: 'Zinsen auf Zinsen',
  card: [
    { p: 'Beim **Zinseszins** werden die Zinsen am Jahresende dem Kapital zugeschlagen und im nächsten Jahr mitverzinst.' },
    { f: 'Endkapital = Kapital · qⁿ   mit q = 1 + p/100' },
    { ex: '1.000 € zu 10 % für 2 Jahre', steps: ['Jahr 1: 1.000 € + 100 € = 1.100 €', 'Jahr 2: 1.100 € + 110 € = 1.210 €'] },
    { tip: 'Im Kopf rechnest du am besten Jahr für Jahr: Kapital plus p %.' },
  ],
  gen(lv) {
    let K, p, n;
    let ask = 'end';
    if (lv === 1) {
      [K, p] = pick([[1000, 10], [2000, 10], [5000, 10], [10000, 10], [1000, 5], [2000, 5], [4000, 5], [10000, 5], [20000, 10], [3000, 10], [4000, 10], [8000, 10], [6000, 5], [8000, 5]]);
      n = 2;
    } else if (lv === 2) {
      [K, p] = pick([[10000, 2], [10000, 3], [10000, 4], [5000, 4], [20000, 3], [50000, 2], [5000, 2], [10000, 1], [20000, 2], [25000, 2], [25000, 4], [50000, 3], [30000, 2], [20000, 4]]);
      n = 2;
      if (chance(0.35)) ask = 'z2';
    } else {
      [K, p, n] = pick([[1000, 10, 3], [2000, 10, 3], [10000, 10, 3], [8000, 5, 3], [4000, 5, 3], [20000, 5, 3], [10000, 5, 3], [5000, 10, 3], [20000, 10, 3], [40000, 5, 3], [16000, 5, 3]]);
      if (chance(0.3)) ask = 'sum';
    }
    const steps = [];
    let k = K;
    const yearZ = [];
    for (let i = 1; i <= n; i++) {
      const z = clean((k * p) / 100);
      yearZ.push(z);
      steps.push(`Jahr ${i}: ${eur(k)} + ${eur(z)} = ${eur(k + z)}`);
      k = clean(k + z);
    }
    if (ask === 'z2') {
      return {
        story: `${eur(K)} werden mit Zinseszins zu ${pa(p)} angelegt.`,
        q: 'Wie hoch sind die Zinsen im 2.\u00a0Jahr?',
        a: yearZ[1],
        unit: '€',
        steps: [steps[0], `Zinsen im 2.\u00a0Jahr: ${pc(p)} von ${eur(K + yearZ[0])} = ${eur(yearZ[1])}`],
        wrong: [yearZ[0], clean(yearZ[0] * 2), clean(yearZ[1] + yearZ[0])],
      };
    }
    if (ask === 'sum') {
      const total = clean(k - K);
      return {
        story: `${eur(K)} liegen ${n} Jahre mit Zinseszins zu ${pa(p)}.`,
        q: 'Wie hoch sind die Zinsen insgesamt?',
        a: total,
        unit: '€',
        steps: [...steps, `Zinsen insgesamt: ${eur(k)} − ${eur(K)} = ${eur(total)}`],
        wrong: [clean(yearZ[0] * n), k, clean(total + yearZ[0])],
      };
    }
    return {
      story: `${eur(K)} werden ${n} Jahre zu ${pa(p)} mit Zinseszins angelegt.`,
      q: 'Wie hoch ist das Endkapital?',
      a: k,
      unit: '€',
      steps,
      wrong: [clean(K + yearZ[0] * n), clean(k + yearZ[0]), clean(K + yearZ[0] + (yearZ[0] * p) / 100)],
    };
  },
};

/** 72 : p in Jahren; krumme Sätze erweitern (72 : 4,5 = 144 : 9). */
function steps72(p) {
  const f = Number.isInteger(p) ? 1 : Number.isInteger(2 * p) ? 2 : 5;
  if (f === 1) return [`72 : ${p} = ${72 / p} Jahre`];
  return [`Beides mal ${f}: 72 : ${fmt(p)} = ${72 * f} : ${fmt(p * f)}`, `${72 * f} : ${fmt(p * f)} = ${fmt(72 / p)} Jahre`];
}

const r72 = {
  id: 'r72',
  title: '72er-Regel & Realzins',
  sym: '72',
  desc: 'Faustregeln für Anleger',
  card: [
    { p: 'Die **72er-Regel** ist eine Faustformel: Teile 72 durch den Zinssatz – das Ergebnis ist ungefähr die Zahl der Jahre, bis sich ein Kapital mit Zinseszins verdoppelt.' },
    { f: 'Verdopplungszeit ≈ 72 : Zinssatz' },
    { p: 'Der **Realzins** zeigt, was nach Abzug der Inflation übrig bleibt.' },
    { f: 'Realzins ≈ Nominalzins − Inflationsrate' },
    { tip: 'Die 72er-Regel funktioniert auch rückwärts – und für die Inflation: Bei 2 % Inflation halbiert sich die Kaufkraft in etwa 36 Jahren.' },
    { tip: 'Krumme Sätze erweitern: 72 : 4,5 = 144 : 9 = 16 Jahre. Und wer real 1 % verdienen will, braucht bei 2 % Inflation etwa 3 % Zinsen.' },
  ],
  gen(lv) {
    const k = lv === 1 ? 'dbl' : lv === 2 ? pick(['dbl', 'inv', 'real']) : pick(['dbl', 'inv', 'half', 'need']);
    if (k === 'dbl') {
      const p = pick(lv === 1 ? [2, 3, 4, 6, 8, 9, 12, 4.5, 3.6, 7.2] : lv === 2 ? [1, 2, 3, 4, 6, 8, 1.5, 4.5] : [1.5, 1.8, 2.4, 3.6, 4.5, 7.2]);
      return {
        story: `Ein Kapital wird zu ${pa(p)} mit Zinseszins angelegt.`,
        q: 'Nach wie vielen Jahren hat es sich ungefähr verdoppelt? (72er-Regel)',
        a: clean(72 / p),
        unit: 'Jahre',
        steps: steps72(p),
        wrong: [100 / p === Math.round(100 / p) ? 100 / p : clean(72 / p + 2), clean(72 / p + 6), clean((72 / p) * 2)],
      };
    }
    if (k === 'inv') {
      const y = pick(lv === 2 ? [6, 8, 9, 12, 18, 24, 36] : [10, 16, 20, 30, 40, 48]);
      const g = gcd(72, y);
      return {
        story: `Ein Kunde möchte, dass sich sein Geld in ${y} Jahren verdoppelt.`,
        q: 'Welcher Zinssatz ist dafür ungefähr nötig? (72er-Regel)',
        a: clean(72 / y),
        unit: '%',
        steps: [`72 : ${y} = ${g > 1 && g < y ? `${72 / g} : ${y / g} = ` : ''}${pc(72 / y)}`],
        wrong: [clean(100 / y) && hasMaxDec(100 / y, 1) ? clean(100 / y) : clean(72 / y + 1), clean(72 / y + 2), clean((72 / y) * 2)],
      };
    }
    if (k === 'half') {
      const i = pick([1.5, 1.8, 2, 2.4, 3, 3.6, 4, 6, 8]);
      return {
        story: `Die Inflationsrate liegt dauerhaft bei ${pc(i)}.`,
        q: 'Nach wie vielen Jahren hat sich die Kaufkraft ungefähr halbiert?',
        a: clean(72 / i),
        unit: 'Jahre',
        steps: steps72(i),
        wrong: [clean(72 / i + 6), clean((72 / i) * 2), 50 / i === Math.round(50 / i) ? 50 / i : clean(72 / i - 2)],
      };
    }
    if (k === 'need') {
      const inf = pick([1.4, 1.8, 2.2, 2.5, 2.7, 3.1]);
      const real = pick([0.5, 0.8, 1, 1.5, 2]);
      return {
        story: `Eine Anlage soll nach Abzug der Inflation real ${pc(real)} bringen. Die Inflation liegt bei ${pc(inf)}.`,
        q: 'Welcher Zinssatz ist dafür ungefähr nötig?',
        a: clean(real + inf),
        unit: '%',
        steps: ['Nominalzins ≈ Realzins + Inflationsrate', `${pc(real)} + ${pc(inf)} = ${pc(real + inf)}`],
        wrong: [clean(Math.abs(inf - real)), clean(real + inf + 1), clean(real + inf - 0.5)],
      };
    }
    const nom = pick([1.5, 2, 2.5, 3, 3.5, 4, 4.5, 5]);
    const inf = pick([1, 1.5, 2, 2.5, 3]);
    const real = clean(nom - inf);
    const story = `Ein Sparbrief bringt ${pc(nom)} Zinsen, die Inflation liegt bei ${pc(inf)}.`;
    const steps = [`${pc(nom)} − ${pc(inf)} = ${real < 0 ? '−' : ''}${pc(Math.abs(real))}`];
    if (real < 0) {
      const opts = shuffle([real, -real, clean(nom + inf), clean(real - 1)]);
      return {
        story,
        q: 'Wie hoch ist der Realzins ungefähr?',
        options: opts.map((v) => (v < 0 ? '−' : v > 0 ? '+' : '±') + pc(Math.abs(v))),
        correct: opts.indexOf(real),
        a: real,
        steps: [...steps, 'Negativ: Das Geld verliert real an Kaufkraft.'],
      };
    }
    return { story, q: 'Wie hoch ist der Realzins ungefähr?', a: real, unit: '%', steps, wrong: [clean(nom + inf), clean(real + 1), clean(nom / inf) && hasMaxDec(nom / inf, 2) ? clean(nom / inf) : clean(real + 0.5)] };
  },
};

/** Stückzahl · Preis im Kopf: über 100 (50 = die Hälfte, 25 = ein Viertel) oder erst die Ziffer, dann die Nullen. */
export function countSteps(n, x) {
  const r = clean(n * x);
  const h = clean(100 * x);
  if (n === 150) return [`100 · ${eur(x)} = ${eur(h)}`, `50 · ${eur(x)} = die Hälfte davon = ${eur(h / 2)}`, `${eur(h)} + ${eur(h / 2)} = ${eur(r)}`];
  if (n === 50 || n === 25) return [`100 · ${eur(x)} = ${eur(h)}`, `${eur(h)} : ${100 / n} = ${eur(r)}`];
  const m = n >= 100 ? 100 : 10;
  if (n === m) return [`${n} · ${eur(x)} = ${eur(r)}`];
  return [`${n / m} · ${eur(x)} = ${eur((n / m) * x)}`, `${m} · ${eur((n / m) * x)} = ${eur(r)}`];
}

/** Dividendenrendite d von kurs: als 1/b, über 1 % des Kurses oder auf Hundertstel. */
function yieldSteps(d, kurs, rd) {
  const [a, b] = reduce(d, kurs);
  if (a === 1) return [`${eur(kurs)} : ${eur(d)} = ${b}, also 1/${b} des Kurses`, `100 % : ${b} = ${pc(rd)}`];
  if (hasMaxDec(kurs / 100, 2)) return [`1 % von ${eur(kurs)} = ${eur(kurs / 100)}`, `${eur(d)} : ${eur(kurs / 100)} = ${fmt(rd)} → ${pc(rd)}`];
  return [`${eur(d)} von ${eur(kurs)} = ${a}/${b} = ${fmt(rd)}/100`, `= ${pc(rd)}`];
}

const akt = {
  id: 'akt',
  title: 'Aktien',
  icon: 'chart',
  desc: 'Kurswert, Dividende, Rendite',
  card: [
    { f: 'Kurswert = Stückzahl · Kurs' },
    { f: 'Dividendenrendite = Dividende : Kurs · 100' },
    { ex: 'Dividende 2 €, Kurs 50 €', steps: ['2 € von 50 € = 4/100', 'Dividendenrendite: 4 %'] },
    { tip: 'Die Dividendenrendite ist ein ganz normaler Prozentsatz. Schnell geht es über 1 % des Kurses: 1 % von 40 € = 0,40 €, also sind 1,20 € Dividende 3 %.' },
    { p: 'Gewinn oder Verlust = Stückzahl · (Verkaufskurs − Kaufkurs). Gebühren kommen in der Praxis noch dazu.' },
  ],
  gen(lv) {
    const k = lv === 1 ? pick(['kw', 'div']) : lv === 2 ? pick(['rend', 'gain', 'kwd']) : pick(['fee', 'inv', 'gain', 'rend']);
    if (k === 'kw' || k === 'kwd') {
      const n = pick(k === 'kw' ? [10, 20, 25, 40, 50, 100, 200] : [10, 20, 40, 50, 100, 150, 200]);
      const price = k === 'kw' ? ri(5, 120) : clean(ri(5, 80) + pick([0.5, 0.25, 0.4, 0.2, 0.75]));
      const r = clean(n * price);
      if (!hasMaxDec(r, 2)) return akt.gen(lv);
      return { story: `Ein Kunde kauft ${n} Aktien zum Kurs von ${eur(price)}.`, q: 'Wie hoch ist der Kurswert?', a: r, unit: '€', steps: countSteps(n, price), wrong: [clean(r * 10), clean(r / 10), clean(r + price)] };
    }
    if (k === 'div') {
      const n = pick([100, 200, 50, 300, 500, 40]);
      const d = pick([0.5, 1, 1.5, 2, 2.5, 3, 1.2, 0.8]);
      const r = clean(n * d);
      return { story: `Ein Anleger hat ${n} Aktien. Die Dividende beträgt ${eur(d)} je Aktie.`, q: 'Wie viel Dividende erhält er insgesamt (vor Steuern)?', a: r, unit: '€', steps: countSteps(n, d), wrong: [clean(r * 10), clean(r / 10), clean(r + n)] };
    }
    if (k === 'rend' || k === 'inv') {
      let d, rd, price;
      let t = 0;
      do {
        d = pick([1, 1.2, 1.5, 2, 2.4, 3, 4, 0.8, 0.6]);
        rd = pick([2, 2.5, 3, 4, 5, 6, 8]);
        price = clean((d * 100) / rd);
        t++;
      } while ((!hasMaxDec(price, 2) || price < 8) && t < 200);
      if (k === 'rend')
        return {
          story: `Eine Aktie notiert bei ${eur(price)} und zahlt ${eur(d)} Dividende.`,
          q: 'Wie hoch ist die Dividendenrendite?',
          a: rd,
          unit: '%',
          steps: yieldSteps(d, price, rd),
          wrong: [clean(rd * 2), clean(rd / 2), clean(price / d) && hasMaxDec(price / d, 1) ? clean(price / d) : rd + 1],
        };
      // 1 % ungerundet zeigen: „3 € : 8 = 0,375 €“, damit „100 % = 37,50 €“ dazu passt
      const onePct = hasMaxDec(d / rd, 2) ? eur(d / rd) : `${fmt(d / rd)} €`;
      return {
        story: `Eine Aktie zahlt ${eur(d)} Dividende. Das entspricht einer Dividendenrendite von ${pc(rd)}.`,
        q: 'Wie hoch ist der Aktienkurs?',
        a: price,
        unit: '€',
        steps: [`${pc(rd)} = ${eur(d)}`, `1 % = ${eur(d)} : ${fmt(rd)} = ${onePct}`, `100 % = ${eur(price)}`],
        wrong: [clean(price * 2), clean(price / 2), clean(d * rd)],
      };
    }
    if (k === 'gain') {
      const n = pick([20, 50, 100, 200, 25, 40]);
      const buy = ri(20, 90);
      const up = chance(0.7);
      const diff = pick([2, 3, 4, 5, 6, 8, 10, 1.5, 2.5]);
      const sell = clean(up ? buy + diff : buy - diff);
      const r = clean(n * diff);
      return {
        story: `${n} Aktien wurden zu ${eur(buy)} gekauft und zu ${eur(sell)} verkauft.`,
        q: `Wie hoch ist der ${up ? 'Gewinn' : 'Verlust'} (ohne Gebühren)?`,
        a: r,
        unit: '€',
        steps: [`Differenz je Aktie: ${eur(Math.abs(sell - buy))}`, ...countSteps(n, diff)],
        wrong: [clean(n * sell), clean(r * 10), clean(diff)],
      };
    }
    const kw = pick([1000, 2000, 2400, 3000, 4000, 5000, 6000, 8000, 10000]);
    const prov = pick([1, 0.5, 0.25]);
    const fee = clean((kw * prov) / 100);
    return {
      story: `Kurswert einer Aktienorder: ${eur(kw)}. Die Bank berechnet ${pc(prov)} Provision.`,
      q: 'Wie viel kostet der Kauf insgesamt?',
      a: clean(kw + fee),
      unit: '€',
      steps: [...pctSteps(prov, kw, '€'), `${eur(kw)} + ${eur(fee)} = ${eur(kw + fee)}`],
      wrong: [fee, clean(kw - fee), clean(kw + fee * 10)],
    };
  },
};

const anl = {
  id: 'anl',
  title: 'Anleihen',
  icon: 'doc',
  desc: 'Kurswert, Kupon, laufende Verzinsung',
  card: [
    { p: 'Anleihekurse werden in **Prozent vom Nennwert** angegeben. Der **Kupon** ist der feste Zinssatz – immer bezogen auf den Nennwert, nicht auf den Kurs.' },
    { f: 'Kurswert = Nennwert · Kurs : 100' },
    { f: 'Laufende Verzinsung = Kupon : Kurs · 100' },
    { ex: 'Nennwert 5.000 €, Kurs 98 %', steps: ['98 % von 5.000 €', '= 5.000 € − 2 % (100 €) = 4.900 €'] },
    { tip: 'Notiert eine Anleihe unter 100 %, ist ihre laufende Verzinsung höher als der Kupon – und umgekehrt.' },
  ],
  gen(lv) {
    const k = lv === 1 ? pick(['kw', 'kup']) : lv === 2 ? pick(['kwh', 'kupd', 'kw2']) : pick(['lv', 'lv', 'gain']);
    if (k === 'kw' || k === 'kwh' || k === 'kw2') {
      const N = k === 'kw2' ? pick([2500, 1500, 7500, 2000, 4000]) : pick([1000, 5000, 10000, 2000, 20000]);
      const kurs = k === 'kw' ? pick([95, 96, 97, 98, 99, 101, 102, 103, 104, 105]) : pick([99.5, 100.5, 97.5, 101.5, 98.5, 102, 96, 103]);
      const r = clean((N * kurs) / 100);
      const diff = clean(Math.abs(kurs - 100));
      return {
        story: `Eine Anleihe mit ${eur(N)} Nennwert notiert bei ${pc(kurs)}.`,
        q: 'Wie hoch ist der Kurswert?',
        a: r,
        unit: '€',
        steps: [`${pc(kurs)} von ${eur(N)}`, `${pc(diff)} von ${eur(N)} = ${eur((N * diff) / 100)}`, `${eur(N)} ${kurs < 100 ? '−' : '+'} ${eur((N * diff) / 100)} = ${eur(r)}`],
        wrong: [clean(N - (N * diff) / 100 === r ? N + (N * diff) / 100 : N - (N * diff) / 100), clean(kurs < 100 ? N - (N * diff) / 10 : N + (N * diff) / 10), N],
      };
    }
    if (k === 'kup' || k === 'kupd') {
      const N = pick([1000, 5000, 10000, 2000, 20000, 6000, 4000]);
      const c = k === 'kup' ? pick([1, 2, 3, 4, 5]) : pick([2.5, 1.5, 3.5, 4.5, 0.5, 1.25]);
      const r = clean((N * c) / 100);
      if (!hasMaxDec(r, 2)) return anl.gen(lv);
      return {
        story: `Eine Anleihe über ${eur(N)} Nennwert hat einen Kupon von ${pc(c)}.`,
        q: 'Wie viel Zinsen zahlt sie pro Jahr?',
        a: r,
        unit: '€',
        steps: pctSteps(c, N, '€'),
        wrong: [clean(r * 10), clean(r / 10), clean(r * 2)],
      };
    }
    if (k === 'lv') {
      const [c, kurs] = pick([[3, 75], [4, 80], [2, 80], [5, 125], [6, 120], [4.5, 90], [3, 120], [2.4, 80], [3, 60], [4, 50], [2, 50], [1.5, 75]]);
      const r = clean((c / kurs) * 100);
      const [a, b] = reduce(c, kurs);
      return {
        story: `Eine Anleihe mit ${pc(c)} Kupon notiert bei ${pc(kurs)}.`,
        q: 'Wie hoch ist die laufende Verzinsung?',
        a: r,
        unit: '%',
        steps: [`${fmt(c)} von ${fmt(kurs)} = ${a}/${b}`, `${a}/${b} = ${pc(r)}`],
        wrong: [c, clean((c * kurs) / 100), clean(r + 1)],
      };
    }
    const N = pick([5000, 10000, 2000, 4000]);
    const buy = pick([95, 96, 97, 98, 99, 94]);
    const r = clean((N * (100 - buy)) / 100);
    return {
      story: `Ein Kunde kauft eine Anleihe mit ${eur(N)} Nennwert zum Kurs von ${pc(buy)} und hält sie bis zur Fälligkeit (Rückzahlung zu 100 %).`,
      q: 'Wie hoch ist der Kursgewinn?',
      a: r,
      unit: '€',
      steps: [`100 % − ${pc(buy)} = ${pc(100 - buy)}`, `${pc(100 - buy)} von ${eur(N)} = ${eur(r)}`],
      wrong: [clean(r * 10), clean((N * buy) / 100), clean(r * 2)],
    };
  },
};

export default {
  id: 'u9',
  title: 'Sparen & Anlegen',
  desc: 'Zinseszins, Faustregeln, Aktien und Anleihen.',
  color: '#047857',
  skills: [zz, r72, akt, anl],
};
