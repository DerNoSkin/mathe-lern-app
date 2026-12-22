import { ri, pick, chance, fmt } from '../util.js';
import { addSteps, subSteps, ergSteps, divSteps } from './helpers.js';

const add = {
  id: 'add',
  title: 'Addieren',
  sym: '+',
  desc: 'Zehner und Einer zerlegen',
  card: [
    { p: 'Im Kopf rechnest du am schnellsten, wenn du Zahlen **zerlegst**: erst die Zehner dazu, dann die Einer.' },
    { ex: '47 + 38', steps: ['47 + 30 = 77', '77 + 8 = 85'] },
    { tip: 'Liegt eine Zahl knapp unter einem Zehner, runde auf und gleiche aus: 47 + 38 = 47 + 40 − 2 = 85.' },
    { p: 'Im Bankalltag brauchst du das ständig: beim Zusammenzählen von Buchungen, Einzahlungen oder Gebühren.' },
  ],
  gen(lv) {
    let a, b;
    if (lv === 1) {
      do {
        a = ri(12, 78);
        b = ri(11, 69);
      } while ((a % 10) + (b % 10) >= 10 || a + b >= 100 || a % 10 === 0 || b % 10 === 0);
    } else if (lv === 2) {
      do {
        a = ri(15, 89);
        b = ri(15, 89);
      } while ((a % 10) + (b % 10) < 10);
    } else {
      do {
        a = ri(125, 789);
        b = ri(36, 489);
      } while ((a % 10) + (b % 10) < 10 && (Math.floor(a / 10) % 10) + (Math.floor(b / 10) % 10) < 10);
    }
    const s = a + b;
    return { q: `${fmt(a)} + ${fmt(b)}`, expr: true, a: s, steps: addSteps(a, b), wrong: [s + 10, s - 10, s + 1, s - 1] };
  },
};

const sub = {
  id: 'sub',
  title: 'Subtrahieren',
  sym: '−',
  desc: 'Abziehen und Ergänzen',
  card: [
    { p: 'Abziehen funktioniert wie Addieren: erst die Zehner weg, dann die Einer.' },
    { ex: '72 − 38', steps: ['72 − 30 = 42', '42 − 8 = 34'] },
    { tip: '**Ergänzen** statt abziehen: Bei 100 − 37 zählst du hoch: 37 → 40 (+3) → 100 (+60). Ergebnis: 63. So zählen Kassierer das Wechselgeld.' },
    { p: 'Liegt die abzuziehende Zahl knapp unter einem Zehner, runde: 72 − 38 = 72 − 40 + 2 = 34.' },
  ],
  gen(lv) {
    let a, b;
    if (lv === 1) {
      do {
        a = ri(35, 99);
        b = ri(11, a - 10);
      } while (a % 10 < b % 10 || b % 10 === 0);
    } else if (lv === 2) {
      do {
        a = ri(41, 99);
        b = ri(12, a - 6);
      } while (a % 10 >= b % 10);
    } else {
      const kind = pick(['h', 't', 'x']);
      if (kind === 'h') {
        b = ri(11, 89);
        if (b % 10 === 0) b += 3;
        return { q: `100 − ${b}`, expr: true, a: 100 - b, steps: ergSteps(b, 100), wrong: [110 - b, 90 - b, 101 - b] };
      }
      if (kind === 't') {
        b = ri(101, 899);
        if (b % 10 === 0) b += 7;
        return { q: `${fmt(1000)} − ${fmt(b)}`, expr: true, a: 1000 - b, steps: ergSteps(b, 1000), wrong: [1100 - b, 990 - b, 1010 - b] };
      }
      do {
        a = ri(210, 980);
        b = ri(45, a - 60);
      } while (a % 10 >= b % 10 || b % 10 === 0);
    }
    const d = a - b;
    return { q: `${fmt(a)} − ${fmt(b)}`, expr: true, a: d, steps: subSteps(a, b), wrong: [d + 10, d > 10 ? d - 10 : d + 20, d + 2, d - 2] };
  },
};

const mul = {
  id: 'mul',
  title: 'Multiplizieren',
  sym: '×',
  desc: 'Einmaleins, Nullen, Zerlegen',
  card: [
    { p: 'Das kleine Einmaleins ist dein Werkzeugkasten – je sicherer es sitzt, desto schneller rechnest du alles andere.' },
    { p: 'Eine ganze Zahl mit 10, 100 oder 1.000 malnehmen heißt: **Nullen anhängen**.' },
    { ex: '6 · 300', steps: ['6 · 3 = 18', 'Zwei Nullen anhängen: 1.800'] },
    { ex: '7 · 34', steps: ['7 · 30 = 210', '7 · 4 = 28', '210 + 28 = 238'] },
    { tip: 'Bei Zahlen mit 9 rechnest du einfacher mit 10: 9 · 7 = 70 − 7 = 63.' },
  ],
  gen(lv) {
    if (lv === 1) {
      const a = ri(3, 9);
      const b = ri(2, 9);
      const r = a * b;
      let steps;
      if (a === 9 || b === 9) {
        const o = a === 9 ? b : a;
        steps = [`${o} · 10 = ${o * 10}`, `${o * 10} − ${o} = ${r}`];
      } else if (a === 5 || b === 5) {
        const o = a === 5 ? b : a;
        steps = [`${o} · 10 = ${o * 10}`, `${o * 10} : 2 = ${r}`];
      } else steps = [`${a} · ${b} = ${r}`, 'Kleines Einmaleins – am besten auswendig lernen.'];
      return { q: `${a} · ${b}`, expr: true, a: r, steps, wrong: [r + a, r - a, r + b, r + 1] };
    }
    if (lv === 2) {
      if (chance(0.6)) {
        const a = ri(2, 9);
        const b = ri(2, 9);
        const z = pick([1, 1, 2]);
        const bb = b * 10 ** z;
        const r = a * bb;
        return {
          q: `${a} · ${fmt(bb)}`,
          expr: true,
          a: r,
          steps: [`${a} · ${b} = ${a * b}`, `${z === 1 ? 'Eine Null' : 'Zwei Nullen'} anhängen: ${fmt(r)}`],
          wrong: [r * 10, r / 10, r + bb],
        };
      }
      const n = ri(12, 99);
      const m = pick([10, 100, 1000]);
      const z = Math.round(Math.log10(m));
      const r = n * m;
      return {
        q: `${n} · ${fmt(m)}`,
        expr: true,
        a: r,
        steps: [`· ${fmt(m)} → ${z === 1 ? 'eine Null' : z === 2 ? 'zwei Nullen' : 'drei Nullen'} anhängen`, `${n} · ${fmt(m)} = ${fmt(r)}`],
        wrong: [r * 10, r / 10, n * m * 100],
      };
    }
    const a = ri(3, 9);
    let b = ri(12, 98);
    if (b % 10 === 0) b += 3;
    const t = b - (b % 10);
    const u = b % 10;
    const r = a * b;
    return {
      q: `${a} · ${b}`,
      expr: true,
      a: r,
      steps: [`${a} · ${t} = ${a * t}`, `${a} · ${u} = ${a * u}`, `${a * t} + ${a * u} = ${r}`],
      wrong: [r + 10, r - 10, a * t + u, r + a],
    };
  },
};

const div = {
  id: 'div',
  title: 'Dividieren',
  sym: '÷',
  desc: 'Teilen und Zerlegen',
  card: [
    { p: 'Teilen ist Malnehmen rückwärts: 56 : 7 = 8, weil 7 · 8 = 56.' },
    { ex: '84 : 6', steps: ['84 = 60 + 24', '60 : 6 = 10', '24 : 6 = 4', '10 + 4 = 14'] },
    { p: 'Durch 10, 100 oder 1.000 teilen heißt: **Nullen streichen**. 4.500 : 100 = 45.' },
    { tip: 'Durch 5 teilen = verdoppeln und durch 10 teilen: 340 : 5 = 680 : 10 = 68.' },
    { tip: 'Durch 4 teilen = zweimal halbieren: 96 : 4 → 48 → 24.' },
  ],
  gen(lv) {
    if (lv === 1) {
      const a = ri(2, 9);
      const b = ri(2, 9);
      const c = a * b;
      return { q: `${c} : ${a}`, expr: true, a: b, steps: [`${a} · ${b} = ${c}`, `also ${c} : ${a} = ${b}`], wrong: [b + 1, b - 1, a === b ? b + 2 : a] };
    }
    if (lv === 2) {
      if (chance(0.7)) {
        const d = ri(3, 8);
        const q = ri(11, Math.floor(99 / d));
        const c = d * q;
        return { q: `${c} : ${d}`, expr: true, a: q, steps: divSteps(c, d), wrong: [q + 1, q - 1, q + 10] };
      }
      const r = ri(12, 95);
      const m = pick([10, 100]);
      const c = r * m;
      return { q: `${fmt(c)} : ${m}`, expr: true, a: r, steps: divSteps(c, m), wrong: [r * 10, r / 10, c / 1000] };
    }
    const kind = pick(['x', 'x', '5', '25']);
    if (kind === '5') {
      const q = ri(21, 99);
      const c = q * 5;
      return { q: `${fmt(c)} : 5`, expr: true, a: q, steps: divSteps(c, 5), wrong: [q * 2, q + 10, q - 1] };
    }
    if (kind === '25') {
      const q = ri(5, 39);
      const c = q * 25;
      return { q: `${fmt(c)} : 25`, expr: true, a: q, steps: divSteps(c, 25), wrong: [q * 2, q + 4, q - 1] };
    }
    let d, q, c;
    do {
      d = ri(3, 9);
      q = ri(21, 99);
      c = d * q;
    } while (c < 120 || c > 999);
    return { q: `${fmt(c)} : ${d}`, expr: true, a: q, steps: divSteps(c, d), wrong: [q + 1, q - 1, q + 10] };
  },
};

export default {
  id: 'u1',
  title: 'Grundlagen',
  desc: 'Plus, minus, mal, geteilt – das Fundament für alles Weitere.',
  color: '#1240e0',
  skills: [add, sub, mul, div],
};

