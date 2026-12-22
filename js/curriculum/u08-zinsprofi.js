import { ri, pick, chance, fmt, eur, pc, clean, reduce, hasMaxDec } from '../util.js';

const pa = (p) => `${pc(p)} p.\u00a0a.`;

const zzz = {
  id: 'zzz',
  title: 'Zinszahl & Zinsteiler',
  sym: '#',
  desc: 'Summarische Zinsrechnung',
  card: [
    { p: 'Bei der Abrechnung von Girokonten (Kontokorrent) rechnen Banken klassisch mit der **summarischen Zinsrechnung**: Für jeden Kontostand wird eine Zinszahl gebildet, alle Zinszahlen werden addiert und nur einmal durch den Zinsteiler geteilt.' },
    { f: 'Zinszahl (#) = Kapital · Tage : 100' },
    { f: 'Zinsteiler = 360 : Zinssatz' },
    { f: 'Zinsen = Zinszahl : Zinsteiler' },
    { ex: '4.500 € für 60 Tage zu 4 %', steps: ['Zinszahl: 4.500 · 60 : 100 = 2.700', 'Zinsteiler: 360 : 4 = 90', 'Zinsen: 2.700 : 90 = 30 €'] },
    { table: [['6 %', 'Zinsteiler 60'], ['4 %', '90'], ['3 %', '120'], ['5 %', '72'], ['4,5 %', '80'], ['2 %', '180']] },
  ],
  gen(lv) {
    if (lv === 1 || (lv === 2 && chance(0.35))) {
      const p = lv === 1 ? pick([1, 2, 3, 4, 5, 6, 8, 9, 10, 12, 1.5, 4.5, 7.2]) : pick([1.5, 2.5, 4.5, 7.5, 0.5]);
      const zt = clean(360 / p);
      return { label: 'Wie groß ist der Zinsteiler?', q: `Zinssatz ${pc(p)}`, a: zt, steps: [`Zinsteiler = 360 : ${fmt(p)} = ${fmt(zt)}`], wrong: [clean(100 / p), clean(zt * 2), clean(zt / 2), clean(365 / p) && hasMaxDec(365 / p, 2) ? clean(365 / p) : zt + 10] };
    }
    if (lv === 2) {
      const k = ri(5, 120);
      const K = k * 100;
      const d = pick([10, 20, 30, 40, 45, 50, 60, 90, 12, 15, 25]);
      const zz = k * d;
      return {
        label: 'Berechne die Zinszahl',
        q: `${eur(K)} für ${d} Tage`,
        a: zz,
        steps: [`Zinszahl = ${fmt(K)} · ${d} : 100`, `= ${k} · ${d} = ${fmt(zz)}`],
        wrong: [zz * 10, clean(zz / 10), K * d],
      };
    }
    // Stufe 3: Zinsen über Zinszahl
    let p, zt, Z, d, K, zz;
    let t = 0;
    do {
      p = pick([2, 3, 4, 5, 6, 8, 9, 12]);
      zt = 360 / p;
      Z = ri(5, 120);
      zz = Z * zt;
      d = pick([10, 15, 20, 30, 36, 40, 45, 60, 72, 90, 120]);
      K = (zz * 100) / d;
      t++;
    } while ((!Number.isInteger(K / 100) || K < 500 || K > 50000) && t < 400);
    if (t >= 400) [p, zt, Z, d, K, zz] = [4, 90, 30, 60, 4500, 2700];
    if (chance(0.4))
      return {
        label: 'Zinsen aus Zinszahl und Zinssatz',
        q: `Zinszahl ${fmt(zz)} bei ${pc(p)}`,
        a: Z,
        unit: '€',
        steps: [`Zinsteiler: 360 : ${p} = ${zt}`, `Zinsen: ${fmt(zz)} : ${zt} = ${eur(Z)}`],
        wrong: [clean((zz * p) / 100), Z * 2, Z + 10],
      };
    return {
      story: `Berechne die Zinsen mit der Zinszahl: ${eur(K)} für ${d} Tage zu ${pa(p)}.`,
      q: 'Wie hoch sind die Zinsen?',
      a: Z,
      unit: '€',
      steps: [`Zinszahl: ${fmt(K)} · ${d} : 100 = ${fmt(zz)}`, `Zinsteiler: 360 : ${p} = ${zt}`, `Zinsen: ${fmt(zz)} : ${zt} = ${eur(Z)}`],
      wrong: [Z * 2, Z + 10, clean(Z / 2)],
    };
  },
};

/** Kapital, Zinssatz und Zeit so wählen, dass alle Werte glatt sind (lv 4: schwierigere Tage). */
function pickKPT(lv, mode) {
  for (let t = 0; t < 600; t++) {
    const K = pick([1000, 1200, 1500, 2000, 2400, 2500, 3000, 3600, 4000, 4800, 5000, 6000, 7200, 8000, 9000, 10000, 12000, 15000, 18000, 20000, 24000]);
    const p = pick(mode === 'p' && lv === 1 ? [1, 1.5, 2, 2.5, 3, 4, 5, 6] : mode === 'k' ? [1, 1.5, 2, 2.5, 3, 4, 4.5, 5] : [1, 1.5, 2, 2.5, 3, 4, 4.5, 5, 6]);
    const Zj = clean((K * p) / 100);
    if (!Number.isInteger(Zj)) continue;
    let unit, n, part;
    if (lv === 1) [unit, n] = ['y', 1];
    else if (lv === 2) [unit, n] = ['m', pick([3, 6, 4, 9, 2, 8])];
    else if (lv === 3) [unit, n] = ['d', pick([30, 45, 60, 72, 90, 120, 180, 50, 80, 20, 40, 240])];
    else [unit, n] = ['d', pick([20, 50, 72, 80, 100, 150, 200, 240])];
    if (unit === 'y') part = 1;
    else if (unit === 'm') part = n / 12;
    else part = n / 360;
    const Z = clean(Zj * part);
    if (!Number.isInteger(Z) || Z < 1) continue;
    return { K, p, Zj, Z, unit, n };
  }
  return { K: 6000, p: 3, Zj: 180, Z: 90, unit: 'm', n: 6 };
}

const timeTxt = (unit, n) => (unit === 'y' ? 'im Jahr' : unit === 'm' ? `in ${n} Monaten` : `in ${n} Tagen`);

function upSteps(Z, unit, n, Zj) {
  if (unit === 'y') return [];
  const [a, b] = reduce(n, unit === 'm' ? 12 : 360);
  const S = [`${n} ${unit === 'm' ? 'Monate' : 'Tage'} = ${a}/${b} Jahr`];
  if (a > 1) S.push(`1/${b} Jahr: ${eur(Z)} : ${a} = ${eur(Z / a)}`);
  S.push(`Auf ein Jahr: ${eur(Z / a)} · ${b} = ${eur(Zj)}`);
  return S;
}

const zp = {
  id: 'zp',
  title: 'Zinssatz gesucht',
  sym: 'p?',
  desc: 'Welcher Zinssatz steckt dahinter?',
  card: [
    { f: 'Zinssatz = Jahreszinsen · 100 : Kapital' },
    { p: 'Bei kürzeren Laufzeiten rechnest du die Zinsen zuerst auf ein Jahr hoch. Dann schaust du, wie oft 1 % des Kapitals hineinpasst.' },
    { ex: '6.000 € bringen in 6 Monaten 90 € Zinsen', steps: ['Auf ein Jahr: 90 € · 2 = 180 €', '1 % von 6.000 € = 60 €', '180 € : 60 € = 3 → 3 %'] },
  ],
  gen(lv) {
    const { K, p, Zj, Z, unit, n } = pickKPT(lv, 'p');
    const steps = [...upSteps(Z, unit, n, Zj), `1 % von ${eur(K)} = ${eur(K / 100)}`, `${eur(Zj)} : ${eur(K / 100)} = ${fmt(p)} → ${pc(p)}`];
    return {
      story: `${eur(K)} bringen ${timeTxt(unit, n)} ${eur(Z)} Zinsen.`,
      q: 'Wie hoch ist der Zinssatz pro Jahr?',
      a: p,
      unit: '%',
      steps,
      wrong: [clean((Z * 100) / K) !== p && hasMaxDec((Z * 100) / K, 2) ? clean((Z * 100) / K) : p + 1, clean(p * 2), clean(p + 0.5)],
    };
  },
};

const zk = {
  id: 'zk',
  title: 'Kapital gesucht',
  sym: 'K?',
  desc: 'Wie viel muss angelegt werden?',
  card: [
    { f: 'Kapital = Jahreszinsen · 100 : Zinssatz' },
    { ex: 'Bei 3 % gibt es 600 € Zinsen im Jahr', steps: ['3 % = 600 €', '1 % = 200 €', '100 % = 20.000 €'] },
    { tip: 'Typische Kundenfrage: „Wie viel muss ich anlegen, damit ich 100 € Zinsen im Monat bekomme?“ – Erst auf ein Jahr hochrechnen (1.200 €), dann über 1 % zum Kapital.' },
  ],
  gen(lv) {
    const { K, p, Zj, Z, unit, n } = pickKPT(lv, 'k');
    const steps = [...upSteps(Z, unit, n, Zj), `${pc(p)} = ${eur(Zj)}`];
    // Halbe Prozente zuerst verdoppeln: 2,5 % = 225 € → 5 % = 450 €
    const f = Number.isInteger(p) ? 1 : 2;
    if (f === 2) steps.push(`Verdoppeln: ${pc(2 * p)} = ${eur(2 * Zj)}`);
    if (p !== 1) steps.push(`1 % = ${eur(f * Zj)} : ${fmt(f * p)} = ${eur(Zj / p)}`);
    steps.push(`100 % = 100 · ${eur(K / 100)} = ${eur(K)}`);
    // Typische Fehler: nicht hochgerechnet, nicht durch den Zinssatz geteilt
    const wrong = [unit === 'y' ? clean(K / 10) : clean(Math.round((Z * 10000) / p) / 100), clean(Zj * 100), clean(K * 2)];
    const story =
      unit === 'y'
        ? pick([`Ein Sparer erhält bei ${pa(p)} ${eur(Z)} Zinsen im Jahr.`, `Ein Kunde möchte bei ${pa(p)} jedes Jahr ${eur(Z)} Zinsen bekommen.`])
        : `Ein Festgeld zu ${pa(p)} bringt ${timeTxt(unit, n)} genau ${eur(Z)} Zinsen.`;
    return { story, q: unit === 'y' && story.includes('möchte') ? 'Wie viel muss er anlegen?' : 'Wie hoch ist das Kapital?', a: K, unit: '€', steps, wrong };
  },
};

const zd = {
  id: 'zd',
  title: 'Laufzeit gesucht',
  sym: 't?',
  desc: 'Wie lange muss es liegen?',
  card: [
    { f: 'Tage = Zinsen · 100 · 360 : (Kapital · Zinssatz)' },
    { p: 'Einfacher im Kopf: Berechne zuerst die Jahreszinsen. Welcher Bruchteil davon wird gesucht?' },
    { ex: '6.000 € zu 4 % bringen 60 € Zinsen', steps: ['Jahreszinsen: 240 €', '60 € von 240 € = 1/4 Jahr', '1/4 Jahr = 3 Monate = 90 Tage'] },
  ],
  gen(lv) {
    if (lv === 3 && chance(0.4)) {
      const K = pick([2000, 4000, 5000, 8000, 10000, 2500]);
      const p = pick([2, 2.5, 3, 4, 5]);
      const Zj = clean((K * p) / 100);
      const n = ri(2, 8);
      return {
        story: `${eur(K)} sollen auf ${eur(K + Zj * n)} wachsen (${pa(p)}, ohne Zinseszins).`,
        q: 'Wie viele Jahre dauert das?',
        a: n,
        unit: 'Jahre',
        steps: [`Zinsen: ${eur(K + Zj * n)} − ${eur(K)} = ${eur(Zj * n)}`, `Jahreszinsen: ${pc(p)} von ${eur(K)} = ${eur(Zj)}`, `${eur(Zj * n)} : ${eur(Zj)} = ${n} Jahre`],
        wrong: [n + 1, n * 2, Math.max(1, n - 1)],
      };
    }
    const { K, p, Zj, Z, unit, n } = pickKPT(lv + 1, 'd');
    const [a, b] = reduce(Z, Zj);
    const asMonths = unit === 'm';
    const res = n;
    // Bruchteil des Jahres in Monate oder Tage umrechnen: 2/9 Jahr → 360 : 9 = 40, 2 · 40 = 80 Tage
    const one = (asMonths ? 12 : 360) / b;
    const word = asMonths ? 'Monate' : 'Tage';
    const steps = [`Jahreszinsen: ${pc(p)} von ${eur(K)} = ${eur(Zj)}`, `${eur(Z)} von ${eur(Zj)} = ${a}/${b} Jahr`];
    if (a === 1) steps.push(`${asMonths ? 12 : 360} : ${b} = ${res} ${word}`);
    else steps.push(`1/${b} Jahr: ${asMonths ? 12 : 360} : ${b} = ${one}`, `${a}/${b} Jahr: ${a} · ${one} = ${res} ${word}`);
    return {
      story: `${eur(K)} zu ${pa(p)} bringen ${eur(Z)} Zinsen.`,
      q: asMonths ? 'Wie viele Monate liegt das Geld?' : 'Wie viele Tage liegt das Geld? (30/360)',
      a: res,
      unit: asMonths ? 'Monate' : 'Tage',
      steps,
      wrong: asMonths ? [res + 1, Math.max(1, res - 1), res * 2] : [res + 30, Math.abs(res - 30) || res + 60, Math.round((res * 365) / 360) !== res ? Math.round((res * 365) / 360) : res + 5],
    };
  },
};

export default {
  id: 'u8',
  title: 'Zinsprofi',
  desc: 'Zinszahl, Zinsteiler und die umgestellte Zinsformel.',
  color: '#4338ca',
  skills: [zzz, zp, zk, zd],
};
