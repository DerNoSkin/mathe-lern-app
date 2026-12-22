import { ri, pick, chance, fmt, eur, pc, clean, reduce, hasMaxDec } from '../util.js';
import { pctSteps, partSteps, dateStr } from './helpers.js';

const pa = (p) => `${pc(p)} p.\u00a0a.`;

const zj = {
  id: 'zj',
  title: 'Jahreszinsen',
  sym: 'p.a.',
  desc: 'Zinsen für ein Jahr',
  card: [
    { f: 'Jahreszinsen = Kapital · Zinssatz : 100' },
    { p: 'K = Kapital, p = Zinssatz pro Jahr („p. a.“ = per annum). Zinsen sind Prozentrechnung mit Zeit: Für ein Jahr sind sie einfach p % vom Kapital.' },
    { ex: '5.000 € zu 3 % für ein Jahr', steps: ['1 % von 5.000 € = 50 €', '3 % = 3 · 50 € = 150 €'] },
    { tip: 'Ohne Zinseszins sind die Zinsen für mehrere Jahre einfach ein Vielfaches: Zinsen für 3 Jahre = 3 · Jahreszinsen.' },
  ],
  gen(lv) {
    let K, p, n = 1;
    let t = 0;
    do {
      if (lv === 1) [K, p] = [pick([1000, 2000, 3000, 5000, 10000, 500, 800, 1500, 4000]), pick([1, 2, 3, 4, 5])];
      else if (lv === 2) {
        [K, p] = [pick([2500, 4000, 6000, 12000, 7500, 1200, 25000, 8000]), pick([1.5, 2.5, 3.5, 0.5, 2, 3, 4])];
        if (chance(0.35)) n = pick([2, 3, 4, 5]);
      } else [K, p] = [pick([7200, 15000, 24000, 3600, 8400, 640, 12500, 4800, 16000]), pick([0.75, 1.25, 2.25, 3.75, 4.5, 1.8, 2.4])];
      t++;
    } while (!Number.isInteger(clean((K * p * n) / 100)) && t < 400);
    const Zj = clean((K * p) / 100);
    const Z = clean(Zj * n);
    const total = lv === 3 && chance(0.35);
    const list = [`Festgeld: ${eur(K)} zu ${pa(p)}`, `Ein Kunde hat ${eur(K)} auf dem Tagesgeldkonto zu ${pa(p)}.`];
    if (p >= 3) list.push(`Ein Kredit über ${eur(K)} kostet ${pa(p)}.`);
    const ctx = pick(list);
    const steps = pctSteps(p, K, '€');
    if (n > 1) steps.push(`${n} Jahre: ${n} · ${eur(Zj)} = ${eur(Z)}`);
    if (total) {
      steps.push(`Guthaben: ${eur(K)} + ${eur(Zj)} = ${eur(K + Zj)}`);
      return { story: `${eur(K)} werden ein Jahr zu ${pa(p)} angelegt.`, q: 'Wie hoch ist das Guthaben nach einem Jahr?', a: clean(K + Zj), unit: '€', steps, wrong: [Zj, clean(K + Zj * 10), clean(K + Zj / 10)] };
    }
    return {
      story: ctx,
      q: n > 1 ? `Wie hoch sind die Zinsen für ${n} Jahre insgesamt (ohne Zinseszins)?` : 'Wie hoch sind die Zinsen für ein Jahr?',
      a: Z,
      unit: '€',
      steps,
      wrong: [clean(Z * 10), clean(Z / 10), clean(Zj * (n + 1)), clean(K * (p + 1) / 100)],
    };
  },
};

const zm = {
  id: 'zm',
  title: 'Monatszinsen',
  sym: '/12',
  desc: 'Zinsen für einige Monate',
  card: [
    { f: 'Monatszinsen = K · p · Monate : (100 · 12)' },
    { ex: '6.000 € zu 4 % für 3 Monate', steps: ['Jahreszinsen: 4 % von 6.000 € = 240 €', '3 Monate = 1/4 Jahr', '240 € : 4 = 60 €'] },
    { table: [['1 Monat', '1/12 Jahr'], ['2 Monate', '1/6 Jahr'], ['3 Monate', '1/4 Jahr'], ['4 Monate', '1/3 Jahr'], ['6 Monate', '1/2 Jahr'], ['8 Monate', '2/3 Jahr'], ['9 Monate', '3/4 Jahr']] },
    { tip: 'Erst die Jahreszinsen, dann der passende Bruchteil des Jahres. Abkürzung: 12 % p. a. sind 1 % im Monat, 6 % p. a. sind 0,5 % im Monat.' },
  ],
  gen(lv) {
    const Ms = lv === 1 ? [6, 3, 12] : lv === 2 ? [1, 2, 4, 9, 8] : [5, 7, 10, 11];
    const Ps = lv === 1 ? [1, 2, 3, 4, 5, 6] : lv === 2 ? [2, 3, 4, 6, 9, 10, 12] : [1.5, 2.5, 3, 4, 4.5, 6, 12];
    const Ks = lv === 1 ? [1000, 2000, 4000, 5000, 6000, 8000, 10000, 12000, 1200, 2400, 3600, 4800] : [1200, 1800, 2400, 3000, 3600, 4800, 6000, 7200, 9600, 12000, 2000, 4000];
    let K, p, m, Zj, Z;
    let t = 0;
    do {
      [K, p, m] = [pick(Ks), pick(Ps), pick(Ms)];
      Zj = clean((K * p) / 100);
      Z = clean((Zj * m) / 12);
      t++;
    } while ((!Number.isInteger(Zj) || !(lv === 3 ? hasMaxDec(Z, 1) : Number.isInteger(Z)) || Z <= 0) && t < 600);
    const [a, b] = reduce(m, 12);
    const dispo = p >= 9;
    const list = [];
    if (p <= 4.5) list.push(`Ein Kunde legt ${eur(K)} für ${m} ${m === 1 ? 'Monat' : 'Monate'} zu ${pa(p)} an.`);
    if (p >= 3) list.push(`Kredit: ${eur(K)} zu ${pa(p)}, Laufzeit ${m} ${m === 1 ? 'Monat' : 'Monate'}.`);
    const story = dispo
      ? `Ein Kunde nutzt ${m} ${m === 1 ? 'Monat' : 'Monate'} lang ${eur(K)} Dispokredit zu ${pa(p)}.`
      : pick(list);
    const steps = [`Jahreszinsen: ${pc(p)} von ${eur(K)} = ${eur(Zj)}`, `${m} ${m === 1 ? 'Monat' : 'Monate'} = ${a === b ? '1 Jahr' : `${a}/${b} Jahr`}`];
    if (a !== b) steps.push(...partSteps(Zj, a, b));
    return { story, q: dispo ? 'Wie viel Zinsen zahlt er?' : 'Wie hoch sind die Zinsen?', a: Z, unit: '€', steps, wrong: [Zj, clean(Zj / m), clean(Z * 2), clean(Z + Zj / 12)] };
  },
};

const zt = {
  id: 'zt',
  title: 'Zinstage zählen',
  sym: '30',
  desc: 'Deutsche Zinsmethode 30/360',
  card: [
    { p: 'Banken rechnen bei vielen Geschäften mit der **deutschen (kaufmännischen) Zinsmethode 30/360**: Jeder Monat hat 30 Tage, das Jahr 360 Tage.' },
    { f: 'Zinstage = (Monat₂ − Monat₁) · 30 + (Tag₂ − Tag₁)' },
    { ex: 'Vom 15.03. bis 10.07.', steps: ['(7 − 3) · 30 = 120 Tage', '10 − 15 = −5 Tage', '120 − 5 = 115 Tage'] },
    { p: 'Der erste Tag zählt nicht mit, der letzte schon. Ein **31.** zählt wie der 30.: Vom 31.03. bis 15.05. sind es (5 − 3) · 30 + (15 − 30) = 45 Tage.' },
    { p: 'Auch der **Februar** hat 30 Tage. Nur wenn der Zeitraum am 28. oder 29. Februar endet, zählst du genau bis zu diesem Tag.' },
    { tip: 'Geht der Zeitraum über den Jahreswechsel, zählst du die Monate nach Dezember weiter (Januar = 13, Februar = 14 …).' },
  ],
  gen(lv) {
    // Tage nur bis 27: Beginn oder Ende am 28. Februar wird nicht überall gleich gezählt
    let d1, m1, d2, m2, cross = false;
    if (lv === 1) {
      if (chance(0.5)) {
        m1 = m2 = ri(1, 12);
        d1 = ri(1, 18);
        d2 = ri(d1 + 3, 27);
      } else {
        d1 = d2 = ri(1, 27);
        m1 = ri(1, 9);
        m2 = ri(m1 + 1, Math.min(12, m1 + 6));
      }
    } else if (lv === 2) {
      m1 = ri(1, 10);
      m2 = ri(m1 + 1, Math.min(12, m1 + 5));
      d1 = ri(1, 25);
      d2 = ri(d1 + 1, 27);
    } else {
      const k = pick(['minus', 'cross', 'start31', 'end31']);
      if (k === 'minus') {
        m1 = ri(1, 9);
        m2 = ri(m1 + 2, 12);
        d2 = ri(1, 24);
        d1 = ri(d2 + 2, 27);
      } else if (k === 'cross') {
        cross = true;
        m1 = ri(9, 12);
        m2 = ri(1, 4);
        d1 = ri(1, 27);
        d2 = ri(1, 27);
      } else if (k === 'start31') {
        m1 = pick([1, 3, 5, 7, 8, 10]);
        m2 = ri(m1 + 1, Math.min(12, m1 + 5));
        d1 = 31;
        d2 = ri(1, 27);
      } else {
        m2 = pick([3, 5, 7, 8, 10, 12]);
        m1 = ri(Math.max(1, m2 - 5), m2 - 1);
        d1 = ri(1, 27);
        d2 = 31;
      }
    }
    const q = `${dateStr(d1, m1)} bis ${dateStr(d2, m2)}${cross ? ' (Folgejahr)' : ''}`;
    const steps = [];
    if (d1 === 31 || d2 === 31) steps.push('Der 31. zählt wie der 30.');
    d1 = Math.min(d1, 30);
    d2 = Math.min(d2, 30);
    const mm = cross ? 12 - m1 + m2 : m2 - m1;
    const days = mm * 30 + (d2 - d1);
    if (cross) steps.push(`Folgejahr: Monat ${m2} + 12 = ${m2 + 12}`, `Monate: (${m2 + 12} − ${m1}) · 30 = ${mm * 30} Tage`);
    else if (mm) steps.push(`Monate: (${m2} − ${m1}) · 30 = ${mm * 30} Tage`);
    if (d2 !== d1 || !mm) steps.push(`Tage: ${d2} − ${d1} = ${fmt(d2 - d1)}`);
    if (mm && d2 !== d1) steps.push(`${mm * 30} ${d2 - d1 >= 0 ? '+' : '−'} ${Math.abs(d2 - d1)} = ${days} Tage`);
    else steps.push(`Zusammen: ${days} Tage`);
    return {
      label: 'Zinstage nach der deutschen Methode (30/360)',
      q,
      a: days,
      unit: 'Tage',
      steps,
      wrong: [days + 1, days - 1 > 0 ? days - 1 : days + 2, days + 30, Math.abs(days - 30) || days + 60],
    };
  },
};

const ztz = {
  id: 'ztz',
  title: 'Tageszinsen',
  sym: '360',
  desc: 'Zinsen für einige Tage',
  card: [
    { f: 'Tageszinsen = K · p · Tage : (100 · 360)' },
    { ex: '3.600 € zu 5 % für 40 Tage', steps: ['Jahreszinsen: 5 % von 3.600 € = 180 €', '40 Tage = 1/9 Jahr', '180 € : 9 = 20 €'] },
    { tip: '**Merksatz:** 6 % für 60 Tage = 1 % des Kapitals. Genauso: 4 % für 90 Tage, 3 % für 120 Tage, 12 % für 30 Tage.' },
  ],
  gen(lv) {
    const Ts = lv === 1 ? [30, 60, 90, 180, 360] : lv === 2 ? [20, 40, 45, 72, 120, 240, 36, 15] : null;
    const Ps = lv === 1 ? [1, 2, 3, 4, 5, 6, 12] : lv === 2 ? [2, 3, 4, 5, 6, 8, 9, 10, 12] : [2, 2.5, 3, 4, 4.5, 5, 6, 8, 9, 10, 12, 1.5];
    let K, p, d, Z;
    let tries = 0;
    do {
      p = pick(Ps);
      d = Ts ? pick(Ts) : pick([10, 12, 18, 24, 25, 27, 32, 48, 50, 54, 63, 75, 80, 84, 96, 100, 105, 108, 135, 144, 150, 160, 200, 210, 225, 270, 300]);
      const cands = [];
      for (let k = 500; k <= (lv === 3 ? 24000 : 12000); k += 100) if (Math.round(k * p * 100 * d) % 3600000 === 0) cands.push(k);
      K = cands.length ? pick(cands) : 0;
      Z = clean((K * p * d) / 36000);
      tries++;
    } while ((!K || Z < 1 || Z > 2000 || !Number.isInteger(clean((K * p) / 100))) && tries < 200);
    const Zj = clean((K * p) / 100);
    const [a, b] = reduce(d, 360);
    const dispo = p >= 8;
    const list = [];
    if (p <= 5) list.push(`Festgeld: ${eur(K)} für ${d} Tage zu ${pa(p)}.`);
    if (p >= 3) list.push(`Ein Kredit über ${eur(K)} läuft ${d} Tage zu ${pa(p)}.`);
    const story = dispo ? `Ein Kunde überzieht sein Konto ${d} Tage lang um ${eur(K)}. Dispozins: ${pa(p)}.` : pick(list);
    const steps = [`Jahreszinsen: ${pc(p)} von ${eur(K)} = ${eur(Zj)}`, `${d} Tage = ${a === b ? '1 Jahr' : `${a}/${b} Jahr`}`];
    if (a !== b) steps.push(...partSteps(Zj, a, b));
    if (Math.abs(p * d - 360) < 1e-9) steps.push(`Merksatz: ${pc(p)} für ${d} Tage = 1 % des Kapitals`);
    return { story, q: 'Wie hoch sind die Zinsen? (30/360)', a: Z, unit: '€', steps, wrong: [clean((K * p * d) / 36500) && hasMaxDec((K * p * d) / 36500, 2) ? clean((K * p * d) / 36500) : clean(Math.round((Z + Zj / 12) * 100) / 100), clean(Z * 2), Zj, clean(Z / 2)] };
  },
};

export default {
  id: 'u7',
  title: 'Zinsrechnung',
  desc: 'Jahres-, Monats- und Tageszinsen nach der deutschen Zinsmethode.',
  color: '#b45309',
  skills: [zj, zm, zt, ztz],
};
