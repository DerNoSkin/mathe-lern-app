import { ri, pick, chance, fmt, eur, pc, clean, hasMaxDec, reduce } from '../util.js';
import { pctSteps, divSteps, divTo } from './helpers.js';

const pa = (p) => `${pc(p)} p.\u00a0a.`;

const rate = {
  id: 'rate',
  title: 'Raten & Sparpläne',
  sym: 'Σ',
  desc: 'Summen, Raten, Kreditkosten',
  card: [
    { f: 'Sparsumme = Sparrate · Anzahl der Raten' },
    { f: 'Rate = Kreditbetrag : Anzahl der Raten (ohne Zinsen)' },
    { f: 'Kreditkosten = Summe aller Raten − Kreditbetrag' },
    { ex: '24 Raten zu 550 € für einen Kredit über 12.000 €', steps: ['24 · 550 € = 13.200 €', '13.200 € − 12.000 € = 1.200 € Kosten'] },
    { tip: '24 · 550 rechnest du im Kopf als 24 · 500 + 24 · 50 = 12.000 + 1.200.' },
  ],
  gen(lv) {
    const k = lv === 1 ? pick(['save', 'loan']) : lv === 2 ? pick(['loan', 'cost', 'months']) : pick(['cost', 'flat', 'months']);
    if (k === 'save') {
      const r = pick([25, 50, 75, 100, 150, 200, 250]);
      const y = pick([1, 2, 3, 5]);
      const n = y * 12;
      const s = r * n;
      return {
        story: `Ein Kunde spart monatlich ${eur(r)} in einem Sparplan.`,
        q: `Wie viel hat er nach ${y} ${y === 1 ? 'Jahr' : 'Jahren'} eingezahlt?`,
        a: s,
        unit: '€',
        steps: [`${y} ${y === 1 ? 'Jahr' : 'Jahre'} = ${n} Monate`, `${n} · ${eur(r)} = ${eur(s)}`],
        wrong: [r * y, s + r * 12, s - r],
      };
    }
    if (k === 'loan') {
      const n = lv === 1 ? pick([10, 12, 20, 24]) : pick([36, 48, 60, 24]);
      const r = pick([100, 125, 150, 200, 250, 300, 400, 500]);
      const K = r * n;
      return {
        story: `Ein Kredit über ${eur(K)} wird in ${n} gleichen Monatsraten zurückgezahlt (ohne Zinsen).`,
        q: 'Wie hoch ist eine Rate?',
        a: r,
        unit: '€',
        steps: divSteps(K, n, '€'),
        // Falsche Laufzeit: ein Jahr zu viel oder zu wenig, falls das glatt ist
        wrong: [r * 2, n > 12 && Number.isInteger(K / (n - 12)) ? K / (n - 12) : Number.isInteger(K / (n + 12)) ? K / (n + 12) : r - 50, r + 50],
      };
    }
    if (k === 'cost') {
      const n = pick([12, 24, 36, 48]);
      let K = pick([6000, 12000, 9000, 18000, 24000]);
      // 6.000, 12.000 und 24.000 € ergeben bei 36 Raten keine glatte Grundrate; das 1,5-Fache schon
      if (!hasMaxDec(K / n, 2)) K = (K * 3) / 2;
      const base = K / n;
      const add = pick([10, 20, 25, 30, 50]);
      const r = base + add;
      const sum = r * n;
      return {
        story: `Ein Kredit über ${eur(K)} wird mit ${n} Monatsraten zu je ${eur(r)} zurückgezahlt.`,
        q: 'Wie hoch sind die Kreditkosten insgesamt?',
        a: sum - K,
        unit: '€',
        steps: [`Summe der Raten: ${n} · ${eur(r)} = ${eur(sum)}`, `${eur(sum)} − ${eur(K)} = ${eur(sum - K)}`],
        wrong: [sum, add, (sum - K) * 2],
      };
    }
    if (k === 'months') {
      const r = pick([150, 200, 250, 300, 400, 500]);
      const n = pick([6, 9, 12, 15, 18, 20, 24]);
      const goal = r * n;
      return {
        story: `Für ein Sparziel von ${eur(goal)} legt eine Kundin jeden Monat ${eur(r)} zurück.`,
        q: 'Wie viele Monate braucht sie (ohne Zinsen)?',
        a: n,
        unit: 'Monate',
        steps: divTo(goal, r, 'Monate'),
        wrong: [n + 1, n * 2, Math.max(1, n - 2)],
      };
    }
    // flat: vereinfachter Ratenkredit (Zinsen auf den Ursprungsbetrag)
    const [K, p, y] = pick([[12000, 5, 2], [6000, 4, 2], [12000, 3, 2], [24000, 5, 1], [9000, 4, 1], [18000, 6, 2], [24000, 4, 2], [12000, 4, 1], [6000, 5, 2], [18000, 4, 1]]);
    const n = y * 12;
    const Z = clean((K * p * y) / 100);
    const r = clean((K + Z) / n);
    return {
      story: `Vereinfachte Rechnung: Ein Kredit über ${eur(K)} kostet ${pa(p)} auf den Kreditbetrag. Laufzeit ${y} ${y === 1 ? 'Jahr' : 'Jahre'}, ${n} gleiche Monatsraten.`,
      q: 'Wie hoch ist eine Rate?',
      a: r,
      unit: '€',
      steps: [...(y === 1 ? [`Zinsen: ${pc(p)} von ${eur(K)} = ${eur(Z)}`] : [`Zinsen pro Jahr: ${pc(p)} von ${eur(K)} = ${eur(Z / y)}`, `${y} Jahre: ${y} · ${eur(Z / y)} = ${eur(Z)}`]), `Gesamt: ${eur(K)} + ${eur(Z)} = ${eur(K + Z)}`, `${eur(K + Z)} : ${n} = ${eur(r)}`],
      wrong: [clean(K / n), clean((K + Z / y) / n), clean(r + 50)],
    };
  },
};

const ann = {
  id: 'ann',
  title: 'Annuitätendarlehen',
  icon: 'house',
  desc: 'Zins und Tilgung',
  card: [
    { p: 'Bei einem **Annuitätendarlehen** bleibt die Rate (Annuität) gleich. Sie besteht aus Zins und Tilgung. Mit jeder Rate sinkt die Restschuld – der Zinsanteil wird kleiner, der Tilgungsanteil größer.' },
    { f: 'Jahresrate = Darlehen · (Zinssatz + Tilgungssatz) : 100' },
    { f: 'Monatsrate = Jahresrate : 12' },
    { ex: '240.000 €, 3 % Zins, 2 % anfängliche Tilgung', steps: ['3 % + 2 % = 5 %', '5 % von 240.000 € = 12.000 € pro Jahr', '12.000 € : 12 = 1.000 € pro Monat'] },
    { tip: 'Erster Monat: Zinsanteil = Darlehen · Zinssatz : 100 : 12. Der Rest der Rate ist Tilgung.' },
  ],
  gen(lv) {
    const combos = [
      [200000, 3, 2],
      [240000, 3, 2],
      [300000, 3.5, 2.5],
      [180000, 4, 2],
      [360000, 3, 1],
      [150000, 4, 2],
      [120000, 3, 3],
      [400000, 3.5, 1.5],
      [480000, 3, 2],
      [250000, 2.5, 2.5],
      [240000, 3.5, 2.5],
      [270000, 4, 2],
      [210000, 3.5, 2.5],
      [300000, 3, 2],
      [360000, 3.5, 1.5],
      [180000, 3, 2],
    ];
    let K, z, t;
    let tries = 0;
    do {
      [K, z, t] = pick(combos);
      tries++;
    } while (lv >= 2 && (K * (z + t)) % 1200 !== 0 && tries < 100);
    const J = clean((K * (z + t)) / 100);
    const M = clean(J / 12);
    if (lv === 1) {
      return {
        story: `Darlehen: ${eur(K)}, Zinssatz ${pc(z)}, anfängliche Tilgung ${pc(t)}.`,
        q: 'Wie hoch ist die Jahresrate?',
        a: J,
        unit: '€',
        steps: [`${pc(z)} + ${pc(t)} = ${pc(z + t)}`, ...pctSteps(z + t, K, '€')],
        wrong: [clean((K * z) / 100), clean((K * t) / 100), clean(J * 2)],
      };
    }
    if (lv === 2) {
      return {
        story: `Darlehen: ${eur(K)}, Zinssatz ${pc(z)}, anfängliche Tilgung ${pc(t)}.`,
        q: 'Wie hoch ist die Monatsrate?',
        a: M,
        unit: '€',
        steps: [`${pc(z)} + ${pc(t)} = ${pc(z + t)}`, `${pc(z + t)} von ${eur(K)} = ${eur(J)} pro Jahr`, `${eur(J)} : 12 = ${eur(M)} pro Monat`],
        wrong: [J, clean((K * z) / 1200), clean(M * 2)],
      };
    }
    const Zm = clean((K * z) / 1200);
    const Tm = clean(M - Zm);
    if (chance(0.5))
      return {
        story: `Darlehen: ${eur(K)}, Zinssatz ${pc(z)}, anfängliche Tilgung ${pc(t)}. Monatsrate: ${eur(M)}.`,
        q: 'Wie hoch ist der Zinsanteil der ersten Monatsrate?',
        a: Zm,
        unit: '€',
        steps: [`Jahreszinsen anfangs: ${pc(z)} von ${eur(K)} = ${eur((K * z) / 100)}`, `${eur((K * z) / 100)} : 12 = ${eur(Zm)}`],
        wrong: [Tm, clean((K * z) / 100), M],
      };
    return {
      story: `Darlehen: ${eur(K)}, Zinssatz ${pc(z)}, anfängliche Tilgung ${pc(t)}. Monatsrate: ${eur(M)}.`,
      q: 'Wie hoch ist der Tilgungsanteil der ersten Monatsrate?',
      a: Tm,
      unit: '€',
      steps: [`Jahreszinsen anfangs: ${pc(z)} von ${eur(K)} = ${eur((K * z) / 100)}`, `Zinsanteil: ${eur((K * z) / 100)} : 12 = ${eur(Zm)}`, `Tilgung: ${eur(M)} − ${eur(Zm)} = ${eur(Tm)}`],
      wrong: [Zm, clean((K * t) / 100), M],
    };
  },
};

const bel = {
  id: 'bel',
  title: 'Beleihung & Eigenkapital',
  sym: '60%',
  desc: 'Rechnen wie in der Baufinanzierung',
  card: [
    { p: 'Bei Baufinanzierungen ermittelt die Bank den **Beleihungswert** – einen vorsichtig angesetzten, dauerhaft erzielbaren Wert der Immobilie. Bis zur **Beleihungsgrenze** (oft 60 % des Beleihungswerts) gilt ein Kredit als erstrangig gesichert.' },
    { f: 'Max. erstrangiger Kredit = Beleihungswert · Beleihungsgrenze' },
    { f: 'Beleihungsauslauf = Darlehen : Beleihungswert · 100' },
    { f: 'Darlehensbedarf = Kaufpreis + Nebenkosten − Eigenkapital' },
    { tip: 'Kaufnebenkosten (Grunderwerbsteuer, Notar, Grundbuch, ggf. Makler) liegen je nach Bundesland und Makler bei rund 5–12 % des Kaufpreises. In den Aufgaben rechnen wir mit runden Werten.' },
  ],
  gen(lv) {
    const k = lv === 1 ? pick(['ek', 'nk']) : lv === 2 ? pick(['grenze', 'bedarf', 'ek']) : pick(['auslauf', 'combo']);
    if (k === 'ek') {
      const P = 10000 * ri(15, 60);
      const q = pick(lv === 1 ? [10, 20, 25, 30] : [15, 35, 40]);
      const E = clean((P * q) / 100);
      return { story: `Kaufpreis einer Wohnung: ${eur(P)}. Die Bank erwartet ${pc(q)} Eigenkapital.`, q: 'Wie viel Eigenkapital ist nötig?', a: E, unit: '€', steps: pctSteps(q, P, '€'), wrong: [clean(P - E), clean(E * 10), clean(E / 2)] };
    }
    if (k === 'nk') {
      const P = 10000 * ri(15, 60);
      const q = pick([10, 8, 12]);
      const N = clean((P * q) / 100);
      return {
        story: `Kaufpreis: ${eur(P)}. Für Nebenkosten werden ${pc(q)} des Kaufpreises angesetzt.`,
        q: 'Wie hoch sind die Gesamtkosten?',
        a: clean(P + N),
        unit: '€',
        steps: [...pctSteps(q, P, '€'), `${eur(P)} + ${eur(N)} = ${eur(P + N)}`],
        wrong: [N, clean(P - N), clean(P + N * 10)],
      };
    }
    if (k === 'grenze') {
      const W = 10000 * ri(15, 60);
      const g = pick([60, 60, 80, 70]);
      const r = clean((W * g) / 100);
      return {
        story: `Der Beleihungswert eines Hauses beträgt ${eur(W)}, die Beleihungsgrenze ${pc(g)}.`,
        q: 'Bis zu welchem Betrag ist ein Kredit erstrangig gesichert?',
        a: r,
        unit: '€',
        steps: pctSteps(g, W, '€'),
        wrong: [clean(W - r), W, clean(r + W / 10)],
      };
    }
    if (k === 'bedarf') {
      const P = 10000 * ri(20, 50);
      const E = 5000 * ri(6, 30);
      return {
        story: `Gesamtkosten (Kaufpreis und Nebenkosten): ${eur(P)}. Der Kunde bringt ${eur(E)} Eigenkapital mit.`,
        q: 'Wie hoch ist der Darlehensbedarf?',
        a: P - E,
        unit: '€',
        steps: [`${eur(P)} − ${eur(E)} = ${eur(P - E)}`],
        wrong: [P + E, P - E - 10000, P - E + 5000],
      };
    }
    if (k === 'auslauf') {
      const [D, W] = pick([[240000, 300000], [150000, 200000], [180000, 300000], [210000, 300000], [160000, 200000], [270000, 300000], [200000, 250000], [300000, 400000], [120000, 200000], [225000, 300000], [260000, 400000], [275000, 500000], [350000, 500000], [170000, 200000], [320000, 400000], [425000, 500000]]);
      const r = clean((D / W) * 100);
      const [a, b] = reduce(D, W);
      return {
        story: `Ein Darlehen über ${eur(D)} ist durch eine Immobilie mit ${eur(W)} Beleihungswert gesichert.`,
        q: 'Wie hoch ist der Beleihungsauslauf?',
        a: r,
        unit: '%',
        steps: [`${eur(D)} von ${eur(W)} = ${a}/${b}`, `${a}/${b} = ${r}/100 = ${pc(r)}`],
        wrong: [clean(100 - r), clean(r + 10), clean(r - 5)],
      };
    }
    const P = 50000 * ri(5, 9);
    const N = clean(P * 0.1);
    const E = 5000 * ri(10, 20);
    const D = P + N - E;
    return {
      story: `Kaufpreis ${eur(P)}, Nebenkosten 10 %, Eigenkapital ${eur(E)}.`,
      q: 'Wie hoch ist der Darlehensbedarf?',
      a: D,
      unit: '€',
      steps: [`Nebenkosten: 10 % von ${eur(P)} = ${eur(N)}`, `Gesamtkosten: ${eur(P + N)}`, `${eur(P + N)} − ${eur(E)} = ${eur(D)}`],
      wrong: [P - E, D + N, P + N],
    };
  },
};

export default {
  id: 'u11',
  title: 'Kredite',
  desc: 'Raten, Annuitäten und Beleihung – rechnen wie im Kreditgespräch.',
  color: '#9f1239',
  skills: [rate, ann, bel],
};
