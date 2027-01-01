/* Erzeugt und prüft js/levels.js.
   node tools/build-levels.js           Level bauen (deterministisch) und schreiben
   node tools/build-levels.js --check   nur die vorhandene Datei prüfen
   node tools/build-levels.js --layout  schnelle Geometrieprüfung der Figuren ohne Bots (schreibt nichts) */
const fs = require('fs'), path = require('path');
const Core = require('../js/core.js');
const OUT = path.join(__dirname, '../js/levels.js');
const { TYPES, LOT, COLORS } = Core;
const CX = (LOT.x0 + LOT.x1) / 2, CY = (LOT.y0 + LOT.y1) / 2;

function rng(seed) { // mulberry32
  return () => { seed |= 0; seed = seed + 0x6D2B79F5 | 0; let t = Math.imul(seed ^ seed >>> 15, 1 | seed);
    t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
}
const pick = (r, a) => a[Math.floor(r() * a.length)];
const shuffled = (r, a) => { a = a.slice(); for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(r() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; };
const norm = a => ((Math.round(a) % 360) + 360) % 360;

/* ---------- Figuren: Koordinaten relativ zur Platzmitte (Platz: +-262 x +-242) ---------- */
const T = { c: 'car', v: 'van', b: 'bus' };
const P = (t, x, y, a) => ({ t: T[t], x, y, a });
const mir = list => list.flatMap(v => [v, { ...v, x: -v.x, a: -v.a }]);             // rechts -> links spiegeln
const M = (t, x, y, a) => mir([P(t, x, y, a)]);
const M4 = (t, x, y, a) => [...M(t, x, y, a), ...M(t, x, -y, 180 - a)];             // zusätzlich oben/unten
const polar = (r, deg) => [r * Math.sin(Core.rad(deg)), -r * Math.cos(Core.rad(deg))];
const ellipse = (rx, ry, ox = 0, oy = 0) => Array.from({ length: 240 }, (_, i) => {
  const t = 2 * Math.PI * i / 240; return [ox + rx * Math.sin(t), oy - ry * Math.cos(t)]; });
// n Fahrzeuge speichenartig auf einer Ellipse, Nase nach aussen
const spokes = (t, n, rx, ry = rx, off = 0) => Array.from({ length: n }, (_, i) => {
  const [x, y] = polar(1, off + 360 * i / n);
  return P(t, x * rx, y * ry, Math.atan2(x * rx, -y * ry) * 180 / Math.PI); });
// Fahrzeuge mit gleichen Lücken entlang einer Linie, spec z.B. 'bcb'.
// Grossbuchstabe = Fahrzeug steht quer, Nase nach aussen (öffnet geschlossene Ringe, die sich sonst selbst blockieren).
// Geschlossen: erstes Fahrzeug mittig auf dem ersten Punkt, mit half stattdessen eine halbe Lücke daneben.
function along(pts, spec, { closed = true, half = false } = {}) {
  const p = closed ? [...pts, pts[0]] : pts, acc = [0];
  for (let i = 1; i < p.length; i++) acc.push(acc[i - 1] + Math.hypot(p[i][0] - p[i - 1][0], p[i][1] - p[i - 1][1]));
  const total = acc[acc.length - 1], S = [...spec], quer = c => c < 'a', L = S.map(c => quer(c) ? TYPES[T[c.toLowerCase()]].w : TYPES[T[c]].l), sum = L.reduce((a, b) => a + b, 0);
  const gap = (total - sum) / (closed ? L.length : L.length - 1);
  const at = s => { s = closed ? (s + total) % total : Math.max(0, Math.min(total, s));
    let i = 1; while (i < p.length - 1 && acc[i] < s) i++;
    const f = (s - acc[i - 1]) / (acc[i] - acc[i - 1]); return [0, 1].map(k => p[i - 1][k] + f * (p[i][k] - p[i - 1][k])); };
  let s = !closed ? 0 : half ? gap / 2 : -L[0] / 2;
  return L.map((l, i) => { const a = at(s), m = at(s + l / 2), b = at(s + l); s += l + gap;
    return P(S[i].toLowerCase(), m[0], m[1], Math.atan2(b[0] - a[0], a[1] - b[1]) * 180 / Math.PI - (quer(S[i]) ? 90 : 0)); });
}
const heart = (s, oy) => Array.from({ length: 240 }, (_, i) => { const t = 2 * Math.PI * i / 240;
  return [s * 16 * Math.sin(t) ** 3, oy - s * (13 * Math.cos(t) - 5 * Math.cos(2 * t) - 2 * Math.cos(3 * t) - Math.cos(4 * t))]; });
const spiral = (r0, r1, turns, start) => Array.from({ length: 400 }, (_, i) => { const f = i / 399;
  const [x, y] = polar(r0 + (r1 - r0) * f, start + 360 * turns * f); return [x * 1.08, y]; });
const turn4 = list => [0, 1, 2, 3].flatMap(k => list.map(v => { const [s, c] = [[0, 1], [1, 0], [0, -1], [-1, 0]][k];
  return { ...v, x: v.x * c - v.y * s, y: v.x * s + v.y * c, a: v.a + 90 * k }; }));
const spin = (list, n, oy) => Array.from({ length: n }, (_, k) => list.map(v => { // n-fach um (0, oy) drehen
  const q = Core.rad(360 * k / n), c = Math.cos(q), s = Math.sin(q); return { ...v, x: v.x * c - v.y * s, y: v.x * s + v.y * c + oy, a: v.a + 360 * k / n }; })).flat();
const line = (x0, y0, x1, y1, spec) => along([[x0, y0], [x1, y1]], spec, { closed: false });
const eyeY = x => 125 * Math.cos(Math.PI * x / 500);

/* Je Level: make = Figur, colors = Farbenzahl, k = so viele Fahrzeuge bedient die Musterlösung gleichzeitig (über 4 puffert der Kreisel),
   seg = Blocklänge der Warteschlangen, free = erlaubter Anteil anfangs freier Fahrzeuge,
   rnd / bot = angestrebte Gewinnquote von Zufalls- und überlegtem Bot,
   sym = Farb- und Pfeilsymmetrie: m gespiegelt, r2/r4 drehsymmetrisch, run = Nachbarn paarweise */
const DEFS = [
  { name: 'Hallo!', colors: 2, k: 1, seg: [5, 8], free: [.8, 1], rnd: 1, bot: 1, sym: 'm',
    make: () => [...M('c', 95, -125, 0), ...M('v', 150, 80, 50), P('b', 0, 150, 90)] },
  { name: 'Windrad', colors: 3, k: 2, seg: [4, 8], free: [.3, .7], rnd: .95, bot: 1, sym: 'r2',
    make: () => turn4([P('v', -32, -85, 0), P('b', 20, -180, 90)]) },
  { name: 'Raute', colors: 4, k: 2, seg: [4, 8], free: [.25, .5], rnd: .85, bot: 1, sym: 'm',
    make: () => [...along([[0, -212], [236, 0], [0, 212], [-236, 0]], 'vbbvbbvbbvbb'), ...M4('c', 45, 45, 0)] },
  { name: 'Pfeil nach oben', colors: 4, k: 2, seg: [4, 8], free: [.25, .5], rnd: .8, bot: 1, sym: 'm',
    make: () => [...M('b', 62, -165, -45), ...M('b', 150, -77, -45), ...M('v', 62, -85, -45), ...M('v', 130, -17, -45),
      ...M('v', 25, 30, 0), ...M('v', 25, 112, 0), ...M('v', 25, 194, 0), ...M('b', 200, 130, 0)] },
  { name: 'Herz', colors: 5, k: 2, seg: [4, 7], free: [.25, .5], rnd: .7, bot: 1, sym: 'm',
    make: () => [...along(heart(14, -42).slice(21, 220), 'cbvCvbVbvCvbc', { closed: false }), ...M('v', 75, -70, 0), P('c', 0, 10, 0)] },
  { name: 'Doppelring', colors: 5, k: 3, seg: [3, 7], free: [.15, .5], rnd: 0.6, bot: 1, sym: 'r2',
    make: () => [...along(ellipse(232, 210), 'bbCbbCbbCbbC'), ...along(ellipse(122, 108), 'cCcCcCcC'), P('b', 0, 0, 0)] },
  { name: 'Stern', colors: 6, k: 3, seg: [3, 7], free: [.2, .5], rnd: 0.5, bot: 1, sym: 'm',
    make: () => [...spin([P('c', 0, -224, 0), ...M('v', 50, -152, -26), P('v', 0, -75, 0)], 5, 22),
      ...M('v', 165, -185, -60), ...M('c', 220, 85, 0), P('v', 0, 205, 90)] },
  { name: 'Parkhaus', colors: 6, k: 4, seg: [3, 7], free: [.2, .5], rnd: 0.42, bot: 0.98, sym: 'm',
    make: () => [...M4('b', 228, -180, 0), ...M4('b', 180, -180, 0), ...M4('b', 132, -180, 0), ...M4('v', 45, -208, 90),
      ...M4('b', 185, -50, 90), ...M4('v', 30, -50, 0)] },
  { name: 'Sanduhr', colors: 7, k: 4, seg: [3, 7], free: [.2, .5], rnd: 0.36, bot: 0.97, sym: 'm',
    make: () => [...[-218, 218].flatMap(y => [P('b', 0, y, 90), ...M('b', 112, y, 90)]),
      ...mir(line(165, -175, 32, -15, 'bb')), ...mir(line(32, 15, 165, 175, 'bb')),
      ...M('c', 30, -150, 180), ...M('c', 30, 165, 0), ...M('c', 75, 165, 0), P('c', 0, 85, 0), ...M4('v', 222, -60, 0)] },
  { name: 'Schmetterling', colors: 7, k: 4, seg: [3, 6], free: [.2, .5], rnd: 0.3, bot: 0.96, sym: 'm',
    make: () => [...mir([...along(ellipse(80, 88, 145, -118), 'bvCbvC'), P('v', 145, -115, 0),
      ...along(ellipse(76, 68, 130, 135), 'vvCvvC')]), P('b', 0, -70, 0), P('b', 0, 50, 0)] },
  { name: 'Blume', colors: 7, k: 4, seg: [3, 6], free: [.2, .5], rnd: 0.25, bot: 0.95, sym: 'm',
    make: () => [...along(ellipse(62, 62), 'cccc', { half: true }),
      ...[0, 60, 120, 180, 240, 300].flatMap(d => [-22, 22].map(o => { const [x, y] = polar(150, d), [u, w] = polar(o, d + 90); return P('b', x + u, y + w, d); })
        .concat([(([x, y]) => P('v', x, y, d + 90))(polar(220, d))])), ...M4('c', 235, -205, 0)] },
  { name: 'Schnecke', colors: 7, k: 6, seg: [3, 6], free: [.15, .5], rnd: 0.2, bot: 0.93, sym: 'run',
    make: () => along(spiral(48, 207, 2.5, 180), 'cccccvvvcvvbvbCbvCbvCbC', { closed: false }) },
  { name: 'Krone', colors: 8, k: 6, seg: [3, 6], free: [.15, .45], rnd: 0.12, bot: 0.88, sym: 'm',
    make: () => [...M('b', 54, 220, 90), ...M('b', 162, 220, 90), ...M('b', 54, 172, 90), ...M('b', 162, 172, 90),
      ...mir(line(32, -200, 100, -5, 'bb')), ...mir(line(136, -5, 200, -165, 'vv')), ...mir(line(238, -130, 238, 120, 'bb')),
      P('c', 0, -70, 0), ...M('v', 24, 10, 0), ...M('v', 50, 110, 90), ...M('v', 140, 110, 90), ...M('c', 180, 40, 0)] },
  { name: 'Schneeflocke', colors: 8, k: 7, seg: [3, 6], free: [.15, .45], rnd: 0.1, bot: 0.85, sym: 'm',
    make: () => [...spokes('c', 6, 67), ...spokes('b', 6, 148), ...spokes('b', 6, 155, 155, 30),
      ...[0, 60, 120, 180, 240, 300].flatMap(d => [-15, 15].map(o => { const [x, y] = polar(212, d + o); return P('c', x, y, d + o * 3); }))] },
  { name: 'Tannenbaum', colors: 8, k: 7, seg: [3, 6], free: [.15, .45], rnd: 0.08, bot: 0.8, sym: 'm',
    make: () => [P('c', 0, -211, 0), ...M('b', 53, -134, -55), ...M('b', 53, -76, -55), ...M('v', 124, -26, -55),
      ...M('b', 53, -18, -55), ...M('b', 133, 38, -55), ...M('b', 53, 40, -55), ...M('b', 133, 96, -55), ...M('v', 204, 146, -55),
      ...M('v', 24, 110, 0), ...M('v', 24, 190, 0), ...M('b', 110, 205, 90), ...M('b', 212, 205, 90),
      ...M('c', 110, -205, 60), ...M('c', 205, -195, 20), ...M('c', 165, -125, 60), ...M('v', 230, -95, 0), ...M('c', 225, 20, 0)] },
  { name: 'Auge', colors: 8, k: 9, seg: [3, 6], free: [.15, .5], rnd: 0.07, bot: 0.78, sym: 'm',
    make: () => [...[1, -1].flatMap(s => [-180, -100, 0, 100, 180].map(x => P(Math.abs(x) > 150 ? 'v' : 'b', x * .97, -s * (eyeY(x) + (Math.abs(x) > 150 ? 8 : 0)), 90 + s * x * .2))),
      ...along(ellipse(74, 76), 'cCccCc', { half: true }), P('v', 0, 0, 0), ...M('c', 226, 0, 90),
      ...[1, -1].flatMap(s => [0, 70, 140, 210].flatMap(x => { const v = P('v', x * 1.02, -s * (eyeY(x) + (x < 200 ? 73 : 92)), s > 0 ? x * .2 : 180 - x * .2); return x ? mir([v]) : [v]; }))] },
  { name: 'Labyrinth', colors: 9, k: 5, seg: [3, 5], free: [.15, .4], rnd: 0.03, bot: 0.72, sym: 'm',
    make: () => [...M4('b', 52, -222, 90), ...M4('b', 158, -222, 90), ...M4('b', 242, -154, 0), ...M4('b', 242, -52, 0),
      ...M4('b', 52, -168, 90), ...M4('v', 145, -168, 90), ...M4('v', 190, -100, 0), ...M('v', 190, 0, 0),
      ...M4('v', 45, -112, 90), ...M('b', 125, 0, 0), ...M('v', 30, 0, 0)] },
  { name: 'Sonne', colors: 9, k: 9, seg: [3, 5], free: [.15, .4], rnd: 0.04, bot: 0.68, sym: 'm',
    make: () => [...along(ellipse(94, 90), 'cCcCcCcC'), ...M('v', 24, 0, 0), ...spokes('b', 10, 210, 194),
      ...spokes('c', 10, 187, 167, 18), ...along(ellipse(240, 223), 'cccccccccc', { half: true })] },
  { name: 'Vier Kreisel', colors: 9, k: 8, seg: [3, 5], free: [.15, .4], rnd: 0.03, bot: 0.64, sym: 'r2',
    make: () => [...[[1, -1], [1, 1], [-1, 1], [-1, -1]].flatMap(([x, y]) => [...along(ellipse(82, 82, x * 138, y * 126), 'bvCbvC').map(v => x * y > 0 ? v : ({ ...v, a: v.a + 180 })),
      P('v', x * 138, y * 126, 0)]), ...M('c', 24, 0, 0), P('v', 0, -205, 0), P('v', 0, 205, 180), ...M('c', 225, 0, 90)] },
  { name: 'Großes Finale', colors: 9, k: 6, seg: [3, 5], free: [.15, .4], rnd: 0.02, bot: 0.6, sym: 'm',
    make: () => [...along(ellipse(232, 211), 'bvvCbvvCbvvCbvvC'), ...spokes('c', 12, 155, 134, 15),
      ...M('b', 22, 0, 0), ...M4('v', 64, -36, 0), ...M4('c', 226, -206, 45)] },
];

/* ---------- Geometrie ---------- */
const same = (a, b) => Math.hypot(a.x - b.x, a.y - b.y) < 4;
function units(vs, sym) { // Gruppen symmetrischer Fahrzeuge (Indizes)
  const maps = { m: [v => ({ x: -v.x, y: v.y })], r2: [v => ({ x: -v.x, y: -v.y })], run: [] }[sym];
  const seen = new Set(), out = [];
  vs.forEach((v, i) => { if (seen.has(i)) return; const u = [i]; seen.add(i);
    for (const f of maps) { const q = f(v), j = vs.findIndex((o, j) => !seen.has(j) && o.t === v.t && same(o, q)); if (j >= 0) { u.push(j); seen.add(j); } }
    if (sym === 'run' && i + 1 < vs.length) { u.push(i + 1); seen.add(i + 1); }
    out.push(u); });
  return out;
}
const inside = v => { const d = Core.dir(v.a), t = TYPES[v.t], X = Math.abs(d.x) * t.l / 2 + Math.abs(d.y) * t.w / 2, Y = Math.abs(d.y) * t.l / 2 + Math.abs(d.x) * t.w / 2;
  return v.x - X >= LOT.x0 && v.x + X <= LOT.x1 && v.y - Y >= LOT.y0 && v.y + Y <= LOT.y1; };
// blocks[i] = alle Fahrzeuge, die i im Weg stehen
const blockers = vs => vs.map(v => vs.flatMap((o, j) => o !== v && Core.blocker(v, [o]) ? [j] : []));
function removable(bl) {
  const left = new Set(bl.keys()); let n;
  do { n = left.size; for (const i of left) if (!bl[i].some(j => left.has(j))) left.delete(i); } while (left.size && left.size < n);
  return left.size === 0;
}
function geometry(vs) {
  const err = [];
  vs.forEach((v, i) => { if (!inside(v)) err.push(`#${i} ${v.t} (${Math.round(v.x - CX)},${Math.round(v.y - CY)}) ragt aus dem Platz`);
    for (let j = 0; j < i; j++) if (Core.overlap(v, vs[j], 3)) err.push(`#${i} ${v.t} (${Math.round(v.x - CX)},${Math.round(v.y - CY)}) überlappt #${j} ${vs[j].t} (${Math.round(vs[j].x - CX)},${Math.round(vs[j].y - CY)})`); });
  return err;
}
// Figur bauen und möglichst wenige Pfeile umdrehen, bis alles ausfahren kann und der Anteil freier Fahrzeuge passt
function layout(def, r) {
  const vs = def.make().map(v => ({ ...v, x: Math.round(v.x), y: Math.round(v.y), a: norm(v.a) }));
  const us = units(vs, def.sym);
  if (def.sym === 'm') for (const [i, j] of us) if (j !== undefined) vs[j].a = norm(-vs[i].a);
  for (const v of vs) { v.x += CX; v.y += CY; }
  const errors = geometry(vs); if (errors.length) return { vs, us, errors };
  const flipped = f => vs.map((v, i) => f.has(i) ? { ...v, a: norm(v.a + 180) } : v);
  const fwd = blockers(vs), rev = blockers(vs.map(v => ({ ...v, a: norm(v.a + 180) })));
  for (let n = 0; n <= us.length; n++) for (let t = 0; t < (n ? 400 : 1); t++) {
    const f = new Set(shuffled(r, us).slice(0, n).flat()), bl = vs.map((_, i) => (f.has(i) ? rev : fwd)[i]);
    const free = bl.filter(b => !b.length).length / vs.length;
    if (free >= def.free[0] && free <= def.free[1] && removable(bl)) return { vs: flipped(f), us, errors, flips: n };
  }
  return { vs, us, errors: ['keine passende Pfeilrichtung gefunden'] };
}

/* ---------- Farben und Warteschlangen ---------- */
const rowsOf = v => TYPES[v.t].seats / 4;
function paint(vs, us, n, r) { // symmetrische Gruppen gleichfarbig, Farben etwa gleich stark
  const cols = COLORS.slice(0, n), load = Object.fromEntries(cols.map(c => [c, 0])), out = vs.map(v => ({ ...v }));
  shuffled(r, us).forEach((u, i) => {
    const order = shuffled(r, cols).sort((a, b) => load[a] - load[b]), c = i < n ? order[0] : pick(r, order.slice(0, 2));
    u.forEach(j => { out[j].c = c; load[c] += rowsOf(vs[j]); }); });
  return out.map(({ t, c, x, y, a }) => ({ t, c, x, y, a }));
}
const pack = list => list.reduce((q, c) => { const l = q[q.length - 1]; if (l && l[0] === c) l[1]++; else q.push([c, 1]); return q; }, []);
function queues(vs, def, r) { // Musterlösung mit k Plätzen vorspielen und ihre Farbfolge aufschreiben
  const bl = blockers(vs), lot = new Set(vs.keys()), active = [], seq = [];
  while (lot.size || active.length) {
    while (active.length < def.k && lot.size) { const f = [...lot].filter(i => !bl[i].some(j => lot.has(j)));
      const i = pick(r, f); lot.delete(i); active.push({ c: vs[i].c, n: rowsOf(vs[i]) }); }
    const a = pick(r, active); let n = Math.min(a.n, def.seg[0] + Math.floor(r() * (def.seg[1] - def.seg[0] + 1)));
    if (a.n - n < 2) n = a.n;
    for (let i = 0; i < n; i++) seq.push(a.c);
    a.n -= n; if (!a.n) active.splice(active.indexOf(a), 1);
  }
  // Der Kreisel füllt sich zuerst je zur Hälfte von rechts und links, danach kommt links, am Ende rechts.
  const h = Math.min(16, seq.length >> 1), cut = Math.max(2 * h, Math.round(seq.length * .55) + h);
  return { left: pack(seq.slice(h, cut)), right: pack([...seq.slice(0, h), ...seq.slice(cut)]) };
}

/* ---------- Bots auf der echten Spiellogik ---------- */
function play(level, smart, r, { dt = Core.STEP / 2, bl = blockers(level.vehicles), log = null } = {}) {
  const g = new Core.Game(level), lot = i => g.vehicles[i].state === 'lot';
  const free = () => g.vehicles.filter(v => lot(v.id) && !bl[v.id].some(lot));
  let next = .6;
  while (g.status === 'play' && g.time < 400) {
    g.update(dt); g.events.length = 0;
    if (g.status !== 'play' || g.time < next || !g.freeSlot()) continue;
    next = g.time + .5;
    const fs = free(); if (!fs.length) continue;
    const v = smart ? think(g, fs, bl, lot, r) : pick(r, fs);
    if (v) { if (log) log.push([v.id, g.time]); if (g.tap(v) !== 'go') throw new Error('Bot tippt blockiertes Fahrzeug'); }
  }
  return { won: g.status === 'won', time: g.time, status: g.status };
}
// Überlegter Bot: zählt Leute im Kreisel + sichtbare Schlangen, zieht passende Fahrzeuge oder räumt ihnen den Weg
function think(g, fs, bl, lot, r) {
  const near = {}, far = {}, add = (o, c, n = 1) => { o[c] = (o[c] || 0) + n; };
  g.loop.forEach(c => c && add(near, c));
  g.left.slice(0, 14).forEach(c => add(far, c)); g.right.slice(0, g.left.length ? 4 : 14).forEach(c => add(far, c));
  let idle = true;
  for (const s of g.slots) if (s.v) { const need = (s.v.cap - s.v.load) / 4; if (near[s.v.c] > 0) idle = false; add(near, s.v.c, -need); }
  for (const c in near) if (near[c] < 0) { add(far, c, near[c]); near[c] = 0; }
  const fit = v => { const n = v.cap / 4, a = Math.min(n, near[v.c] || 0), b = Math.min(n - a, Math.max(0, far[v.c] || 0)); return (a + .55 * b) / n; };
  const slots = g.slots.filter(s => s.open && !s.vip && !s.v).length;
  let best = null, score = -1;
  for (const v of fs) {
    let opens = 0;
    for (const o of g.vehicles) if (lot(o.id) && bl[o.id].includes(v.id)) opens = Math.max(opens, fit(o) / bl[o.id].filter(lot).length);
    const s = fit(v) + .35 * opens + .15 * r(); if (s > score) { score = s; best = v; }
  }
  return idle || score >= [0, 1, .8, .6, .4][slots] ? best : null;
}
function rate(level, smart, runs, seed) {
  const bl = blockers(level.vehicles); let won = 0, time = 0, max = 0;
  for (let i = 0; i < runs; i++) { const p = play(level, smart, rng(seed + i * 7919), { bl }); if (p.won) { won++; time += p.time; max = Math.max(max, p.time); } }
  return { win: won / runs, time: won ? time / won : 0, max };
}

/* ---------- Bauen und Prüfen ---------- */
function build(def, i) {
  const r = rng(1000 + i), L = layout(def, r);
  if (L.errors.length) throw new Error(`${def.name}: ${L.errors.join('; ')}`);
  let best = null;
  for (let t = 0; t < TRIES; t++) {
    const vehicles = paint(L.vs, L.us, def.colors, r), level = { name: def.name, vehicles, ...queues(vehicles, def, r) };
    const a = rate(level, true, 24, 5), b = rate(level, false, 40, 9), off = Math.abs(a.win - def.bot) + 2 * Math.abs(b.win - def.rnd);
    if (a.win && (!best || off < best.off)) best = { off, level };
    if (best && best.off < .05) break;
  }
  if (!best) throw new Error(`${def.name}: kein lösbarer Aufbau gefunden`);
  return best.level;
}
const TRIES = 300;
function check(levels) {
  let ok = levels.length === 20; const limits = i => i < 1 ? [4, 5, 2] : i < 2 ? [7, 9, 3] : i < 5 ? [10, 16, 5] : i < 12 ? [18, 28, 7] : [28, 40, 9];
  console.log('Nr Name              Fzg Farben  frei  Zufall  Bot   Zeit (max)');
  levels.forEach((l, i) => {
    const err = geometry(l.vehicles), bl = blockers(l.vehicles), need = {}, have = {};
    l.vehicles.forEach(v => need[v.c] = (need[v.c] || 0) + rowsOf(v));
    [...l.left, ...l.right].forEach(([c, n]) => have[c] = (have[c] || 0) + n);
    const cols = Object.keys(need), free = bl.filter(b => !b.length).length / bl.length, [lo, hi, cm] = limits(i);
    for (const c of new Set([...cols, ...Object.keys(have)])) if (need[c] !== have[c] || !COLORS.includes(c)) err.push(`Farbe ${c}: ${have[c]} Reihen statt ${need[c]}`);
    if (!l.left.length || !l.right.length) err.push('leere Schlange');
    if (!removable(bl)) err.push('Fahrzeuge blockieren sich endgültig');
    if (l.vehicles.length < lo || l.vehicles.length > hi || cols.length > cm) err.push('Umfang passt nicht zur Stufe');
    if (i > 1 && free > .5) err.push('zu viele freie Fahrzeuge');
    const a = rate(l, true, 200, 31), b = rate(l, false, 200, 77);
    if (a.win < (i < 5 ? .9 : .15)) err.push('Bot gewinnt zu selten');
    if (i === 0 && b.win < 1) err.push('Level 1 ist verlierbar');
    if (a.max > 240) err.push('dauert zu lange');
    let proof = false; for (let s = 0; s < 60 && !proof; s++) proof = play(l, true, rng(500 + s), { dt: 1 / 60, bl }).won; // Beweis in Spielgeschwindigkeit
    if (!proof) err.push('bei 60 Bildern/s nicht gelöst');
    const pc = x => String(Math.round(x * 100)).padStart(4) + '%';
    console.log(`${String(i + 1).padStart(2)} ${l.name.padEnd(18)}${String(l.vehicles.length).padStart(3)}${String(cols.length).padStart(5)}  ${pc(free)}  ${pc(b.win)} ${pc(a.win)}  ${a.time.toFixed(0)}s (${a.max.toFixed(0)}s)`);
    err.forEach(e => { ok = false; console.log('   FEHLER: ' + e); });
  });
  console.log(ok ? 'Alles in Ordnung.' : 'Es gibt Fehler.'); return ok;
}
function write(levels) {
  const q = s => `'${s}'`, chunk = (a, n) => Array.from({ length: Math.ceil(a.length / n) }, (_, i) => a.slice(i * n, i * n + n));
  const runs = a => chunk(a.map(([c, n]) => `[${q(c)}, ${n}]`), 10).map(l => l.join(', ')).join(',\n      ');
  fs.writeFileSync(OUT, `/* Erzeugt von tools/build-levels.js - dort ändern und neu bauen.
   Fahrzeug: t Typ, c Farbe, x/y Mitte, a Fahrtrichtung in Grad (0 = oben, im Uhrzeigersinn).
   left/right: Warteschlangen als [Farbe, Reihen], erster Eintrag steht vorne. */
const LEVELS = [
${levels.map((l, i) => `  { // ${i + 1}
    name: ${q(l.name)},
    vehicles: [
${chunk(l.vehicles, 3).map(c => '      ' + c.map(v => `{ t: ${q(v.t)}, c: ${q(v.c)}, x: ${v.x}, y: ${v.y}, a: ${v.a} },`).join(' ')).join('\n')}
    ],
    left: [${runs(l.left)}],
    right: [${runs(l.right)}],
  },`).join('\n')}
];
` + `if (typeof module!=='undefined'&&module.exports) module.exports=LEVELS; else window.LEVELS=LEVELS;\n`);
}

if (process.argv.includes('--layout')) {
  const out = DEFS.map((d, i) => { const L = layout(d, rng(1000 + i)), n = L.vs.length, r = rng(i);
    console.log(i + 1, d.name, n, 'Flips', L.flips, 'frei', (blockers(L.vs).filter(b => !b.length).length / n).toFixed(2), L.errors.join('\n    '));
    return { name: d.name, vehicles: paint(L.vs, L.us, d.colors, r), left: [], right: [] }; });
  if (process.env.DUMP) fs.writeFileSync(process.env.DUMP, JSON.stringify(out));
} else {
  if (!process.argv.includes('--check')) write(DEFS.map((d, i) => { const l = build(d, i); console.log('gebaut:', i + 1, d.name); return l; }));
  process.exitCode = check(require(OUT)) ? 0 : 1;
}
