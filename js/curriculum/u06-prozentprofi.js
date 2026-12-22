import { ri, pick, chance, fmt, eur, pc, clean, reduce, hasMaxDec, shuffle } from '../util.js';
import { pctSteps, F } from './helpers.js';

/** Lösungsweg Prozentsatz W von G: auf 100 bringen, als bekannter Bruch oder über 10 %, 5 %, 2,5 % oder 1 %. */
function rateSteps(W, G, u = '€') {
  const p = clean((W / G) * 100);
  const k = G / 100;
  let core = k;
  while (core % 10 === 0) core /= 10;
  if (W * 2 === G) return [`${F(W, u)} ist die Hälfte von ${F(G, u)}`, `= ${pc(p)}`];
  if (k === 1) return [`${F(W, u)} von ${F(G, u)} = ${pc(p)}`];
  if (core < 10 && Number.isInteger(core) && Number.isInteger(p)) return [`Beides durch ${fmt(k)}: ${fmt(W)} von ${fmt(G)} = ${fmt(p)} von 100`, `= ${pc(p)}`];
  const [a, b] = reduce(W, G);
  if (b <= 8) return [`${F(W, u)} von ${F(G, u)} = ${a}/${b}`, `${a}/${b} = ${pc(p)}`];
  const t = [10, 5, 2.5, 1].find((x) => Number.isInteger(clean(p / x)) && hasMaxDec((G * x) / 100, 2)) || 1;
  const part = clean((G * t) / 100);
  const n = clean(p / t);
  if (n === 1) return [`${pc(t)} von ${F(G, u)} = ${F(W, u)}`];
  return [`${pc(t)} von ${F(G, u)} = ${F(part, u)}`, `${F(W, u)} : ${F(part, u)} = ${n}`, `${n} · ${pc(t)} = ${pc(p)}`];
}

const ps = {
  id: 'ps',
  title: 'Prozentsatz',
  sym: '?%',
  desc: 'Wie viel Prozent sind das?',
  card: [
    { f: 'Prozentsatz = Prozentwert : Grundwert · 100' },
    { ex: '30 € von 200 €', steps: ['30/200 = 15/100', '= 15 %'] },
    { tip: 'Bringe den Grundwert auf 100: 30 von 200 ist wie 15 von 100 – also 15 %.' },
    { tip: 'Geht das nicht glatt, hilft ein Baustein: 54 € von 120 € → 5 % sind 6 €, 54 : 6 = 9, also 9 · 5 % = 45 %.' },
  ],
  gen(lv) {
    const Gs = lv === 1 ? [100, 200, 50, 20, 10, 25, 500, 1000] : lv === 2 ? [40, 80, 250, 400, 120, 150, 300, 800] : [120, 160, 180, 240, 360, 75, 125, 1250, 2400, 3600];
    const Ps = lv === 1 ? [5, 10, 20, 25, 30, 40, 50, 60, 75, 80] : lv === 2 ? [5, 10, 15, 20, 25, 30, 35, 40, 60, 75, 2, 4] : [2.5, 3, 6, 7.5, 12.5, 15, 18, 35, 45, 62.5];
    const ctx = pick([
      ['credit', 'Wie viel Prozent sind getilgt?', '€'],
      ['customers', 'Wie viel Prozent sind das?', ''],
      ['depot', 'Wie hoch ist der Aktienanteil in Prozent?', '€'],
      [null, null, '€'],
    ]);
    let G, p, W;
    let t = 0;
    do {
      G = pick(Gs);
      p = pick(Ps);
      W = clean((G * p) / 100);
      t++;
    } while ((!(ctx[2] === '' ? Number.isInteger(W) : hasMaxDec(W, 1)) || W <= 0 || W >= G) && t < 400);
    if (t >= 400) [G, p, W] = [200, 15, 30];
    const scale = ctx[2] === '€' ? (G < 1000 ? pick([10, 100]) : 1) : G < 100 ? 10 : 1;
    G = clean(G * scale);
    W = clean(W * scale);
    const stories = {
      credit: `Von ${eur(G)} Kreditsumme sind bereits ${eur(W)} zurückgezahlt.`,
      customers: p <= 40 ? `Von ${fmt(G)} Kunden einer Filiale haben ${fmt(W)} ein Schließfach gemietet.` : `Von ${fmt(G)} Kunden einer Filiale nutzen ${fmt(W)} das Online-Banking.`,
      depot: `Ein Depot ist ${eur(G)} wert, davon sind ${eur(W)} in Aktien angelegt.`,
    };
    ctx[0] = ctx[0] && stories[ctx[0]];
    const steps = rateSteps(W, G, ctx[2]);
    const wrong = [clean(p < 10 ? p * 10 : 100 - p), clean(p * 2 <= 100 ? p * 2 : p - 5), clean(p + 5), clean(p / 2)];
    if (!ctx[0]) return { q: `${eur(W)} von ${eur(G)}`, label: 'Wie viel Prozent sind das?', a: p, unit: '%', steps, wrong };
    return { story: ctx[0], q: ctx[1], a: p, unit: '%', steps, wrong };
  },
};

/** Grundwert über einen bequemen Zwischenschritt. */
function baseSteps(p, W, u = '€') {
  const G = clean((W * 100) / p);
  for (const t of [50, 25, 20, 12.5, 10, 5, 2.5, 2, 1, 0.5]) {
    const k = clean(p / t);
    if (Number.isInteger(k) && k >= 1 && hasMaxDec(W / k, 2)) {
      const S = [];
      if (k > 1) S.push(`${pc(t)} = ${F(W, u)} : ${k} = ${F(W / k, u)}`);
      else S.push(`${pc(t)} = ${F(W, u)}`);
      S.push(`100 % = ${F(W / k, u)} · ${fmt(100 / t)} = ${F(G, u)}`);
      return S;
    }
  }
  return [`1 % = ${F(W, u)} : ${fmt(p)} = ${F(W / p, u)}`, `100 % = ${F(G, u)}`];
}

const gw = {
  id: 'gw',
  title: 'Grundwert',
  sym: 'G?',
  desc: 'Vom Teil auf das Ganze',
  card: [
    { f: 'Grundwert = Prozentwert · 100 : Prozentsatz' },
    { ex: '20 % sind 50 €. Wie viel sind 100 %?', steps: ['20 % = 1/5', '100 % = 5 · 50 € = 250 €'] },
    { p: 'Oder über 1 %: 1 % = 50 € : 20 = 2,50 € → 100 % = 250 €.' },
    { tip: 'Frage dich immer: **Was ist gegeben, was ist gesucht?** Der Grundwert ist das Ganze (100 %).' },
  ],
  gen(lv) {
    const Ps = lv === 1 ? [10, 50, 25, 20] : lv === 2 ? [5, 1, 75, 40, 30, 2] : [15, 12.5, 60, 35, 19, 2.5, 8, 45];
    let p, G, W;
    let t = 0;
    do {
      p = pick(Ps);
      G = lv === 1 ? 10 * ri(2, 99) * pick([1, 10]) : pick([200, 300, 400, 500, 600, 800, 1000, 1200, 1500, 1600, 2000, 2400, 2500, 3000, 4000, 5000, 6000, 8000]);
      W = clean((G * p) / 100);
      t++;
    } while ((!hasMaxDec(W, 2) || W < 1) && t < 400);
    const steps = baseSteps(p, W);
    const wrong = [clean((W * p) / 100) || clean(W * 2), clean(W + (W * p) / 100), clean(G * 2), clean(G / 2)];
    const list = [[`${pc(p)} eines Betrags sind ${eur(W)}.`, 'Wie hoch ist der Betrag?']];
    if (p <= 10) list.push([`Die Provision von ${pc(p)} beträgt ${eur(W)}.`, 'Wie hoch war der Umsatz?']);
    if (G >= 1500 && G <= 6000) list.push([`${eur(W)} sind ${pc(p)} eines Monatsgehalts.`, 'Wie hoch ist das Gehalt?']);
    if (p >= 5 && p <= 50 && p !== 19) list.push([`Ein Rabatt von ${pc(p)} macht ${eur(W)} aus.`, 'Wie hoch war der ursprüngliche Preis?']);
    if (p === 19) list.push([`Eine Rechnung weist 19 % Mehrwertsteuer aus: ${eur(W)}.`, 'Wie hoch ist der Nettobetrag?']);
    const ctx = pick(list);
    return { story: ctx[0], q: ctx[1], a: G, unit: '€', steps, wrong };
  },
};

const bn = {
  id: 'bn',
  title: 'Aufschlag, Rabatt & MwSt',
  sym: '±%',
  desc: 'Vermehrter und verminderter Grundwert',
  card: [
    { p: '**Vermehrter Grundwert** („auf Hundert“): Betrag plus Aufschlag, z. B. 19 % Mehrwertsteuer. **Verminderter Grundwert** („im Hundert“): Betrag minus Rabatt oder Skonto.' },
    { f: '+ 19 % → · 1,19' },
    { f: '− 3 % → · 0,97' },
    { ex: 'Netto 300 € + 19 % MwSt', steps: ['19 % von 300 € = 57 €', '300 € + 57 € = 357 €'] },
    { tip: '**Rückwärts** nie Prozent vom Endbetrag abziehen! Brutto 119 € entspricht 119 % → Netto sind 100 € (nicht 119 € − 19 %).' },
  ],
  gen(lv) {
    const k = lv === 1 ? pick(['up', 'down']) : lv === 2 ? pick(['up', 'down', 'mwst', 'skonto']) : pick(['back', 'back', 'mwstin', 'skontoback']);
    if (k === 'up' || k === 'down') {
      const p = pick(lv === 1 ? [10, 50, 20, 25] : [5, 15, 30, 40]);
      const G = p === 25 ? 4 * ri(5, 60) * pick([1, 5]) : 10 * ri(4, 90);
      const d = clean((G * p) / 100);
      const r = k === 'up' ? G + d : G - d;
      const story = k === 'up' ? `Ein Preis von ${eur(G)} steigt um ${pc(p)}.` : `Auf einen Preis von ${eur(G)} gibt es ${pc(p)} Rabatt.`;
      return {
        story,
        q: 'Wie hoch ist der neue Preis?',
        a: clean(r),
        unit: '€',
        steps: [...pctSteps(p, G, '€'), `${eur(G)} ${k === 'up' ? '+' : '−'} ${eur(d)} = ${eur(r)}`],
        wrong: [clean(k === 'up' ? G - d : G + d), d, clean(r + 10)],
      };
    }
    if (k === 'mwst') {
      const p = pick([19, 19, 7]);
      const G = p === 19 ? pick([100, 200, 300, 400, 500, 1000, 50, 150, 250, 600]) : pick([100, 200, 300, 400, 500, 50, 1000]);
      const d = clean((G * p) / 100);
      const r = clean(G + d);
      return {
        story: `Zu einem Nettobetrag von ${eur(G)} kommen ${pc(p)} Mehrwertsteuer hinzu.`,
        q: 'Wie hoch ist der Bruttobetrag?',
        a: r,
        unit: '€',
        steps: [...pctSteps(p, G, '€'), `${eur(G)} + ${eur(d)} = ${eur(r)}`],
        wrong: [d, clean(G - d), clean(r + 10)],
      };
    }
    if (k === 'skonto') {
      const p = pick([2, 3]);
      const G = 50 * ri(4, 40);
      const d = clean((G * p) / 100);
      const r = clean(G - d);
      return {
        story: `Eine Rechnung über ${eur(G)} wird innerhalb der Frist mit ${pc(p)} Skonto bezahlt.`,
        q: 'Wie hoch ist der Zahlbetrag?',
        a: r,
        unit: '€',
        steps: [...pctSteps(p, G, '€'), `${eur(G)} − ${eur(d)} = ${eur(r)}`],
        wrong: [d, clean(G + d), clean(G - p)],
      };
    }
    if (k === 'mwstin') {
      const G = pick([100, 200, 300, 400, 500, 1000, 50, 150, 250]);
      const B = clean(G * 1.19);
      const t = clean(B - G);
      return {
        story: `Ein Bruttobetrag von ${eur(B)} enthält 19 % Mehrwertsteuer.`,
        q: 'Wie viel Mehrwertsteuer ist enthalten?',
        a: t,
        unit: '€',
        steps: [`Brutto = 119 % = ${eur(B)}`, `1 % = ${eur(B)} : 119 = ${eur(B / 119)}`, `19 % = 19 · ${eur(B / 119)} = ${eur(t)}`],
        wrong: [clean((B * 19) / 100), clean(t * 2), clean(B - t * 2)],
      };
    }
    if (k === 'skontoback') {
      const p = pick([2, 3]);
      const G = 100 * ri(2, 30);
      const Z = clean((G * (100 - p)) / 100);
      return {
        story: `Ein Kunde zahlt nach Abzug von ${pc(p)} Skonto ${eur(Z)}.`,
        q: 'Wie hoch war der Rechnungsbetrag?',
        a: G,
        unit: '€',
        steps: [`${eur(Z)} entsprechen ${100 - p} %`, `1 % = ${eur(Z)} : ${100 - p} = ${eur(Z / (100 - p))}`, `100 % = ${eur(G)}`],
        wrong: [clean(Z + (Z * p) / 100), clean(Z - (Z * p) / 100), G + 100],
      };
    }
    // back: Rückrechnung von Brutto / nach Rabatt / nach Erhöhung
    const kind = pick(['brutto', 'rabatt', 'erh']);
    if (kind === 'brutto') {
      const N = pick([100, 200, 300, 400, 500, 50, 1000, 600]);
      const B = clean(N * 1.19);
      return {
        story: `Ein Bruttobetrag von ${eur(B)} enthält 19 % Mehrwertsteuer.`,
        q: 'Wie hoch ist der Nettobetrag?',
        a: N,
        unit: '€',
        steps: [`Brutto = 119 % = ${eur(B)}`, `1 % = ${eur(B)} : 119 = ${eur(B / 119)}`, `100 % = ${eur(N)}`],
        wrong: [clean(B * 0.81), clean(B - 19), clean(N + 19)],
      };
    }
    if (kind === 'rabatt') {
      const p = pick([20, 25, 10, 40]);
      const G = pick([80, 100, 120, 160, 200, 240, 300, 400, 500, 800]);
      const Z = clean((G * (100 - p)) / 100);
      return {
        story: `Nach ${pc(p)} Rabatt kostet ein Artikel ${eur(Z)}.`,
        q: 'Wie hoch war der ursprüngliche Preis?',
        a: G,
        unit: '€',
        steps: baseSteps(100 - p, Z).map((s, i) => (i === 0 ? `${eur(Z)} = ${100 - p} % → ` + s : s)),
        wrong: [clean(Z * (1 + p / 100)), clean(Z + p), G + 20],
      };
    }
    const p = pick([25, 20, 50, 10]);
    const G = p === 25 ? 4 * ri(5, 40) : 10 * ri(2, 16);
    const Z = clean((G * (100 + p)) / 100);
    return {
      story: `Nach einer Erhöhung um ${pc(p)} kostet die Kontoführung ${eur(Z)} im Jahr.`,
      q: 'Wie viel kostete sie vorher?',
      a: G,
      unit: '€',
      steps: baseSteps(100 + p, Z).map((s, i) => (i === 0 ? `${eur(Z)} = ${100 + p} % → ` + s : s)),
      wrong: [clean(Z * (1 - p / 100)), clean(Z > p ? Z - p : Z / 2), G + 10],
    };
  },
};

const points = (d) => `${fmt(d)} ${clean(d) === 1 ? 'Prozentpunkt' : 'Prozentpunkte'}`;

const pp = {
  id: 'pp',
  title: 'Prozentpunkte & Veränderung',
  sym: 'pp',
  desc: 'Prozent ist nicht gleich Prozentpunkt',
  card: [
    { p: '**Prozentpunkte** sind die einfache Differenz zwischen zwei Prozentsätzen. Die **prozentuale Veränderung** setzt die Differenz ins Verhältnis zum Ausgangswert.' },
    { f: 'Veränderung in % = (Neu − Alt) : Alt · 100' },
    { ex: 'Zins steigt von 2 % auf 3 %', steps: ['3 % − 2 % = 1 Prozentpunkt', '1 : 2 = 0,5 → um 50 % gestiegen'] },
    { tip: 'Nach −50 % braucht es +100 %, um wieder beim Ausgangswert zu sein. Verluste wiegen schwerer als gleich große Gewinne.' },
  ],
  gen(lv) {
    const k = lv === 1 ? pick(['pp', 'pp', 'chg1']) : lv === 2 ? pick(['pp', 'rel', 'chg']) : pick(['rel', 'chg', 'twice', 'recover']);
    if (k === 'pp') {
      const a = pick([0.5, 1, 1.5, 2, 2.5, 3, 3.5, 4]);
      let b;
      do b = pick([1, 1.5, 2, 2.5, 3, 3.5, 4, 4.5, 5, 6]);
      while (b <= a);
      const d = clean(b - a);
      return {
        story: `Der Zinssatz für Tagesgeld steigt von ${pc(a)} auf ${pc(b)}.`,
        q: 'Um wie viele Prozentpunkte ist er gestiegen?',
        a: d,
        unit: 'Prozentpunkte',
        steps: [`${pc(b)} − ${pc(a)} = ${points(d)}`],
        wrong: [clean((d / a) * 100), clean(d + 1), clean(a + b)],
      };
    }
    if (k === 'rel') {
      const [a, b] = pick([[2, 3], [4, 5], [2, 2.5], [1, 1.5], [4, 3], [5, 4], [2, 1.5], [1, 2], [3, 4.5], [4, 6], [5, 3]]);
      const up = b > a;
      const ch = clean((Math.abs(b - a) / a) * 100);
      return {
        story: `Ein Zinssatz ${up ? 'steigt' : 'sinkt'} von ${pc(a)} auf ${pc(b)}.`,
        q: `Um wie viel Prozent ist er ${up ? 'gestiegen' : 'gesunken'}?`,
        a: ch,
        unit: '%',
        steps: [`Differenz: ${points(Math.abs(b - a))}`, `${fmt(Math.abs(b - a))} von ${fmt(a)} = ${a === 1 ? '' : `${fmt(Math.abs(b - a) / a)} = `}${pc(ch)}`],
        wrong: [clean(Math.abs(b - a)), clean((Math.abs(b - a) / b) * 100), clean(ch * 2)],
      };
    }
    if (k === 'chg' || k === 'chg1') {
      const pcts = k === 'chg1' ? [10, 50, 100] : [20, 25, 40, 75, 10, 30];
      let a, p, b, up;
      let t = 0;
      do {
        a = pick([8, 10, 12, 16, 20, 24, 40, 50, 60, 80, 120, 200, 400]);
        p = pick(pcts);
        up = p === 100 ? true : chance(0.6);
        b = clean(up ? a * (1 + p / 100) : a * (1 - p / 100));
        t++;
      } while ((!hasMaxDec(b, 2) || b <= 0) && t < 200);
      const list = [[`Der Kurs einer Aktie ${up ? 'steigt' : 'fällt'} von ${eur(a)} auf ${eur(b)}.`, 'er']];
      if (a <= 60) list.push([`Die Kontoführungsgebühr ${up ? 'steigt' : 'sinkt'} von ${eur(a)} auf ${eur(b)}.`, 'sie']);
      const ctx = pick(list);
      return {
        story: ctx[0],
        q: `Um wie viel Prozent ist ${ctx[1]} ${up ? 'gestiegen' : 'gesunken'}?`,
        a: p,
        unit: '%',
        steps: [`Differenz: ${eur(Math.abs(b - a))}`, `${eur(Math.abs(b - a))} von ${eur(a)} = ${fmt(Math.abs(b - a) / a)} = ${pc(p)}`],
        wrong: [clean(Math.abs(b - a)), clean((Math.abs(b - a) / b) * 100), clean(p * 2)].filter((x) => x !== p),
      };
    }
    if (k === 'twice') {
      const [p1, p2, r, opts] = pick([
        [10, 10, 21],
        [20, 20, 44],
        [50, 50, 125],
        [10, 20, 32],
        [25, -20, 0],
        [100, -50, 0],
        [20, -20, -4, [-4, 0, 4, -2]],
        [50, -50, -25, [-25, 0, 25, -50]],
      ]);
      const sg = (v) => (v > 0 ? '+' : '−') + pc(Math.abs(v));
      const story = `Ein Depot verändert sich erst um ${sg(p1)}, danach um ${sg(p2)}.`;
      const steps = [`Aus 100 € werden ${eur(100 * (1 + p1 / 100))}`, `danach ${eur(100 * (1 + p1 / 100) * (1 + p2 / 100))}`];
      if (opts) {
        const o = shuffle(opts);
        return {
          story,
          q: 'Wie hoch ist die Veränderung insgesamt?',
          options: o.map((v) => (v > 0 ? '+' : v < 0 ? '−' : '±') + pc(Math.abs(v))),
          correct: o.indexOf(r),
          a: r,
          steps: [...steps, `Veränderung insgesamt: ${sg(r)}`],
        };
      }
      return {
        story,
        q: 'Um wie viel Prozent hat sich das Depot insgesamt verändert?',
        a: r,
        unit: '%',
        steps: [...steps, r === 0 ? 'Insgesamt: keine Veränderung (0 %)' : `Insgesamt: +${pc(r)}`],
        wrong: r === 0 ? (p1 === 25 ? [5, 45, 2.5] : [50, 25, 150]) : [p1 + p2, r + 1, r + 10],
      };
    }
    const [drop, need] = pick([[50, 100], [20, 25], [75, 300], [60, 150], [80, 400], [10, 11.1]].slice(0, 5));
    return {
      story: `Eine Aktie verliert ${pc(drop)} ihres Werts.`,
      q: 'Um wie viel Prozent muss sie steigen, um den Verlust auszugleichen?',
      a: need,
      unit: '%',
      steps: [`Aus 100 € werden ${eur(100 - drop)}`, `Zurück auf 100 € fehlen ${eur(drop)}`, `${eur(drop)} von ${eur(100 - drop)} = ${pc(need)}`],
      wrong: [drop, drop * 2 === need ? drop + 10 : drop * 2, need + 25],
    };
  },
};

export default {
  id: 'u6',
  title: 'Prozent-Profi',
  desc: 'Prozentsatz, Grundwert, Brutto und Netto, Prozentpunkte.',
  color: '#0369a1',
  skills: [ps, gw, bn, pp],
};
