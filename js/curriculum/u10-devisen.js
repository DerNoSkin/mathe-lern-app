import { pick, chance, fmt, eur, clean, shuffle, hasMaxDec } from '../util.js';

/** Kurse mit zwei Nachkommastellen anzeigen (1,10 statt 1,1). */
const rf = (r) => (Number.isInteger(r) ? fmt(r) : fmt(r, 2));
import { mulSteps, divRateSteps, tagLast } from './helpers.js';

// Beispielkurse (Mengennotierung: 1 € = x Fremdwährung)
const CUR = {
  USD: { n: 'US-Dollar', r: [[1.1, 1.2, 1.25], [1.08, 1.15, 1.05], [1.12, 1.15, 1.08]] },
  CHF: { n: 'Schweizer Franken', r: [[0.9], [0.95], [0.96, 0.94]] },
  GBP: { n: 'Britische Pfund', r: [[0.8], [0.85], [0.88, 0.84]] },
  JPY: { n: 'Yen', r: [[], [160, 150], [160, 165, 155]] },
  SEK: { n: 'Schwedische Kronen', r: [[], [11], [11.2, 11.5]] },
  CZK: { n: 'Tschechische Kronen', r: [[], [25], [24.5, 25.5]] },
  NOK: { n: 'Norwegische Kronen', r: [[], [], [11.5, 12]] },
  PLN: { n: 'Złoty', r: [[], [], [4.3, 4.25]] },
  DKK: { n: 'Dänische Kronen', r: [[], [], [7.5]] },
};

function pickRate(lv) {
  const options = [];
  for (const [c, v] of Object.entries(CUR)) for (const r of v.r[lv - 1]) options.push([c, r]);
  return pick(options);
}

const EUR_AMOUNTS = [
  [100, 200, 300, 400, 500, 1000],
  [100, 200, 250, 400, 500, 800, 1000, 2000],
  [150, 250, 350, 400, 600, 750, 1200, 1500, 2500],
];

const fx1 = {
  id: 'fx1',
  title: 'Euro in Fremdwährung',
  sym: '€→$',
  desc: 'Mengennotierung: malnehmen',
  card: [
    { p: 'Im Euroraum gilt die **Mengennotierung**: Der Kurs gibt an, wie viele Einheiten der Fremdwährung man für 1 € bekommt, z. B. 1 € = 1,10 USD.' },
    { f: 'Fremdwährung = Euro · Kurs' },
    { ex: '300 € in USD bei einem Kurs von 1,10', steps: ['1 · 300 = 300', '0,1 · 300 = 30', '300 + 30 = 330 USD'] },
    { tip: 'Euro → Fremdwährung: **malnehmen**. Alle Kurse in den Aufgaben sind runde Beispielkurse.' },
  ],
  gen(lv) {
    let c, rate, e, r;
    let t = 0;
    do {
      [c, rate] = pickRate(lv);
      e = pick(EUR_AMOUNTS[lv - 1]);
      r = clean(e * rate);
      t++;
    } while (!hasMaxDec(r, 2) && t < 100);
    return {
      story: `Kurs: 1 € = ${rf(rate)} ${c}. Ein Kunde tauscht ${eur(e)} in ${CUR[c].n}.`,
      q: `Wie viele ${c} erhält er?`,
      a: r,
      unit: c,
      steps: tagLast(mulSteps(rate, e), c),
      wrong: [clean(e / rate) && hasMaxDec(e / rate, 2) ? clean(e / rate) : clean(r + e / 10), clean(r * 10), clean(r + rate)],
    };
  },
};

const fx2 = {
  id: 'fx2',
  title: 'Fremdwährung in Euro',
  sym: '$→€',
  desc: 'Mengennotierung: teilen',
  card: [
    { f: 'Euro = Fremdwährung : Kurs' },
    { ex: '550 USD in Euro bei einem Kurs von 1,10', steps: ['Komma verschieben: 550 : 1,1 = 5.500 : 11', '5.500 : 11 = 500', 'Probe: 500 · 1,1 = 550 ✓'] },
    { tip: 'Fremdwährung → Euro: **teilen**. Die Probe (Ergebnis · Kurs) zeigt sofort, ob es stimmt.' },
  ],
  gen(lv) {
    const E = [[100, 200, 300, 500], [100, 200, 400, 500, 1000], [250, 400, 500, 750, 1000, 2000]];
    let c, rate, e, f;
    let t = 0;
    do {
      [c, rate] = pickRate(lv);
      e = pick(E[lv - 1]);
      f = clean(e * rate);
      t++;
    } while (!hasMaxDec(f, 2) && t < 100);
    return {
      story: `Kurs: 1 € = ${rf(rate)} ${c}. Eine Kundin tauscht ${fmt(f)} ${c} in Euro.`,
      q: 'Wie viele Euro erhält sie?',
      a: e,
      unit: '€',
      steps: divRateSteps(f, rate, c, '€'),
      wrong: [clean(f * rate) && hasMaxDec(f * rate, 2) ? clean(f * rate) : e + 50, clean(e * 10), clean(e + rate * 10)],
    };
  },
};

const PAIRS = [
  ['USD', 1.08, 1.12],
  ['USD', 1.1, 1.14],
  ['USD', 1.05, 1.09],
  ['CHF', 0.92, 0.96],
  ['GBP', 0.84, 0.88],
];

const fx3 = {
  id: 'fx3',
  title: 'Geld- und Briefkurs',
  sym: 'G|B',
  desc: 'Welcher Kurs gilt für den Kunden?',
  card: [
    { p: 'Banken nennen zwei Kurse: den **Geldkurs** und den **Briefkurs**. Bei der Mengennotierung ist der Geldkurs der niedrigere.' },
    { p: '**Kunde kauft Devisen** (z. B. Dollar für die Reise): Die Bank rechnet mit dem **Geldkurs** – der Kunde bekommt weniger Dollar je Euro.' },
    { p: '**Kunde verkauft Devisen** (tauscht Dollar zurück): Die Bank rechnet mit dem **Briefkurs** – der Kunde muss mehr Dollar je Euro abgeben.' },
    { ex: 'Geld 1,08 / Brief 1,12: Kunde kauft für 500 € Dollar', steps: ['Kunde kauft → Geldkurs 1,08', '500 · 1,08 = 540 USD'] },
    { tip: 'Merke: Für den Kunden gilt immer der **ungünstigere** Kurs. Die Differenz zwischen beiden Kursen ist der Verdienst der Bank.' },
  ],
  gen(lv) {
    const [c, g, b] = pick(PAIRS);
    const head = `Kurse für ${c}: Geld ${rf(g)} / Brief ${rf(b)}.`;
    const k = lv === 1 ? pick(['which', 'which', 'tf']) : lv === 2 ? pick(['buy', 'sell', 'which']) : pick(['need', 'buy', 'sell', 'tf']);
    if (k === 'which') {
      const buy = chance(0.5);
      const opts = shuffle(['Geldkurs', 'Briefkurs']);
      return {
        label: 'Welcher Kurs gilt?',
        story: buy ? `Ein Kunde kauft ${CUR[c].n} für seine Reise (er zahlt in Euro).` : `Ein Kunde bringt ${CUR[c].n} von der Reise mit und tauscht sie in Euro zurück.`,
        q: buy ? 'Kunde kauft Devisen' : 'Kunde verkauft Devisen',
        options: opts,
        correct: opts.indexOf(buy ? 'Geldkurs' : 'Briefkurs'),
        a: 0,
        steps: buy
          ? ['Kunde kauft Devisen → die Bank verkauft sie', 'Es gilt der Geldkurs (der niedrigere): weniger Fremdwährung je Euro']
          : ['Kunde verkauft Devisen → die Bank kauft sie', 'Es gilt der Briefkurs (der höhere): mehr Fremdwährung je Euro'],
      };
    }
    if (k === 'tf') {
      const st = pick([
        ['Für den Kunden gilt immer der für ihn günstigere Kurs.', false, 'Falsch: Es gilt immer der für den Kunden ungünstigere Kurs.'],
        ['Kauft ein Kunde Devisen, rechnet die Bank mit dem Geldkurs.', true, 'Richtig: Kunde kauft → Geldkurs (weniger Fremdwährung je Euro).'],
        ['Verkauft ein Kunde Devisen, rechnet die Bank mit dem Geldkurs.', false, 'Falsch: Kunde verkauft → Briefkurs.'],
        ['Bei der Mengennotierung ist der Briefkurs höher als der Geldkurs.', true, 'Richtig: z. B. Geld 1,08 / Brief 1,12.'],
      ]);
      return { tf: st[1], label: 'Stimmt das?', q: st[0], a: 0, steps: [st[2]] };
    }
    if (k === 'buy') {
      const e = pick([100, 200, 250, 500, 1000]);
      const r = clean(e * g);
      return {
        story: `${head} Ein Kunde kauft für ${eur(e)} ${CUR[c].n}.`,
        q: `Wie viele ${c} erhält er?`,
        a: r,
        unit: c,
        steps: ['Kunde kauft Devisen → Geldkurs ' + rf(g), ...tagLast(mulSteps(g, e), c)],
        wrong: [clean(e * b), clean(r + 10), clean(e / g) && hasMaxDec(e / g, 2) ? clean(e / g) : clean(r - 5)],
      };
    }
    if (k === 'sell') {
      const e = pick([100, 200, 250, 500, 1000]);
      const f = clean(e * b);
      return {
        story: `${head} Ein Kunde verkauft ${fmt(f)} ${c} an die Bank.`,
        q: 'Wie viele Euro erhält er?',
        a: e,
        unit: '€',
        steps: ['Kunde verkauft Devisen → Briefkurs ' + rf(b), ...divRateSteps(f, b, c, '€')],
        wrong: [clean(f / g) && hasMaxDec(f / g, 2) ? clean(f / g) : e + 20, clean(f * b), e + 10],
      };
    }
    const e = pick([500, 1000, 250, 2000]);
    const f = clean(e * g);
    return {
      story: `${head} Ein Kunde benötigt genau ${fmt(f)} ${c} für eine Reise.`,
      q: 'Wie viel Euro muss er bezahlen?',
      a: e,
      unit: '€',
      steps: ['Kunde kauft Devisen → Geldkurs ' + rf(g), ...divRateSteps(f, g, c, '€')],
      wrong: [clean(f / b) && hasMaxDec(f / b, 2) ? clean(f / b) : e - 20, clean(f * g), e + 40],
    };
  },
};

export default {
  id: 'u10',
  title: 'Devisen',
  desc: 'Euro in Fremdwährung und zurück – mit Geld- und Briefkurs.',
  color: '#0e7490',
  skills: [fx1, fx2, fx3],
};
