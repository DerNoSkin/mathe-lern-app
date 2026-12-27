import { pick, chance, fmt, eur, clean, shuffle } from '../util.js';

/** Kurse mit zwei Nachkommastellen anzeigen (1,10 statt 1,1). */
const rf = (r) => (Number.isInteger(r) ? fmt(r) : fmt(r, 2));
import { divRateSteps, tagLast } from './helpers.js';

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

/** Kurs in Stellenwerte zerlegen: 1,15 → 1 + 0,1 + 0,05; 155 → 100 + 50 + 5 (0,25 bleibt zusammen). */
function rateParts(rate) {
  const P = [];
  let rest = rate;
  for (const s of [100, 10, 1, 0.1, 0.01]) {
    if (s === 0.1 && rest === 0.25) {
      P.push(rest);
      break;
    }
    const d = Math.floor(clean(rest / s));
    if (d) P.push(clean(d * s));
    rest = clean(rest - d * s);
  }
  return P;
}

/** Lösungsweg für Euro · Kurs. */
function fxSteps(rate, e) {
  const r = clean(rate * e);
  if (rate >= 0.9 && rate < 1) {
    const d = clean(1 - rate);
    return [`${fmt(rate)} = 1 − ${fmt(d)}`, `${fmt(d)} · ${fmt(e)} = ${fmt(d * e)}`, `${fmt(e)} − ${fmt(d * e)} = ${fmt(r)}`];
  }
  if (rate > 24 && rate < 26) {
    // 25 = 100 : 4
    const q = 25 * e;
    const S = [`100 · ${fmt(e)} = ${fmt(100 * e)}`, `25 · ${fmt(e)} = ${fmt(100 * e)} : 4 = ${fmt(q)}`];
    if (rate !== 25) S.push(`0,5 · ${fmt(e)} = ${fmt(e / 2)}`, `${fmt(q)} ${rate > 25 ? '+' : '−'} ${fmt(e / 2)} = ${fmt(r)}`);
    return S;
  }
  const P = rateParts(rate);
  if (P.length === 1) return [`${fmt(rate * 10)} · ${fmt(e)} = ${fmt(rate * 10 * e)}`, `: 10 → ${fmt(rate)} · ${fmt(e)} = ${fmt(r)}`];
  return [...P.map((x) => `${fmt(x)} · ${fmt(e)} = ${fmt(x * e)}`), `${P.map((x) => fmt(x * e)).join(' + ')} = ${fmt(r)}`];
}

/** Typische Fehler beim Umrechnen in Euro: malgenommen oder 1 : 1 gerechnet bzw. Komma und gerundeter Kurs. */
const euroWrong = (f, rate, e) => (rate < 2 ? [Math.round(f * rate), f] : [e * 10, Math.round(f / rateParts(rate)[0])]);

const EUR_AMOUNTS = [
  [100, 200, 300, 400, 500, 600, 800, 1000],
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
    { tip: 'Knapp unter 1? Abziehen: 0,95 · 400 = 400 − 20 = 380.' },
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
    } while (!Number.isInteger(r) && t < 100);
    const P = rateParts(rate);
    return {
      story: `Kurs: 1 € = ${rf(rate)} ${c}. Ein Kunde tauscht ${eur(e)} in ${CUR[c].n}.`,
      q: `Wie viele ${c} erhält er?`,
      a: r,
      unit: c,
      steps: tagLast(fxSteps(rate, e), c),
      // Typische Fehler: geteilt, Komma verschoben, letzte Stelle des Kurses vergessen (unter 1: addiert statt abgezogen)
      wrong: [rate < 2 ? Math.round(e / rate) : Math.round(r / 10), clean(r * 10), rate < 1 ? clean(2 * e - r) : clean(r - P[P.length - 1] * e)],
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
    { ex: '550 USD in Euro bei einem Kurs von 1,10', steps: ['Komma verschieben: 550 : 1,1 = 5.500 : 11', '55 : 11 = 5, also 5.500 : 11 = 500', 'Probe: 500 · 1,1 = 550 ✓'] },
    { tip: 'Bei 1,25 hilft Erweitern: 375 : 1,25 = 1.500 : 5 = 300 (beides mal 4).' },
    { tip: 'Fremdwährung → Euro: **teilen**. Die Probe (Ergebnis · Kurs) zeigt sofort, ob es stimmt.' },
  ],
  gen(lv) {
    const E = [[100, 200, 300, 400, 500, 600, 1000], [100, 200, 300, 400, 500, 1000], [250, 400, 500, 750, 1000, 2000]];
    let c, rate, e, f;
    let t = 0;
    do {
      [c, rate] = pickRate(lv);
      e = pick(E[lv - 1]);
      f = clean(e * rate);
      t++;
    } while (!Number.isInteger(f) && t < 100);
    return {
      story: `Kurs: 1 € = ${rf(rate)} ${c}. Eine Kundin tauscht ${fmt(f)} ${c} in Euro.`,
      q: 'Wie viele Euro erhält sie?',
      a: e,
      unit: '€',
      steps: divRateSteps(f, rate, c, '€'),
      wrong: [...euroWrong(f, rate, e), clean(e / 10)],
    };
  },
};

const PAIRS = [
  ['USD', 1.08, 1.12],
  ['USD', 1.1, 1.14],
  ['USD', 1.05, 1.09],
  ['CHF', 0.92, 0.96],
  ['GBP', 0.84, 0.88],
  ['GBP', 0.85, 0.89],
  ['CHF', 0.94, 0.98],
  ['PLN', 4.2, 4.3],
  ['DKK', 7.4, 7.5],
  ['SEK', 11.2, 11.5],
];
const EASY_PAIRS = PAIRS.slice(0, 7);

/** Dritter Fall: „in Schwedischen Kronen“ (Beträge und Konten). */
const dat = (c) => CUR[c].n.replace('sche ', 'schen ');
const BUY = (n) => [`Eine Firma überweist eine Rechnung in ${n} von ihrem Eurokonto.`, `Ein Kunde überweist seiner Tochter im Ausland Geld in ${n}. Sein Konto wird in Euro geführt.`];
const SELL = (n) => [`Eine Firma erhält eine Zahlung in ${n} und lässt sie in Euro gutschreiben.`, `Eine Kundin bekommt Zinsen in ${n}. Der Betrag wird ihrem Eurokonto gutgeschrieben.`];

/** Ergibt der Betrag krumme Fremdwährung (250 · 1,05), wird er verdoppelt. */
const wholeAmount = (e, g, b) => (Number.isInteger(clean(e * g)) && Number.isInteger(clean(e * b)) ? e : e * 2);

const fx3 = {
  id: 'fx3',
  title: 'Geld- und Briefkurs',
  sym: 'G|B',
  desc: 'Welcher Kurs gilt für den Kunden?',
  card: [
    { p: 'Für **Devisen** (Guthaben in Fremdwährung) nennen Banken zwei Kurse: den **Geldkurs** und den **Briefkurs**. Bei der Mengennotierung ist der Geldkurs der niedrigere.' },
    { f: 'Kunde kauft Devisen → Geldkurs' },
    { f: 'Kunde verkauft Devisen → Briefkurs' },
    { p: '**Kunde kauft Devisen** (er überweist z. B. eine Rechnung in US-Dollar): Die Bank rechnet mit dem **Geldkurs** – der Kunde bekommt weniger Dollar je Euro.' },
    { p: '**Kunde verkauft Devisen** (er erhält z. B. eine Zahlung in US-Dollar und lässt sie in Euro gutschreiben): Die Bank rechnet mit dem **Briefkurs** – er braucht mehr Dollar für jeden Euro.' },
    { ex: 'Geld 1,08 / Brief 1,12: Kunde kauft für 500 € Dollar', steps: ['Kunde kauft → Geldkurs 1,08', '500 · 1,08 = 540 USD'] },
    { tip: 'Bargeld in Fremdwährung heißt **Sorten**. Dafür gelten eigene, für den Kunden meist ungünstigere Kurse.' },
    { tip: 'Merke: Für den Kunden gilt immer der **ungünstigere** Kurs. Die Differenz zwischen beiden Kursen ist der Verdienst der Bank.' },
  ],
  gen(lv) {
    const [c, g, b] = pick(lv === 2 ? EASY_PAIRS : PAIRS);
    const head = `Kurse für ${c}: Geld ${rf(g)} / Brief ${rf(b)}.`;
    const k = lv === 1 ? pick(['which', 'which', 'tf']) : lv === 2 ? pick(['buy', 'sell', 'which']) : pick(['need', 'buy', 'sell']);
    if (k === 'which') {
      const buy = chance(0.5);
      const opts = shuffle(['Geldkurs', 'Briefkurs']);
      return {
        label: 'Welcher Kurs gilt?',
        story: pick(buy ? BUY(dat(c)) : SELL(dat(c))),
        q: lv === 1 ? (buy ? 'Kunde kauft Devisen' : 'Kunde verkauft Devisen') : 'Geldkurs oder Briefkurs?',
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
        ['Für Bargeld in Fremdwährung gelten dieselben Kurse wie für Devisen.', false, 'Falsch: Bargeld heißt Sorten. Dafür gelten eigene, meist ungünstigere Kurse.'],
        ['Überweist ein Kunde eine Rechnung in US-Dollar, kauft er Devisen.', true, 'Richtig: Er zahlt Euro und braucht Dollar, es gilt der Geldkurs.'],
      ]);
      return { tf: st[1], label: 'Stimmt das?', q: st[0], a: 0, steps: [st[2]] };
    }
    if (k === 'buy') {
      const e = wholeAmount(pick([100, 200, 250, 300, 400, 500, 1000]), g, b);
      const r = clean(e * g);
      return {
        story: `${head} Eine Kundin überweist ${eur(e)} auf ein Konto, das in ${dat(c)} geführt wird.`,
        q: `Wie viele ${c} kommen an?`,
        a: r,
        unit: c,
        steps: ['Kundin kauft Devisen → Geldkurs ' + rf(g), ...tagLast(fxSteps(g, e), c)],
        wrong: [clean(e * b), g < 2 ? Math.round(e / g) : Math.round(r / 10), clean(r * 10)],
      };
    }
    if (k === 'sell') {
      const e = wholeAmount(pick([100, 200, 250, 300, 400, 500, 1000]), g, b);
      const f = clean(e * b);
      return {
        story: `${head} Ein Kunde erhält eine Zahlung über ${fmt(f)} ${c} auf sein Eurokonto.`,
        q: 'Wie viele Euro werden gutgeschrieben?',
        a: e,
        unit: '€',
        steps: ['Kunde verkauft Devisen → Briefkurs ' + rf(b), ...divRateSteps(f, b, c, '€')],
        wrong: [Math.round(f / g), ...euroWrong(f, b, e)],
      };
    }
    const e = wholeAmount(pick([500, 1000, 250, 750, 2000]), g, b);
    const f = clean(e * g);
    return {
      story: `${head} Eine Firma muss genau ${fmt(f)} ${c} an einen Lieferanten überweisen.`,
      q: 'Wie viele Euro werden ihrem Konto belastet?',
      a: e,
      unit: '€',
      steps: ['Die Firma kauft Devisen → Geldkurs ' + rf(g), ...divRateSteps(f, g, c, '€')],
      wrong: [Math.round(f / b), ...euroWrong(f, g, e)],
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
