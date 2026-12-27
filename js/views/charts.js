// Diagramme als SVG, wie Swift Charts in der iPhone-App: Balken und Linien, Achse rechts, Antippen zeigt den Wert
import { $, reduced } from '../ui.js';
import { icon } from '../icons.js';
import { haptic } from '../sound.js';
import { esc } from '../util.js';
import { tr } from '../i18n.js';

const r1 = (n) => Math.round(n * 10) / 10;

/** Kleinster passender Endwert einer Achse */
export function niceTop(v, steps) {
  const s = steps.find((x) => x >= v);
  const last = steps[steps.length - 1];
  return s ?? Math.ceil(v / last) * last;
}

/** Achsenbeschriftungen: alle bei wenigen Punkten, sonst etwa fünf, vom neuesten aus gezählt */
function axisIndex(n) {
  if (n <= 7) return Array.from({ length: n }, (_, i) => i);
  const step = Math.ceil(n / 5);
  const out = [];
  for (let i = n - 1; i >= 0; i -= step) out.push(i);
  return out;
}

/** Weiche Linie ohne Überschwinger (monotone Interpolation) durch [x, y] */
function monotone(p) {
  const n = p.length;
  const d = [];
  for (let i = 0; i < n - 1; i++) d.push((p[i + 1][1] - p[i][1]) / (p[i + 1][0] - p[i][0]));
  const m = [d[0]];
  for (let i = 1; i < n - 1; i++) m.push(d[i - 1] * d[i] <= 0 ? 0 : (3 * (p[i + 1][0] - p[i - 1][0])) / ((2 * p[i + 1][0] - p[i][0] - p[i - 1][0]) / d[i - 1] + (p[i + 1][0] + p[i][0] - 2 * p[i - 1][0]) / d[i]));
  m.push(d[n - 2]);
  let s = `M${r1(p[0][0])} ${r1(p[0][1])}`;
  for (let i = 0; i < n - 1; i++) {
    const dx = (p[i + 1][0] - p[i][0]) / 3;
    s += `C${r1(p[i][0] + dx)} ${r1(p[i][1] + m[i] * dx)} ${r1(p[i + 1][0] - dx)} ${r1(p[i + 1][1] - m[i + 1] * dx)} ${r1(p[i + 1][0])} ${r1(p[i + 1][1])}`;
  }
  return s;
}

/**
 * Diagramm als SVG-Text.
 * points: [{ id, label, now, v (null: kein Wert) }] · kind: bar | line · axis: [[wert, text]] · lo/hi: Grenzen
 * sel: gewählte id · side: Achse rechts oder links · goal: [wert, text] gestrichelte Linie · tag: Wert über dem heutigen Balken
 */
export function plot({ width, height, kind, points, axis, lo = 0, hi, sel = null, ratio = 0.6, radius = 4, side = 'right', goal = null, tag = '' }) {
  const gutter = Math.max(...axis.map(([, t]) => t.length)) * 6.2 + 8;
  const x0 = side === 'left' ? gutter : 0;
  const x1 = width - (side === 'right' ? gutter : 0);
  const y0 = tag ? 18 : 6;
  const y1 = height - 20;
  const n = points.length;
  const slot = (x1 - x0) / n;
  const X = (i) => x0 + slot * (i + 0.5);
  const Y = (v) => y1 - ((v - lo) / (hi - lo)) * (y1 - y0);
  const out = axis.map(([v, t]) => `<line class="grid" x1="${r1(x0)}" x2="${r1(x1)}" y1="${r1(Y(v))}" y2="${r1(Y(v))}"/><text x="${side === 'right' ? r1(x1 + 5) : r1(x0 - 5)}" y="${r1(Y(v) + 4)}"${side === 'left' ? ' text-anchor="end"' : ''}>${esc(t)}</text>`);
  if (kind === 'bar') {
    const w = slot * ratio;
    points.forEach((p, i) => {
      if (!p.v) return;
      const top = Y(Math.min(p.v, hi));
      const r = Math.min(radius, w / 2, y1 - top);
      const op = sel ? (p.id === sel ? 1 : 0.3) : p.now ? 1 : 0.45;
      const [a, b] = [r1(X(i) - w / 2), r1(X(i) + w / 2)];
      out.push(`<path class="bar" data-id="${p.id}" style="opacity:${op}" d="M${a} ${y1}V${r1(top + r)}Q${a} ${r1(top)} ${r1(a + r)} ${r1(top)}H${r1(b - r)}Q${b} ${r1(top)} ${b} ${r1(top + r)}V${y1}z"/>`);
    });
    if (goal) out.push(`<line class="goal" x1="${r1(x0)}" x2="${r1(x1)}" y1="${r1(Y(goal[0]))}" y2="${r1(Y(goal[0]))}"/><rect class="tag" rx="3" x="${r1(x0)}" y="${r1(Y(goal[0]) - 17)}" width="${r1(goal[1].length * 6.1 + 5)}" height="15"/><text class="goalt" x="${r1(x0 + 2)}" y="${r1(Y(goal[0]) - 5)}">${esc(goal[1])}</text>`);
    const k = points.findIndex((p) => p.now);
    if (tag && !sel && k >= 0 && points[k].v) out.push(`<text class="val" text-anchor="middle" x="${r1(X(k))}" y="${r1(Y(points[k].v) - 5)}">${esc(tag)}</text>`);
  } else {
    const dots = points.map((p, i) => ({ ...p, x: X(i), y: p.v === null ? 0 : Y(p.v) })).filter((p) => p.v !== null);
    const d = monotone(dots.map((p) => [p.x, p.y]));
    const id = `g${Math.random().toString(36).slice(2, 8)}`;
    out.push(`<defs><linearGradient id="${id}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="var(--pri)" stop-opacity=".22"/><stop offset="1" stop-color="var(--pri)" stop-opacity=".02"/></linearGradient></defs><path fill="url(#${id})" d="${d}V${y1}H${r1(dots[0].x)}z"/><path class="line" d="${d}"/>`);
    const s = dots.find((p) => p.id === sel);
    if (s) out.push(`<line class="rule" x1="${r1(s.x)}" x2="${r1(s.x)}" y1="${y0}" y2="${y1}"/>`);
    for (const p of dots) if (dots.length <= 14 || p === s) out.push(`<circle class="dot" cx="${r1(p.x)}" cy="${r1(p.y)}" r="${p === s ? 6 : 4}"/>`);
  }
  for (const i of axisIndex(n)) {
    const p = points[i];
    const half = p.label.length * 3.3;
    out.push(`<text class="x${p.now ? ' now' : ''}" text-anchor="middle" x="${r1(Math.min(width - half, Math.max(half, X(i))))}" y="${height - 4}">${esc(p.label)}</text>`);
  }
  return { svg: `<svg viewBox="0 0 ${r1(width)} ${height}" height="${height}" aria-hidden="true">${out.join('')}</svg>`, at: (x) => points[Math.min(n - 1, Math.max(0, Math.floor((x - x0) / slot)))]?.id };
}

/** Auswahl durch Antippen: nochmal antippen oder nach 4 s wieder aus */
export function selection(onChange) {
  let timer = 0;
  return {
    id: null,
    pick(id) {
      clearTimeout(timer);
      haptic.selection();
      this.id = this.id === id ? null : id;
      onChange();
      if (this.id !== null) timer = setTimeout(() => this.clear(), 4000);
    },
    clear() {
      clearTimeout(timer);
      if (this.id === null) return;
      this.id = null;
      onChange();
    },
  };
}

/** Karte mit Diagramm, großem Wert und Wertetabelle. make(sel) liefert { value, caption, plot | few, rows, pickable } */
export function chartCard(box, { title, make, height }) {
  let last = null;
  const sel = selection(() => draw());
  box.innerHTML = `<div class="chead"><h2>${title}</h2><div><b></b><span></span></div></div><div class="chart grow" style="height:${height}px"></div>
    <div class="tab"><button class="foldhead" aria-expanded="false">${tr('Als Tabelle anzeigen')}${icon('right', 'right')}</button><div class="fold" inert><ul class="rows"></ul></div></div>`;
  const chart = $('.chart', box);
  function draw() {
    const m = make(sel.id);
    last = m;
    $('.chead b', box).textContent = m.value;
    $('.chead span', box).textContent = m.caption;
    chart.innerHTML = m.few ? `<p class="few">${m.few}</p>` : m.plot.svg;
    $('.tab', box).hidden = !m.rows.length;
    $('.rows', box).innerHTML = m.rows.map(([a, b]) => `<li><span>${esc(a)}</span><b>${esc(b)}</b></li>`).join('');
  }
  chart.addEventListener('click', (e) => {
    if (!last?.plot) return;
    const id = last.plot.at(e.clientX - chart.getBoundingClientRect().left);
    const ok = !last.pickable || last.pickable.includes(id);
    if (ok) sel.pick(id);
    else if (sel.id !== null) sel.pick(sel.id);
  });
  $('.foldhead', box).addEventListener('click', (e) => fold(e.currentTarget));
  return {
    /** Neue Daten; swap: ganzes Diagramm überblenden (anderer Zeitraum) */
    update({ swap = false } = {}) {
      sel.id = null;
      if (swap) {
        chart.classList.remove('grow', 'swap');
        void chart.offsetWidth;
        if (!reduced()) chart.classList.add('swap');
      }
      draw();
    },
  };
}

/** Auf- und zuklappen */
export function fold(head) {
  const on = head.parentElement.classList.toggle('open');
  head.setAttribute('aria-expanded', on);
  head.nextElementSibling.toggleAttribute('inert', !on);
  return on;
}

