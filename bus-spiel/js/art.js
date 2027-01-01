/* Spielgrafik, komplett mit Canvas 2D gezeichnet. window.Art
   Fahrzeuge werden als Schichtmodell (viele dünne Querschnitte übereinander) in Schrägansicht gerendert,
   deshalb sieht man je nach Drehwinkel Front, Heck oder Seite. Alles Bewegliche liegt in Sprite-Caches. */
(function () {
  const TAU = Math.PI * 2;
  const FONT = '"Baloo 2", system-ui, sans-serif';
  const PAL = {
    yellow: { base: '#ffc010', light: '#ffe34f', dark: '#d48500' },
    blue: { base: '#2c86f8', light: '#74bbff', dark: '#1450b8' },
    green: { base: '#25c22c', light: '#7cf066', dark: '#0e7f1e' },
    red: { base: '#ee2431', light: '#ff7468', dark: '#a00d1c' },
    purple: { base: '#9a38f2', light: '#cb88ff', dark: '#6014ac' },
    orange: { base: '#ff6c10', light: '#ffa654', dark: '#bd4100' },
    cyan: { base: '#14cbe4', light: '#86f4fb', dark: '#0a8aa6' },
    pink: { base: '#ff48b6', light: '#ff9ada', dark: '#bf1b7c' },
    teal: { base: '#1b8c70', light: '#48bd9c', dark: '#0c584a' },
  };

  // ---------- Helfer ----------
  const hex = c => [1, 3, 5].map(i => parseInt(c.substr(i, 2), 16));
  const mix = (a, b, t) => { const A = hex(a), B = hex(b); return '#' + A.map((v, i) => Math.round(v + (B[i] - v) * t).toString(16).padStart(2, '0')).join(''); };
  const rgba = (c, a) => `rgba(${hex(c).join(',')},${a})`;
  function rng(s) { return () => { s = s + 0x6D2B79F5 | 0; let t = Math.imul(s ^ s >>> 15, 1 | s); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }
  function canvas(w, h) { const c = document.createElement('canvas'); c.width = Math.max(1, Math.ceil(w)); c.height = Math.max(1, Math.ceil(h)); return c; }
  function rr(g, x, y, w, h, r) { // r: Zahl oder [lo, ro, ru, lu]
    const m = Math.min(w, h) / 2, q = (Array.isArray(r) ? r : [r, r, r, r]).map(v => Math.max(0, Math.min(v, m)));
    g.beginPath(); g.moveTo(x + q[0], y); g.arcTo(x + w, y, x + w, y + h, q[1]); g.arcTo(x + w, y + h, x, y + h, q[2]);
    g.arcTo(x, y + h, x, y, q[3]); g.arcTo(x, y, x + w, y, q[0]); g.closePath();
  }
  function lin(g, x0, y0, x1, y1, ...st) { const q = g.createLinearGradient(x0, y0, x1, y1); st.forEach((c, i) => q.addColorStop(i / (st.length - 1), c)); return q; }
  function radial(g, x, y, r, ...st) { const q = g.createRadialGradient(x, y, 0, x, y, r); st.forEach((c, i) => q.addColorStop(i / (st.length - 1), c)); return q; }
  const circ = (g, x, y, r) => { g.beginPath(); g.arc(x, y, r, 0, TAU); };
  const ell = (g, x, y, a, b, r = 0) => { g.beginPath(); g.ellipse(x, y, a, b, r, 0, TAU); };
  const disc = (g, x, y, r, f) => { circ(g, x, y, r); g.fillStyle = f; g.fill(); };
  const oval = (g, x, y, a, b, f, r) => { ell(g, x, y, a, b, r); g.fillStyle = f; g.fill(); };
  function softOval(g, x, y, a, b, al, col = '30,20,50') {
    g.save(); g.translate(x, y); g.scale(1, b / a);
    disc(g, 0, 0, a, radial(g, 0, 0, a, `rgba(${col},${al})`, `rgba(${col},${al * .75})`, `rgba(${col},0)`)); g.restore();
  }
  function poly(g, pts) { g.beginPath(); pts.forEach((p, i) => i ? g.lineTo(p[0], p[1]) : g.moveTo(p[0], p[1])); g.closePath(); }
  function roundPoly(g, pts, r) {
    const n = pts.length, p = pts[n - 1], q = pts[0]; g.beginPath(); g.moveTo((p[0] + q[0]) / 2, (p[1] + q[1]) / 2);
    for (let i = 0; i < n; i++) { const a = pts[i], b = pts[(i + 1) % n]; g.arcTo(a[0], a[1], b[0], b[1], r); } g.closePath();
  }
  function text(g, s, x, y, size, { fill = '#fff', line = '#1b2a55', lw = size * .2, drop = size * .07 } = {}) {
    g.font = `800 ${size}px ${FONT}`; g.textAlign = 'center'; g.textBaseline = 'alphabetic'; g.lineJoin = 'round';
    if (line) { g.strokeStyle = line; g.lineWidth = lw; g.strokeText(s, x, y + drop); g.strokeText(s, x, y); }
    g.fillStyle = fill; g.fillText(s, x, y);
  }

  // Sprite-Cache (LRU). draw(g) zeichnet in logischen Einheiten um den Ursprung, Kasten = [x0,y0,x1,y1]
  const cache = new Map(); let cachePx = 0;
  const MAX_PX = 24e6;
  function sprite(key, box, s, draw) {
    let e = cache.get(key);
    if (e) { cache.delete(key); cache.set(key, e); return e; }
    const w = box[2] - box[0], h = box[3] - box[1], c = canvas(w * s, h * s), g = c.getContext('2d');
    g.scale(s, s); g.translate(-box[0], -box[1]); draw(g, s);
    e = { c, x: box[0], y: box[1], w: c.width / s, h: c.height / s }; cache.set(key, e); cachePx += c.width * c.height;
    for (const [k, o] of cache) { if (cachePx <= MAX_PX || k === key) break; cachePx -= o.c.width * o.c.height; cache.delete(k); }
    return e;
  }
  const put = (ctx, e, x = 0, y = 0, k = 1) => ctx.drawImage(e.c, x + e.x * k, y + e.y * k, e.w * k, e.h * k);
  const quant = s => Math.min(4, Math.max(1, Math.ceil(s * 2 - .08) / 2));
  function scaleOf(ctx) { const m = ctx.getTransform(); return Math.hypot(m.a, m.b) || 1; }
  // Text in Sprites neu zeichnen, sobald die Schrift geladen ist
  if (typeof document !== 'undefined' && document.fonts && document.fonts.addEventListener)
    document.fonts.addEventListener('loadingdone', () => { for (const [k, e] of cache) if (k[0] === 'U') { cachePx -= e.c.width * e.c.height; cache.delete(k); } });

  // ---------- Fahrzeuge ----------
  const DIM = { car: { l: 60, w: 34 }, van: { l: 68, w: 32 }, bus: { l: 92, w: 36 } };
  const TOP = { car: 12, van: 12, bus: 12 };
  // a = Winkel im Bogenmass, sy = Stauchung der Bodenebene, zk = Höhenfaktor, step = Schichtdicke
  function paintVehicle(g, type, color, a, { arrow = true, sy = 1, zk = 1, step = .35 } = {}) {
    const P = PAL[color], D = DIM[type], L = D.l * .95, W = D.w * .93, hl = L / 2, hw = W / 2, H = TOP[type];
    const ca = Math.cos(a), sa = Math.sin(a);
    const at = (z, fn) => { g.save(); g.translate(0, -z * zk); g.scale(1, sy); g.rotate(a); fn(); g.restore(); };
    // Verlauf von Bildschirm oben-links nach unten-rechts, in Fahrzeugkoordinaten
    const grad = (r, ...st) => { const dx = .6, dy = .8, x = dx * ca + dy * sa, y = -dx * sa + dy * ca; return lin(g, -x * r, -y * r, x * r, y * r, ...st); };
    const gx = (r, c0, c1) => lin(g, -ca * r, sa * r, ca * r, -sa * r, c0, c1); // links hell, rechts dunkler
    const box = (x0, y0, x1, y1, f, r = 0) => { if (r) rr(g, x0, y0, x1 - x0, y1 - y0, r); else { g.beginPath(); g.rect(x0, y0, x1 - x0, y1 - y0); } g.fillStyle = f; g.fill(); };
    const side = (c, k) => gx(hl, mix(mix(c, P.dark, k), P.light, .12), mix(c, P.dark, Math.min(1, k + .32)));
    const glass = mix(P.dark, '#0a1030', .62), glassL = mix(glass, P.light, .3);
    const tyre = '#23242f', hub = type === 'van' ? mix(P.dark, '#ff9a5a', .25) : mix(P.dark, '#cfd3e2', .45);
    const wy = type === 'car' ? [-.3, .3] : type === 'van' ? [-.29, .3] : [-.27, .28], wr = type === 'car' ? 4.7 : 4.5, wz = 2.8;
    const wheels = z => { const q = wr * wr - (z - wz) * (z - wz); if (q <= 0) return; const h = Math.sqrt(q);
      for (const f of wy) { const y = f * L; box(-hw - .45, y - h, hw + .45, y + h, tyre);
        const q2 = wr * wr * .3 - (z - wz) * (z - wz); if (q2 > 0) { const k = Math.sqrt(q2); box(-hw - .5, y - k, hw + .5, y + k, hub); } } };
    const arrowShape = (y0, len) => { // Spitze bei y0
      const hwd = 5.9, hh = 10.5, sh = 2.25;
      poly(g, [[0, y0], [hwd, y0 + hh], [sh, y0 + hh - .8], [sh, y0 + len], [-sh, y0 + len], [-sh, y0 + hh - .8], [-hwd, y0 + hh]]);
      g.lineJoin = 'round'; g.strokeStyle = mix(P.dark, '#101024', .72); g.lineWidth = 3.5; g.stroke();
      g.fillStyle = '#fff'; g.fill(); g.strokeStyle = '#fff'; g.lineWidth = .9; g.stroke();
    };

    if (type === 'car') {
      const bz = 7.2, r = [7.5, 7.5, 6.5, 6.5];
      const outline = (i, grow = 0) => rr(g, -hw + i, -hl + i, W - 2 * i, L - 2 * i + grow, r.map(v => Math.max(2, v - i * .6)));
      for (let z = .6; z < bz; z += step) at(z, () => {
        if (z > 1.6) {
          const t = Math.max(0, z - (bz - 2.4)) / 2.4, ins = t * t * 2.1, chrome = z < 3.1;
          outline(ins); g.fillStyle = chrome ? gx(hl, '#f4f6ff', '#9aa0b8') : t > 0 ? grad(hl, mix(P.base, P.light, .25 + .55 * t), mix(P.base, P.dark, .25)) : side(P.base, .32 - z * .03); g.fill();
          if (!chrome) { // Kühlergrill, Lampen
            if (z < 5.4) { box(-hw * .42, -hl, hw * .42, -hl + 1.4, z < 4.4 ? '#59607a' : '#dfe4f2'); }
            if (z > 3.4 && z < 6.4) for (const s of [-1, 1]) {
              oval(g, s * hw * .7, -hl + 2.1, 3, 2.3, z > 5.6 ? '#fff6b0' : '#ffdf57');
              oval(g, s * hw * .72, hl - 1.9, 2.7, 2, z > 5.6 ? '#ff7a6a' : '#d8152a');
            }
          }
        }
        if (z < 7.6) wheels(z);
      });
      // Haube und Heckklappe
      at(bz, () => {
        outline(2.1); g.fillStyle = grad(hl, mix(P.base, P.light, .62), P.base, mix(P.base, P.dark, .22)); g.fill();
        g.strokeStyle = rgba(P.dark, .5); g.lineWidth = .8;
        g.beginPath(); g.moveTo(-hw * .5, -hl + 4); g.lineTo(-hw * .62, -L * .17); g.moveTo(hw * .5, -hl + 4); g.lineTo(hw * .62, -L * .17);
        g.moveTo(-hw * .66, L * .33); g.lineTo(hw * .66, L * .33); g.stroke();
        g.strokeStyle = 'rgba(255,255,255,.5)'; g.lineWidth = 1.5; g.lineCap = 'round';
        g.beginPath(); g.moveTo(-hw * .3, -hl + 5.5); g.lineTo(-hw * .38, -L * .2); g.stroke();
        for (const s of [-1, 1]) { oval(g, s * hw * .7, -hl + 2.7, 2.7, 1.9, '#fff3a0'); oval(g, s * hw * .72, hl - 2.5, 2.3, 1.5, '#ff5348'); }
        // Kontaktschatten der Kabine
        rr(g, -hw + 2.2, -L * .17, W - 4.4, L * .48, 6); g.fillStyle = rgba(P.dark, .45); g.fill();
      });
      const cz = 5.6;
      for (let z = 0; z <= cz; z += step) at(bz + z, () => {
        const t = z / cz, y0 = -L * (.155 - .125 * t), y1 = L * (.3 - .085 * t), i = 2.9 + t * 2.3, top = t > .8, tt = (t - .8) / .2;
        const e = top ? tt * tt * 1.3 : 0, x = hw - i - e;
        rr(g, -x, y0 + e, 2 * x, y1 - y0 - 2 * e, 4.5); g.fillStyle = top ? grad(hl * .6, mix(P.base, P.light, .5 + .3 * tt), P.base) : t > .08 ? grad(hl * .55, glassL, glass) : side(P.base, .15); g.fill();
        if (!top && t > .08) {
          // ganze Kabine aus Glas, darüber Säulen in Wagenfarbe (vermeidet Streifen zwischen den Schichten)
          const gw = x - 1.9, m = (y0 + y1) / 2 + .6, body = side(P.base, .12);
          g.save(); g.clip();
          for (const s of [-1, 1]) { const X0 = s < 0 ? -x - 1 : gw; for (const [u, v] of [[y0 - 1, y0 + 3.4], [m - .9, m + .9], [y1 - 3.4, y1 + 1]]) box(X0, u, X0 + x - gw + 1, v, body); }
          g.restore();
        }
      });
      at(bz + cz, () => {
        const x = hw - 6.5, y0 = -L * .03 + 1.3, y1 = L * .215 - 1.3; rr(g, -x, y0, 2 * x, y1 - y0, 3.6);
        g.fillStyle = grad(hl * .5, mix(P.base, P.light, .8), mix(P.base, P.light, .15), mix(P.base, P.dark, .1)); g.fill();
        if (arrow) arrowShape(-L * .19, 29);
      });
      return;
    }

    // Kleinbus und Reisebus
    const van = type === 'van', R = van ? 5 : 7, skirt = van ? mix(P.light, '#fff4e0', .45) : P.base;
    const winLo = van ? 5 : 4.8, winHi = van ? 8.6 : 8.2, rake = van ? 2.6 : 1;
    for (let z = .5; z < H; z += step) at(z, () => {
      if (z > 1.4) {
        const t = Math.max(0, z - (H - 2.8)) / 2.8, ins = t * t * 2.3, f = z > winLo ? Math.min(1, (z - winLo) / (winHi - winLo)) * rake : 0;
        const lower = z < winLo, bump = z < 2.9, win = z > winLo + .3 && z < winHi;
        rr(g, -hw + ins, -hl + ins + f, W - 2 * ins, L - 2 * ins - f, Math.max(2.5, R - ins * .5));
        g.fillStyle = win ? gx(hl, glassL, glass) : t > 0 ? grad(hl, mix(P.base, P.light, .2 + .6 * t), mix(P.base, P.light, .1 * t), mix(P.base, P.dark, .3))
          : bump ? gx(hl, van ? '#f6f2ea' : mix(P.light, '#ffffff', .35), van ? '#b9a99c' : mix(P.dark, P.base, .5)) : side(lower || van ? skirt : P.base, lower ? .22 - z * .02 : .12); g.fill();
        if (!bump && lower) for (const s of [-1, 1]) {
          oval(g, s * hw * .66, -hl + 1.5, 2.9, 1.9, '#ffe066'); oval(g, s * hw * .74, hl - 1.3, 2.3, 1.5, '#e0182c');
          if (!van) box(-hw * .36, -hl, hw * .36, -hl + 1, P.dark);
        }
        if (win) {
          const gw = hw - (van ? 2.6 : 3), n = van ? 4 : 6, a0 = -hl + R + 2.2, a1 = hl - R - 1, sw = (a1 - a0) / n, col = side(van ? skirt : P.base, .12);
          g.save(); g.clip();
          for (const s of [-1, 1]) { const X0 = s < 0 ? -hw - 1 : hw - 2.2, X1 = X0 + 3.2, p = (u, v) => box(X0, u, X1, v, col);
            box(s < 0 ? -hw - 1 : gw, -hl - 1, s < 0 ? -gw : hw + 1, a0 + .9, col); box(s < 0 ? -hw - 1 : gw - 1, a1 - .9, s < 0 ? -gw + 1 : hw + 1, hl + 1, col);
            for (let i = 1; i < n; i++) p(a0 + i * sw - .9, a0 + i * sw + .9); }
          g.restore();
        }
        // Spiegel
        if (van ? (z > 5 && z < 7) : (z > 6.4 && z < 10)) for (const s of [-1, 1]) {
          const y = -hl + (van ? 3.5 : 8);
          oval(g, s * (hw + .7), y, van ? 1.8 : 1.9, van ? 1.5 : 4.4, van ? mix(skirt, '#8a8aa0', .3) : grad(hl, P.light, P.base));
        }
      }
      if (z < 7.5) wheels(z);
    });
    at(H, () => {
      const i = 2.3, y0 = -hl + i + rake; rr(g, -hw + i, y0, W - 2 * i, L - 2 * i - rake, R - 1.4);
      g.fillStyle = grad(hl, mix(P.base, P.light, .55), mix(P.base, P.light, .08), P.base, mix(P.base, P.dark, .1)); g.fill();
      g.save(); g.clip(); // Glanzstreifen an der zum Licht zeigenden Kante
      const sx = (-.6 * ca - .8 * sa) < 0 ? -1 : 1; g.lineCap = 'round'; g.strokeStyle = 'rgba(255,255,255,.3)'; g.lineWidth = 2.4;
      g.beginPath(); g.moveTo(sx * (hw - i - 2.6), y0 + 6); g.lineTo(sx * (hw - i - 2.6), hl - 9); g.stroke(); g.restore();
      if (!van) { const s = 6.2, y = L * .28; rr(g, -s, y - s, 2 * s, 2 * s, 1.6); g.fillStyle = grad(12, mix(P.base, P.light, .3), mix(P.base, P.dark, .12)); g.fill(); g.strokeStyle = rgba(mix(P.dark, '#000000', .15), .75); g.lineWidth = 1; g.stroke(); }
      if (arrow) arrowShape(van ? -L * .25 : -L * .33, van ? 33 : 37);
    });
  }

  function tinted(c, col) { const o = canvas(c.width, c.height), g = o.getContext('2d'); g.drawImage(c, 0, 0); g.globalCompositeOperation = 'source-in'; g.fillStyle = col; g.fillRect(0, 0, c.width, c.height); return o; }
  // Modell mit Kontur und weichem Schatten in einen Sprite setzen (Ursprung = Kastenmitte)
  function vehicleSprite(g, s, half, type, color, a, opt) {
    const c = canvas(half * 2 * s, half * 2 * s), q = c.getContext('2d'); q.scale(s, s); q.translate(half, half);
    paintVehicle(q, type, color, a, { ...opt, step: Math.min(.5, .8 / s / (opt.zk || 1)) });
    const D = DIM[type];
    if (opt.shadow !== false) {
      g.save(); g.shadowColor = 'rgba(38,32,74,.5)'; g.shadowBlur = 5 * s; g.shadowOffsetX = (1000 - 3) * s; g.shadowOffsetY = 2.5 * s;
      g.translate(-1000, 0); g.scale(1, opt.sy || 1); g.rotate(a); rr(g, -D.w / 2 + 1, -D.l / 2 + 1, D.w - 2, D.l - 2, 7); g.fillStyle = '#000'; g.fill(); g.restore();
    }
    const d = tinted(c, mix(PAL[color].dark, '#14102c', .5)), o = .65; g.globalAlpha = .5;
    for (let i = 0; i < 8; i++) g.drawImage(d, -half + Math.cos(i * TAU / 8) * o, -half + Math.sin(i * TAU / 8) * o, half * 2, half * 2);
    g.globalAlpha = 1; g.drawImage(c, -half, -half, half * 2, half * 2);
  }
  const QA = Math.PI / 45; // Winkelraster 4 Grad, Rest wird gedreht
  function vehicle(ctx, type, color, { arrow = true } = {}) {
    const m = ctx.getTransform(), s = quant(Math.hypot(m.a, m.b)), i = ((Math.round(Math.atan2(m.b, m.a) / QA) % 90) + 90) % 90, a = i * QA;
    const half = DIM[type].l / 2 + 14, drop = TOP[type] * (type === 'car' ? .36 : .46);
    const e = sprite(`V${type}|${color}|${arrow ? 1 : 0}|${i}|${s}`, [-half, -half, half, half], s, g => vehicleSprite(g, s, half, type, color, a, { arrow }));
    ctx.save(); ctx.rotate(-a); put(ctx, e, 0, drop); ctx.restore();
  }

  // ---------- Leute ----------
  function person(ctx, x, y, color, s = 1) {
    const q = quant(scaleOf(ctx) * s);
    const e = cache.get('P' + color + q) || sprite('P' + color + q, [-13, -13, 13, 19], q, g => {
      const P = PAL[color], b = mix(P.base, P.light, .1), d = mix(P.base, P.dark, .5), dd = mix(P.base, P.dark, .85);
      softOval(g, 0, 13.5, 10.5, 4.5, .42);
      g.lineCap = g.lineJoin = 'round';
      const body = (col, lw) => { g.strokeStyle = g.fillStyle = col; // Beine und Rumpf
        g.lineWidth = 4.6 + lw; g.beginPath(); g.moveTo(-3, 9); g.lineTo(-3.5, 12.4); g.moveTo(3, 9); g.lineTo(3.2, 11.6); g.stroke();
        roundPoly(g, [[-6.4 - lw / 2, 3], [6.4 + lw / 2, 3], [7.4 + lw / 2, 10.4 + lw / 2], [-7.4 - lw / 2, 10.4 + lw / 2]], 2.6); g.fill(); };
      body(dd, 1); body(lin(g, 0, 6, 0, 14, d, b), 0);
      rr(g, -9.2, -9.4, 18.4, 18.6, 7.9); g.fillStyle = mix(P.base, P.dark, .7); g.fill();
      rr(g, -8.9, -9.4, 17.8, 17.9, 7.8);
      const h = g.createRadialGradient(-1, -3.6, 1, -.2, -.6, 12.4); h.addColorStop(0, mix(P.base, P.light, .85)); h.addColorStop(.5, mix(P.base, P.light, .4)); h.addColorStop(.8, mix(P.base, P.light, .08)); h.addColorStop(1, mix(P.base, P.dark, .4));
      g.fillStyle = h; g.fill();
      oval(g, -2, -5, 3.6, 2, 'rgba(255,255,255,.28)', -.3);
    });
    put(ctx, e, x, y, s);
  }

  // ---------- Parklücken ----------
  function slot(ctx, s, { hot = false } = {}) {
    const w = 40, h = 68, x = -w / 2, y = -h / 2, r = 6, g = ctx;
    const col = s.vip ? '#ffb02e' : s.open === false ? '#79d08f' : '#c6c5dd';
    g.save(); g.translate(s.x, s.y); g.rotate((s.a || 0) * Math.PI / 180);
    rr(g, x, y, w, h, r); g.fillStyle = hot && !s.vip && s.open !== false ? lin(g, 0, y, 0, -y, '#74404f', '#5f3242') : lin(g, 0, y, 0, -y, '#52526a', '#5b5b73'); g.fill();
    const path = () => { g.beginPath(); g.moveTo(-8, -y); g.arcTo(x, -y, x, y, r); g.arcTo(x, y, -x, y, r); g.arcTo(-x, y, -x, -y, r); g.arcTo(-x, -y, 0, -y, r); g.lineTo(8, -y); };
    g.lineCap = 'butt'; g.lineJoin = 'round';
    g.save(); g.translate(0, 1.2); path(); g.strokeStyle = 'rgba(30,28,52,.35)'; g.lineWidth = 3.4; g.stroke(); g.restore();
    path(); g.strokeStyle = col; g.lineWidth = 2.8; g.stroke();
    if (s.vip) { g.rotate(Math.PI / 2); text(g, 'VIP', 0, 7.6, 22, { fill: lin(g, 0, -8, 0, 8, '#ffd262', '#ff9f1c'), line: 'rgba(60,35,20,.55)', lw: 2.4, drop: .8 }); }
    else if (s.open === false) {
      g.rotate(-(s.a || 0) * Math.PI / 180); g.lineCap = 'round';
      for (const [c, d, l] of [['rgba(20,40,40,.5)', 1.2, 4.6], ['#6fdc8c', 0, 4]]) { g.strokeStyle = c; g.lineWidth = l; g.beginPath(); g.moveTo(-6, d); g.lineTo(6, d); g.moveTo(0, d - 6); g.lineTo(0, d + 6); g.stroke(); }
    }
    g.restore();
  }

  // ---------- Rauch, Rotoren ----------
  function smoke(ctx, x, y, r, alpha = 1) {
    if (alpha <= 0 || r <= 0) return;
    const q = quant(Math.max(1, scaleOf(ctx) * r / 20)), e = sprite('S' + q, [-28, -28, 28, 28], q, g => {
      const b = [[-10, 3, 10], [9, 5, 11], [0, -7, 12], [-2, 8, 10], [12, -5, 7], [-12, -6, 7]];
      for (const [X, Y, R] of b) disc(g, X, Y + 1.6, R + .6, '#b9c1d8');
      for (const [X, Y, R] of b) disc(g, X, Y, R, lin(g, 0, Y - R, 0, Y + R, '#ffffff', '#ffffff', '#dfe5f2'));
      disc(g, 0, -1, 11, '#ffffff'); disc(g, -3, -8, 6, '#ffffff');
    });
    const o = ctx.globalAlpha; ctx.globalAlpha = o * Math.min(1, alpha); put(ctx, e, x, y, r / 20); ctx.globalAlpha = o;
  }
  function rotor(g, x, y, r, t, sy = 1) {
    g.save(); g.translate(x, y); g.scale(1, sy);
    disc(g, 0, r * .28, r * 1.04, '#a83a00');
    circ(g, 0, 0, r); g.fillStyle = lin(g, -r, -r, r, r, '#ffb25c', '#ff7a1c', '#d85200'); g.fill();
    disc(g, 0, 0, r * .76, '#8c3100'); disc(g, 0, r * .07, r * .7, lin(g, 0, -r * .7, 0, r * .7, '#c9d4e6', '#f4f8ff'));
    disc(g, 0, 0, r * .7, 'rgba(255,255,255,.35)');
    g.rotate(t); for (let i = 0; i < 3; i++) { g.rotate(TAU / 3); g.beginPath(); g.moveTo(0, 0); g.ellipse(r * .36, 0, r * .33, r * .14, .25, 0, TAU); g.fillStyle = i ? '#ff8a34' : '#e9641a'; g.fill(); }
    disc(g, 0, 0, r * .17, '#fff'); disc(g, 0, 0, r * .1, '#ff7a1c'); g.restore();
  }
  function heli(ctx, t = 0) {
    const g = ctx; g.save(); g.lineCap = 'round';
    for (const [c, w] of [['#5a2200', 6], ['#f0761f', 3.6]]) { g.strokeStyle = c; g.lineWidth = w; g.beginPath(); g.moveTo(-27, -20); g.lineTo(27, 20); g.moveTo(27, -20); g.lineTo(-27, 20); g.stroke(); }
    [[-27, -20], [27, -20], [-27, 20], [27, 20]].forEach(([x, y], i) => rotor(g, x, y, 12.5, (i % 3 ? 1 : -1) * t * 26 + i));
    g.restore();
  }

  // ---------- Knöpfe ----------
  function ball(g, x, y, R) {
    softOval(g, x, y + R * .95, R * .9, R * .3, .4, '0,20,80');
    const col = [['#ff4a4a', '#ffcf9e', '#fff07a', '#ffb21e', '#ff8a3a', '#ff5a8a', '#e04ae8', '#ff5252'], ['#6a35e8', '#2ee0e6', '#4af0c0', '#22c060', '#20a050', '#ff5090', '#d23cf0', '#9a3cf4'], ['#2536c8', '#12a8e0', '#2ec8c0', '#158a60', '#106a50', '#a02070', '#a030d0', '#5a22c8']];
    const tilt = .62, pt = (lat, lon) => { const X = Math.cos(lat) * Math.sin(lon), Y = -Math.sin(lat), Z = Math.cos(lat) * Math.cos(lon); return [x + R * X, y + R * (Y * Math.cos(tilt) + Z * Math.sin(tilt)), Z * Math.cos(tilt) - Y * Math.sin(tilt)]; };
    g.save(); disc(g, x, y, R + .7, '#2a2a70'); circ(g, x, y, R); g.clip(); g.fillStyle = '#2030a0'; g.fillRect(x - R, y - R, 2 * R, 2 * R);
    const lat = [1.16, .5, -.12, -.9], n = 8; g.strokeStyle = 'rgba(25,20,60,.8)'; g.lineWidth = .9; g.lineJoin = 'round'; const tiles = [];
    for (let b = 0; b < 3; b++) for (let i = 0; i < n; i++) {
      const a0 = (i - .95) * TAU / n, a1 = a0 + TAU / n; const z = pt((lat[b] + lat[b + 1]) / 2, (a0 + a1) / 2)[2]; if (z < -.35) continue;
      const p = []; for (let k = 0; k <= 6; k++) p.push(pt(lat[b], a0 + (a1 - a0) * k / 6)); for (let k = 0; k <= 4; k++) p.push(pt(lat[b] + (lat[b + 1] - lat[b]) * k / 4, a1)); for (let k = 6; k >= 0; k--) p.push(pt(lat[b + 1], a0 + (a1 - a0) * k / 6));
      tiles.push([z, p, col[b][i]]);
    }
    tiles.sort((a, b) => a[0] - b[0]); for (const [, p, c] of tiles) { poly(g, p); g.fillStyle = c; g.fill(); g.stroke(); }
    const c = []; for (let k = 0; k < 24; k++) c.push(pt(lat[0], k * TAU / 24)); poly(g, c); g.fillStyle = '#ffe61e'; g.fill(); g.stroke();
    const sh = g.createRadialGradient(x - R * .3, y - R * .45, R * .1, x, y, R * 1.05); sh.addColorStop(0, 'rgba(255,255,255,.5)'); sh.addColorStop(.35, 'rgba(255,255,255,.06)'); sh.addColorStop(.7, 'rgba(20,10,80,0)'); sh.addColorStop(1, 'rgba(20,10,80,.5)');
    g.fillStyle = sh; g.fillRect(x - R, y - R, 2 * R, 2 * R); oval(g, x - R * .48, y - R * .5, R * .2, R * .1, 'rgba(255,255,255,.75)', -.7); g.restore();
  }
  function model(g, s, x, y, k, type, color, deg, opt) { // gekipptes 3D-Modell für Knopf-Bilder
    const half = DIM[type].l / 2 + 16; g.save(); g.translate(x, y); g.scale(k, k);
    vehicleSprite(g, s * k, half, type, color, deg * Math.PI / 180, { arrow: false, sy: .66, zk: 1.95, ...opt }); g.restore();
  }
  function runner(g, x, y, c, k, f) {
    const P = PAL[c]; g.save(); g.translate(x, y); g.scale(k * f, k); g.lineCap = g.lineJoin = 'round';
    for (const [col, w] of [[mix(P.dark, '#101030', .35), 1.6], [P.base, 0]]) {
      g.strokeStyle = g.fillStyle = col; g.lineWidth = 3 + w; g.beginPath(); g.moveTo(-.5, 6); g.lineTo(-3.5, 9); g.lineTo(-6, 8.4); g.moveTo(.8, 6); g.lineTo(3.4, 8.6); g.lineTo(2.6, 12); g.stroke();
      g.lineWidth = 2.6 + w; g.beginPath(); g.moveTo(-1, 1); g.lineTo(-5, 3.4); g.moveTo(1.5, 1); g.lineTo(5.6, 1.6); g.lineTo(7, -1); g.stroke();
      rr(g, -3 - w / 2, -1 - w / 2, 6 + w, 8.4 + w, 3); g.fill(); disc(g, 1, -4.6, 4.5 + w / 2, col);
    }
    disc(g, 1, -4.6, 4.5, radial(g, 0, -6.2, 6, P.light, P.base)); g.restore();
  }
  function paintButton(g, s, w, h, icon, pressed, badge, label) {
    const big = icon === 'vip' || icon === 'sort' || icon === 'mix', x = -w / 2, y = -h / 2, dy = pressed ? (big ? 4 : 3) : 0;
    const shadow = (al, bl, oy, fn) => { g.save(); g.shadowColor = `rgba(40,42,84,${al})`; g.shadowBlur = bl * s; g.shadowOffsetY = oy * s; fn(); g.restore(); };
    if (big) { // hellgrauer Sockel
      shadow(.38, 6, 3, () => { rr(g, x, y + 10, w, h - 10, 24); g.fillStyle = '#9fa9ba'; g.fill(); });
      rr(g, x, y + 10, w, h - 10, 24); g.fillStyle = lin(g, 0, y, 0, -y, '#dfe4ee', '#c3ccd8', '#98a5b2'); g.fill();
      rr(g, x + .8, y + 10, w - 1.6, h - 14.5, 23); g.fillStyle = lin(g, 0, y, 0, -y, '#eef1f8', '#cdd5df'); g.fill();
    }
    const bx = big ? x + 4 : x, bw = big ? w - 8 : w, by = y + dy, bh = big ? h - 9 - dy : h - dy, rim = (big ? 8 : 5) - dy * .8, r = big ? 23 : 15;
    if (!big) shadow(.45, 4, 2.5, () => { rr(g, bx, by, bw, bh, r); g.fillStyle = '#0a5fd8'; g.fill(); });
    rr(g, bx, by, bw, bh, r); g.fillStyle = lin(g, 0, by + bh - 24, 0, by + bh, '#0f6df2', '#0453cf'); g.fill();
    rr(g, bx, by, bw, bh - rim, r); g.fillStyle = lin(g, 0, by, 0, by + bh - rim, pressed ? '#2f9cf5' : '#48bbff', '#1c93ff', '#0a7cff'); g.fill();
    g.save(); g.clip(); rr(g, bx + .9, by + .9, bw - 1.8, bh - rim - 1, r - 1); g.strokeStyle = lin(g, 0, by, 0, by + bh * .6, 'rgba(255,255,255,.75)', 'rgba(255,255,255,0)'); g.lineWidth = 1.8; g.stroke();
    g.restore();
    g.save(); g.translate(0, dy);
    if (icon === 'restart' || icon === 'pause') {
      const draw = () => { g.beginPath();
        if (icon === 'pause') { g.lineWidth = 7.4; g.moveTo(-7.5, -10.5); g.lineTo(-7.5, 10.5); g.moveTo(7.5, -10.5); g.lineTo(7.5, 10.5); g.stroke(); }
        else { g.lineWidth = 6; g.arc(.8, .8, 12, -2.2, 2.45); g.stroke(); poly(g, [[-15.4, -12.6], [-13, 1], [-2.2, -7.6]]); g.lineWidth = 2.6; g.fill(); g.stroke(); } };
      g.lineCap = g.lineJoin = 'round'; g.translate(0, -2); if (w < 48) g.scale(w / 52, w / 52);
      g.save(); g.translate(0, 2.2); g.strokeStyle = g.fillStyle = 'rgba(0,58,160,.55)'; draw(); g.restore();
      g.strokeStyle = g.fillStyle = '#fff'; draw();
    } else if (big) {
      g.save(); const k = Math.min(w / 126, h / 84); g.translate(0, y); g.scale(k, k); const S = s * k;
      softOval(g, 0, 26, 44, 13, .32, '0,30,110');
      if (icon === 'vip') { rotor(g, 24, -7, 15, .5, .66); model(g, S, 3, 15, .95, 'car', 'orange', 122); rotor(g, -24, 23, 16, 1.3, .66); }
      if (icon === 'sort') {
        model(g, S, 7, 13, .9, 'van', 'yellow', 122);
        // offene Schiebetür auf der linken Wagenseite
        poly(g, [[-12, 7], [0, 12], [0, 29], [-12, 23]]); g.fillStyle = '#4a2410'; g.fill(); g.strokeStyle = '#a65a00'; g.lineWidth = 1.2; g.stroke();
        runner(g, -5, 17, 'green', .85, 1); runner(g, -16, 22, 'blue', .98, 1); runner(g, -32, 15, 'pink', 1, 1); runner(g, -24, 31, 'orange', 1, 1);
      }
      if (icon === 'mix') ball(g, 0, 8, 29);
      g.restore();
    }
    if (label) { let f = big ? 20 : 15; g.font = `800 ${f}px ${FONT}`; const m = g.measureText(label).width, mx = bw - 14; if (m > mx) f *= mx / m; text(g, label, 0, big ? by - dy + bh - rim - 8 : h / 2 - 9, f, { lw: f * .24 }); }
    g.restore();
    if (badge !== undefined && badge !== null && badge !== false && badge !== '') {
      const X = w / 2 - 7, Y = y + (big ? 8 : 3), R = big ? 14 : 10, plus = badge === '+';
      shadow(.45, 3, 1.5, () => disc(g, X, Y, R, '#333')); disc(g, X, Y, R, plus ? '#2b8a10' : '#a81c00'); disc(g, X, Y - .9, R - .8, lin(g, 0, Y - R, 0, Y + R, ...(plus ? ['#86e43c', '#3bb01a'] : ['#ff6a3a', '#e62e08'])));
      if (plus) { g.strokeStyle = '#fff'; g.lineWidth = R * .32; g.lineCap = 'round'; const q = R * .42; g.beginPath(); g.moveTo(X - q, Y - .8); g.lineTo(X + q, Y - .8); g.moveTo(X, Y - .8 - q); g.lineTo(X, Y - .8 + q); g.stroke(); }
      else { const f = R * (String(badge).length > 1 ? 1.15 : 1.45); text(g, String(badge), X, Y - .8 + f * .33, f, { line: 'rgba(120,20,0,.6)', lw: 2, drop: .6 }); }
    }
  }
  function uiButton(ctx, x, y, w, h, icon, { pressed = false, badge, label } = {}) {
    const s = quant(scaleOf(ctx)), p = 36;
    const e = sprite(`U${icon}|${w}|${h}|${pressed ? 1 : 0}|${badge}|${label}|${s}`, [-w / 2 - 16, -h / 2 - p, w / 2 + 16, h / 2 + 16], s, g => paintButton(g, s, w, h, icon, pressed, badge, label));
    put(ctx, e, x, y);
  }

  // ---------- Szene ----------
  const THEMES = [
    { g: ['#e6a79f', '#efb2ae', '#f3b4b4'], spot: ['#d98f88', '#fbcfcb'], isl: '#f3b3b3', shade: '110,40,60' },
    { g: ['#7fc957', '#8ed563', '#9ade6c'], spot: ['#5fae43', '#b6ee86'], isl: '#95da69', shade: '20,70,30' },
    { g: ['#f2d294', '#f8dea6', '#fbe5b4'], spot: ['#e0b470', '#fff3cf'], isl: '#f9e0a8', shade: '120,75,30' },
    { g: ['#d3e4f6', '#e2eefb', '#eef6ff'], spot: ['#b3cdea', '#ffffff'], isl: '#eaf3fe', shade: '50,80,130' },
  ];
  // Büschelige Krone aus vielen Kugeln, Licht von oben links
  function crown(g, R, blobs, cols, size, dens, flower) {
    for (const [x, y, r] of blobs) disc(g, x, y + 2, r, cols[0]);
    const pts = []; for (const [x, y, r] of blobs) for (let i = 0; i < r * r * dens; i++) { const a = R() * TAU, d = Math.sqrt(R()) * r * 1.02; pts.push([x + Math.cos(a) * d, y + Math.sin(a) * d * .96, (Math.cos(a) * .45 + Math.sin(a) * .9) * d / r]); }
    pts.sort((a, b) => b[2] - a[2]);
    for (const [x, y, l] of pts) {
      const i = Math.max(0, Math.min(cols.length - 1, Math.round((1 - l) / 2 * (cols.length - 1) + (R() - .5) * 1.5))), r = size * (.75 + R() * .5);
      g.fillStyle = cols[i];
      if (flower) { const a = R() * TAU; g.beginPath(); for (let k = 0; k < 5; k++) { const A = a + k * TAU / 5; g.moveTo(x, y); g.arc(x + Math.cos(A) * r * .55, y + Math.sin(A) * r * .55, r * .52, 0, TAU); } g.fill(); if (i > 2 && R() < .4) disc(g, x, y, r * .25, cols[1]); }
      else { circ(g, x, y, r); g.fill(); }
    }
  }
  function trunk(g, h, w, c0, c1) {
    g.beginPath(); g.moveTo(-w * 1.25, 1); g.quadraticCurveTo(-w * .4, -h * .2, -w * .5, -h * .6); g.lineTo(-w * 1.9, -h * 1.05); g.lineTo(-w * 1.3, -h * 1.1); g.lineTo(0, -h * .75); g.lineTo(w * 1.5, -h * 1.15); g.lineTo(w * 2, -h * 1.05);
    g.lineTo(w * .55, -h * .55); g.quadraticCurveTo(w * .45, -h * .2, w * 1.4, 1); g.quadraticCurveTo(0, 5, -w * 1.25, 1); g.fillStyle = lin(g, -w, 0, w, 0, c0, c1); g.fill();
  }
  function tree(g, x, y, k, th, seed) { // (x,y) = Fuss des Stamms
    const R = rng(seed); g.save(); g.translate(x, y); g.scale(k, k);
    softOval(g, 2, 2, 50, 15, .32, THEMES[th].shade);
    if (th === 0 || th === 1) {
      trunk(g, 46, 8, th ? '#a9713c' : '#8a5140', th ? '#6a3f1e' : '#4e2624');
      const b = [[-27, -52, 23], [25, -50, 24], [0, -48, 22], [-17, -76, 23], [18, -78, 24], [0, -94, 19]];
      if (th === 0) crown(g, R, b, ['#c64f86', '#dd6b9c', '#ee8cb4', '#f9a9c8', '#ffc6db', '#ffe2ec'], 4.4, .2, true);
      else crown(g, R, b, ['#2b7f2c', '#3a9a33', '#4db33c', '#67c94a', '#86dd5c', '#a9ee78'], 4.6, .17);
    } else if (th === 2) {
      g.lineCap = 'round'; const q = t => [Math.sin(t * 1.5) * 15, -t * 78];
      for (let i = 0; i <= 15; i++) { const [X, Y] = q(i / 15), w = 7.5 - i * .22; oval(g, X, Y, w, 4.2, '#7f4f24'); oval(g, X - .6, Y - 1.2, w - 1, 3.5, i % 2 ? '#c48a4b' : '#b57a3e'); }
      const [tx, ty] = q(1);
      const leaf = (a, l, c) => { g.save(); g.translate(tx, ty); const ex = Math.cos(a) * l, ey = Math.sin(a) * l * .62 + 15, mx = Math.cos(a) * l * .6, my = Math.sin(a) * l * .6 - 15;
        g.beginPath(); g.moveTo(0, 0); g.quadraticCurveTo(mx, my - 9, ex, ey);
        for (let i = 6; i > 0; i--) { const t = i / 7, u = 1 - t, px = 2 * u * t * mx + t * t * ex, py = 2 * u * t * my + t * t * ey; g.lineTo(px + 1, py + 11 * Math.sin(t * 3.1) + 2); g.lineTo(px - ex * .03, py + 4); } g.closePath();
        g.fillStyle = c; g.fill(); g.strokeStyle = 'rgba(255,255,190,.35)'; g.lineWidth = 1.2; g.beginPath(); g.moveTo(0, 0); g.quadraticCurveTo(mx, my - 5, ex * .93, ey - 1); g.stroke(); g.restore(); };
      const cs = ['#1f8740', '#2b9c46', '#3cb04c', '#56c454'], as = [-1.9, -1.1, -2.6, -.4, 3.3, -.05, 2.7, .55, 2.1, 1.2]; as.forEach((a, i) => leaf(a, 47 + R() * 8, cs[Math.min(3, i >> 1)]));
      for (const [a, b] of [[-4, 4], [4, 5], [0, 8]]) { disc(g, tx + a, ty + b, 4.6, '#5b3517'); disc(g, tx + a - 1.2, ty + b - 1.3, 2, '#a8703a'); }
    } else {
      rr(g, -6, -18, 12, 20, 3); g.fillStyle = lin(g, -6, 0, 6, 0, '#8a5b3c', '#553320'); g.fill();
      for (let i = 0; i < 4; i++) { const w = 40 - i * 8.5, y0 = -11 - i * 20, h = 35 - i * 2, n = 5;
        const tier = (d, W, c) => { g.beginPath(); g.moveTo(0, y0 - h + d * .2); g.quadraticCurveTo(W * .5, y0 - h * .45, W, y0 - d); for (let j = 0; j < n; j++) { const a = W - (j + .5) * 2 * W / n, b = W - (j + 1) * 2 * W / n; g.quadraticCurveTo(a, y0 + 9 - d * 1.5, b, y0 - d); } g.quadraticCurveTo(-W * .5, y0 - h * .45, 0, y0 - h + d * .2); g.fillStyle = c; g.fill(); };
        tier(0, w, lin(g, -w, 0, w, 0, '#3f9a84', '#1e6462')); tier(8, w * .88, lin(g, -w, 0, w, 0, '#ffffff', '#c9def2')); }
    }
    g.restore();
  }
  function rock(g, x, y, k, th) {
    g.save(); g.translate(x, y); g.scale(k, k); softOval(g, 1, 6, 19, 7, .32, THEMES[th].shade);
    roundPoly(g, [[-16, 6], [-13, -7], [-3, -13], [9, -10], [16, 1], [13, 8]], 4); g.fillStyle = lin(g, -10, -12, 10, 9, '#c9c3bd', '#98918f', '#6b6568'); g.fill();
    roundPoly(g, [[-11, -6], [-3, -11.5], [7, -9], [1, -3]], 2); g.fillStyle = th === 3 ? '#ffffff' : 'rgba(255,255,255,.4)'; g.fill();
    if (th < 2) { oval(g, -11, 6, 5, 2.6, '#7fae45'); oval(g, 9, 7.5, 4, 2, '#90bd50'); } g.restore();
  }
  function bush(g, x, y, k, th, seed) {
    const R = rng(seed); g.save(); g.translate(x, y); g.scale(k, k); softOval(g, 1, 5, 27, 9, .3, THEMES[th].shade);
    const cols = [['#b84a7c', '#d9679a', '#ee8cb4', '#fbb0cc', '#ffd3e2'], ['#2b7f2c', '#3f9f36', '#58b843', '#7ad255', '#a2ea74'], ['#4f8f3a', '#64a845', '#86c257', '#a9d873', '#c9ea94'], ['#8fb0d0', '#b2cde8', '#d4e5f6', '#eef6ff', '#ffffff']][th];
    crown(g, R, [[-12, -3, 11], [12, -3, 11], [0, -9, 13]], cols, 3.5, .22, th === 0);
    if (th === 1 || th === 3) for (let i = 0; i < 7; i++) disc(g, (R() - .5) * 34, -4 - R() * 12, 1.9, th === 1 ? ['#ff6a8a', '#fff', '#ffd23a'][i % 3] : '#e4283c'); g.restore();
  }
  function fountain(g, x, y) { // Bambusbrunnen
    g.save(); g.translate(x, y); softOval(g, 2, 9, 34, 13, .35, THEMES[0].shade);
    const st = (X, Y, a, b) => { oval(g, X, Y + 1.5, a, b, '#5a5862'); oval(g, X, Y, a, b, lin(g, 0, Y - b, 0, Y + b, '#bcbac2', '#85838d')); };
    rr(g, -24, -32, 6, 34, 2); g.fillStyle = lin(g, -24, 0, -18, 0, '#8fd04a', '#3f8a28'); g.fill(); g.fillStyle = '#2f6f20'; g.fillRect(-24, -21, 6, 1.4); g.fillRect(-24, -9, 6, 1.4);
    g.save(); g.translate(-22, -24); g.rotate(.22); rr(g, -7, -2.5, 26, 5, 2); g.fillStyle = lin(g, 0, -3, 0, 3, '#a8e05a', '#4b9a2e'); g.fill(); oval(g, 18.6, 0, 1.2, 2.2, '#2f6f20'); g.restore();
    for (const [X, Y] of [[-20, 1], [-10, -6], [4, -8], [18, -5], [25, 2]]) st(X, Y, 6, 4);
    oval(g, 5, 0, 20, 11, '#67656f'); oval(g, 5, -2.5, 20, 11, lin(g, 0, -13, 0, 8, '#cccad2', '#8d8b95')); oval(g, 5, -3, 14.5, 7.4, '#3f6a50'); oval(g, 5, -2, 13.6, 6.4, lin(g, 0, -9, 0, 5, '#6fb88a', '#b4ecb8'));
    g.strokeStyle = 'rgba(255,255,255,.75)'; g.lineWidth = .9; ell(g, 1, -2.5, 5, 2); g.stroke(); g.strokeStyle = 'rgba(220,245,255,.95)'; g.lineWidth = 1.8; g.beginPath(); g.moveTo(-3.6, -19.6); g.quadraticCurveTo(1, -16, 1, -3); g.stroke();
    for (const [X, Y] of [[-22, 7], [-12, 10], [0, 11], [12, 11], [23, 8]]) st(X, Y, 6.4, 4); oval(g, -27, 4, 5, 3, '#6da83c'); oval(g, 28, 7, 3.6, 2.2, '#7fb848'); g.restore();
  }
  function lantern(g, x, y) { // Steinlaterne
    g.save(); g.translate(x, y); softOval(g, 2, 5, 21, 8, .38, THEMES[0].shade); const f = (a, b) => lin(g, a, 0, b, 0, '#eeeaf0', '#bab4c0', '#827c8c');
    const p = (pts, r = 1.5) => { roundPoly(g, pts, r); g.fillStyle = f(-14, 14); g.fill(); g.strokeStyle = 'rgba(70,60,85,.4)'; g.lineWidth = .8; g.stroke(); };
    p([[-14, 6], [-12, -1], [12, -1], [14, 6]]); p([[-9, -1], [-7.5, -5], [7.5, -5], [9, -1]]); p([[-4.6, -5], [-4, -19], [4, -19], [4.6, -5]]); p([[-10, -18], [-8, -22], [8, -22], [10, -18]]);
    p([[-7, -22], [-7, -33], [7, -33], [7, -22]]); rr(g, -4, -31, 8, 7.5, 2); g.fillStyle = '#54323a'; g.fill(); rr(g, -3, -30, 6, 6, 1.5); g.fillStyle = '#ffcf6a'; g.fill();
    g.beginPath(); g.moveTo(-15, -31); g.quadraticCurveTo(-6, -35, -3, -42); g.lineTo(3, -42); g.quadraticCurveTo(6, -35, 15, -31); g.quadraticCurveTo(0, -28, -15, -31); g.fillStyle = f(-15, 15); g.fill(); g.stroke();
    disc(g, 0, -44.5, 3.8, f(-4, 4)); g.restore();
  }
  function bench(g, x, y) {
    g.save(); g.translate(x, y); softOval(g, 1, 5, 32, 8, .35, THEMES[1].shade); g.fillStyle = '#4c5568'; for (const X of [-20, 17]) { g.fillRect(X, -22, 3.5, 30); }
    for (const [Y, h] of [[-25, 6], [-17.5, 6], [-8, 4.5], [-3, 5]]) { rr(g, -27, Y, 54, h, 2); g.fillStyle = '#8a4f1e'; g.fill(); rr(g, -27, Y, 54, h - 1.3, 2); g.fillStyle = lin(g, 0, Y, 0, Y + h, '#e9a45a', '#c9813a'); g.fill(); } g.restore();
  }
  function pond(g, x, y) {
    g.save(); g.translate(x, y); oval(g, 0, 1, 30, 15, '#4f8f3a'); oval(g, 0, 0, 29, 14, '#c9c2b0'); oval(g, 0, 1, 25.5, 11.5, lin(g, 0, -11, 0, 12, '#2f9fd6', '#7fe0f4'));
    g.strokeStyle = 'rgba(255,255,255,.7)'; g.lineWidth = 1; ell(g, 9, 4, 8, 2.6); g.stroke(); oval(g, -14, 4, 5, 2.6, '#3fa048'); disc(g, -14, 2.6, 2, '#ff9ac4');
    oval(g, 6, 0, 7, 4.4, '#ffd63a'); disc(g, 1.5, -5, 4, '#ffdf55'); oval(g, -2.6, -4.4, 2.3, 1.2, '#ff8a1e'); disc(g, .6, -6, .8, '#222'); oval(g, 8, -1, 4, 2.4, '#f2b81e', .3); g.restore();
  }
  function parasol(g, x, y) {
    g.save(); g.translate(x, y); softOval(g, 6, 5, 34, 12, .32, THEMES[2].shade); g.save(); g.transform(1, .12, -.5, .6, 4, 4); rr(g, -12, -8, 34, 17, 2); g.fillStyle = '#fff'; g.fill(); g.fillStyle = '#35b6e8'; for (let i = 0; i < 4; i++) g.fillRect(-9 + i * 8, -8, 4, 17); g.restore();
    g.strokeStyle = '#f4f0e8'; g.lineWidth = 2.6; g.lineCap = 'round'; g.beginPath(); g.moveTo(-5, 3); g.lineTo(-1, -40); g.stroke(); g.translate(-1, -24); g.rotate(.1);
    for (let i = 0; i < 6; i++) { const a = -27 + i * 9, b = a + 9; g.beginPath(); g.moveTo(0, -23); g.quadraticCurveTo(a * .95, -19, a, 0); g.quadraticCurveTo((a + b) / 2, 4, b, 0); g.quadraticCurveTo(b * .95, -19, 0, -23); g.fillStyle = i % 2 ? '#fff6ee' : '#ff5a50'; g.fill(); }
    g.beginPath(); g.moveTo(0, -23); g.quadraticCurveTo(26, -19, 27, 0); g.lineTo(10, 2); g.quadraticCurveTo(13, -14, 0, -23); g.fillStyle = 'rgba(120,20,40,.16)'; g.fill(); disc(g, 0, -24, 2.4, '#ffd23a'); g.restore();
  }
  function castle(g, x, y) {
    g.save(); g.translate(x, y); softOval(g, 2, 5, 29, 9, .32, THEMES[2].shade); const t = (X, Y, w, h) => { g.beginPath(); g.moveTo(X - w, Y); g.lineTo(X - w * .8, Y - h); for (let i = 0; i < 3; i++) { const a = X - w * .8 + i * w * .64; g.lineTo(a, Y - h - 4); g.lineTo(a + w * .32, Y - h - 4); g.lineTo(a + w * .32, Y - h); if (i < 2) g.lineTo(a + w * .64, Y - h); } g.lineTo(X + w, Y); g.quadraticCurveTo(X, Y + 5, X - w, Y); g.fillStyle = lin(g, X - w, 0, X + w, 0, '#ffe09a', '#e9b65e', '#c48a3a'); g.fill(); };
    t(0, -4, 10, 21); t(-14, 3, 9, 14); t(14, 3, 9, 14); rr(g, -4, -6, 8, 11, 4); g.fillStyle = '#8f5c22'; g.fill(); g.strokeStyle = '#8a5a2a'; g.lineWidth = 1.3; g.beginPath(); g.moveTo(0, -28); g.lineTo(0, -42); g.stroke(); poly(g, [[0, -42], [11, -38.5], [0, -35]]); g.fillStyle = '#ff4a5e'; g.fill(); g.restore();
  }
  function snowman(g, x, y) {
    g.save(); g.translate(x, y); softOval(g, 2, 4, 23, 8, .35, THEMES[3].shade); const b = (Y, r) => { disc(g, 0, Y, r, '#a9c3e0'); disc(g, -.6, Y - .8, r - .9, radial(g, -r * .3, Y - r * .4, r * 1.5, '#ffffff', '#f4f9ff', '#b9d0ea')); };
    g.strokeStyle = '#6a4226'; g.lineWidth = 2; g.lineCap = 'round'; g.beginPath(); g.moveTo(-9, -19); g.lineTo(-20, -28); g.moveTo(9, -19); g.lineTo(20, -27); g.stroke(); b(-6, 13); b(-22, 10); b(-35, 8);
    rr(g, -8, -31, 16, 4.4, 2); g.fillStyle = '#e4283c'; g.fill(); rr(g, 2, -29, 4.4, 11, 1.6); g.fillStyle = '#c41a30'; g.fill(); for (const X of [-3, 3]) disc(g, X, -37, 1.2, '#222'); poly(g, [[0, -35.6], [8, -33.8], [0, -33]]); g.fillStyle = '#ff8a1e'; g.fill();
    for (const Y of [-22, -17, -8]) disc(g, 0, Y, 1.2, '#333'); rr(g, -9, -43.5, 18, 3, 1.5); g.fillStyle = '#2b2f48'; g.fill(); rr(g, -6, -53, 12, 10.5, 2); g.fillStyle = lin(g, -6, 0, 6, 0, '#4a5072', '#23263c'); g.fill(); g.fillStyle = '#e4283c'; g.fillRect(-6, -46.5, 12, 2.6); g.restore();
  }
  function lamp(g, x, y) {
    g.save(); g.translate(x, y); softOval(g, 1, 4, 14, 5, .35, THEMES[3].shade); disc(g, 0, -42, 27, radial(g, 0, -42, 27, 'rgba(255,214,110,.75)', 'rgba(255,220,140,.22)', 'rgba(255,220,140,0)'));
    g.fillStyle = lin(g, -4, 0, 4, 0, '#5d6a8c', '#2c3452'); rr(g, -6, -2, 12, 6, 2); g.fill(); rr(g, -2, -34, 4, 34, 1); g.fill(); poly(g, [[-5, -34], [5, -34], [7.5, -48], [-7.5, -48]]); g.fillStyle = lin(g, 0, -48, 0, -34, '#fff6c8', '#ffc74a'); g.fill(); g.strokeStyle = '#2c3452'; g.lineWidth = 1.6; g.stroke();
    poly(g, [[-9, -48], [9, -48], [0, -56]]); g.fillStyle = '#2c3452'; g.fill(); g.beginPath(); g.moveTo(-9, -49); g.quadraticCurveTo(0, -61, 9, -49); g.quadraticCurveTo(0, -52, -9, -49); g.fillStyle = '#fff'; g.fill(); g.restore();
  }
  function bit(g, x, y, k, th, R) { // kleine Streuteile am Boden
    g.save(); g.translate(x, y); g.scale(k, k); const v = R(), sh = THEMES[th].shade;
    if (th === 0) { softOval(g, 0, 3.4, 9, 3.6, .3, sh); g.rotate(v * .8 - .4); const c = ['#ffe3e4', '#f9d3e2', '#ffeede'][v * 3 | 0]; oval(g, 0, 1.2, 7.4, 4, mix(c, '#d58a9c', .45)); oval(g, -3.2, -.2, 4.6, 3.3, c, .4); oval(g, 3.4, -.3, 4.6, 3.1, c, -.4); oval(g, 0, -2, 4.4, 3.3, mix(c, '#ffffff', .5)); oval(g, 0, .8, 3, 1.7, mix(c, '#ffffff', .7)); }
    else if (th === 1) {
      if (v < .55) { g.strokeStyle = v < .3 ? '#4f9f3a' : '#64b848'; g.lineWidth = 1.7; g.lineCap = 'round'; for (const a of [-5, -2, 1.5, 5]) { g.beginPath(); g.moveTo(a * .45, 3); g.quadraticCurveTo(a * .6, -2, a, -5 + Math.abs(a) * .4); g.stroke(); } }
      else { softOval(g, 0, 2.5, 6.5, 3, .28, sh); const c = ['#ffffff', '#ffe04a', '#ff9ac4', '#c9a4ff'][(v - .55) * 8.8 | 0]; for (let i = 0; i < 5; i++) disc(g, Math.cos(i * TAU / 5 - 1.57) * 3, Math.sin(i * TAU / 5 - 1.57) * 2.7, 2.3, c); disc(g, 0, 0, 1.8, c === '#ffe04a' ? '#ff9a2a' : '#ffc928'); }
    } else if (th === 2) {
      softOval(g, 0, 2.5, 8, 3.4, .28, sh);
      if (v < .35) { g.rotate(v * 9); g.beginPath(); for (let i = 0; i < 10; i++) { const a = i * TAU / 10, r = i % 2 ? 2.9 : 7.4; g.lineTo(Math.cos(a) * r, Math.sin(a) * r); } g.closePath(); g.lineJoin = 'round'; g.strokeStyle = g.fillStyle = '#ff8a5c'; g.lineWidth = 2.4; g.stroke(); g.fill(); for (let i = 0; i < 5; i++) disc(g, Math.cos(i * TAU / 5) * 3.6, Math.sin(i * TAU / 5) * 3.6, .9, '#ffd0a8'); }
      else if (v < .7) { g.rotate(v * 4 - 2); g.beginPath(); g.moveTo(0, 5); g.lineTo(-6.5, -1.5); g.quadraticCurveTo(0, -9, 6.5, -1.5); g.closePath(); g.fillStyle = v < .52 ? '#ffc3c8' : '#fff0dc'; g.fill(); g.strokeStyle = 'rgba(170,90,80,.55)'; g.lineWidth = .9; g.beginPath(); for (const a of [-3.5, 0, 3.5]) { g.moveTo(0, 4.5); g.lineTo(a, -3.6); } g.stroke(); }
      else { oval(g, 0, 0, 5, 3.2, '#c9a77a'); oval(g, -.8, -.9, 3.3, 1.8, '#eed7ae'); }
    } else { softOval(g, 1, 3, 11, 4, .25, sh); oval(g, 0, .8, 9, 4, '#bcd3ec'); oval(g, -1, 0, 8.2, 3.6, '#ffffff'); oval(g, 4.5, 1, 4.5, 2.4, '#f2f8ff'); if (v < .4) { g.strokeStyle = '#8fb8e6'; g.lineWidth = .9; g.translate(0, -9); g.beginPath(); for (let i = 0; i < 3; i++) { const a = i * TAU / 6; g.moveTo(-Math.cos(a) * 4, -Math.sin(a) * 4); g.lineTo(Math.cos(a) * 4, Math.sin(a) * 4); } g.stroke(); } }
    g.restore();
  }

  const KERB = 5.5, ROAD = 87;
  // Strassenfläche, um e nach aussen vergrössert
  function roads(g, V, e) {
    g.lineCap = 'butt'; g.lineJoin = 'round'; g.lineWidth = ROAD + 2 * e;
    for (const m of [0, 1]) { // Zufahrten
      g.save(); if (m) { g.translate(592, 0); g.scale(-1, 1); }
      const d = Math.max(0, -60 - (V.y0 - 60)); g.beginPath(); g.moveTo(30 - d * .0526, -60 - d); g.lineTo(30, -60); g.bezierCurveTo(40, 130, 55, 262, 134, 284); g.lineTo(190, 293); g.stroke(); g.restore();
    }
    g.beginPath(); g.arc(238, 295, 53, Math.PI / 2, -Math.PI / 2); g.arc(354, 295, 53, -Math.PI / 2, Math.PI / 2); g.closePath(); g.stroke(); g.fill();
    g.fillRect(246 - e, 360, 103 + 2 * e, 60);                     // Tor
    const x0 = V.x0 - 40, x1 = V.x1 + 40;                          // Parkstrasse mit Abschrägung
    g.beginPath(); g.moveTo(x0, 563 + e); g.lineTo(x0, 482 - e); g.lineTo(-44 - e * .4, 482 - e);
    g.arcTo(-36, 482 - e, 52 - e * .4, 402 - e, 20); g.arcTo(58 - e * .4, 402 - e, 246, 402 - e, 16);
    g.lineTo(296, 402 - e); g.lineTo(540 + e * .4, 402 - e); g.arcTo(540 + e * .4, 402 - e, 628, 482 - e, 16); g.arcTo(628, 482 - e, 700, 482 - e, 20); g.lineTo(x1, 482 - e); g.lineTo(x1, 563 + e); g.closePath(); g.fill();
  }
  const ISLAND = [[247, 281], [345, 281], [364, 309], [228, 309]];
  const LOTX = [-64, 656]; // seitliche Grünstreifen auf breiten Bildschirmen

  function scene(ctx, view, theme = 0) {
    const th = ((theme % 4) + 4) % 4, T = THEMES[th], V = view, s = Math.min(4, Math.max(1, scaleOf(ctx))), g = ctx;
    const X0 = V.x0 - 2, X1 = V.x1 + 2, Y0 = V.y0 - 2, Y1 = V.y1 + 2, VW = X1 - X0, VH = Y1 - Y0;
    g.save(); g.beginPath(); g.rect(X0, Y0, VW, VH); g.clip();
    // Boden
    g.fillStyle = lin(g, 0, 0, 0, 560, ...T.g); g.fillRect(X0, Y0, VW, VH);
    const R = rng(77 + th * 13);
    const px = VW * VH;
    for (let i = 0; i < px / 5200; i++) { // wolkige Flecken, leicht schräg
      const x = X0 + R() * VW, y = Y0 + R() * VH, r = 30 + R() * 90, c = T.spot[i % 2]; g.save(); g.translate(x, y); g.rotate(-.5); g.scale(1, .32); disc(g, 0, 0, r, radial(g, 0, 0, r, rgba(c, .17), rgba(c, .1), rgba(c, 0))); g.restore();
    }
    for (let i = 0; i < px / 260; i++) { g.fillStyle = rgba(T.spot[i % 2], .1 + R() * .22); ell(g, X0 + R() * VW, Y0 + R() * VH, .6 + R() * 1.7, .5 + R() * .8, -.4); g.fill(); }
    // Streuteile: im Spielbereich feste Plätze, aussen zufällig
    for (const [x, y] of [[157, 15], [130, 48], [218, 54], [317, 46], [352, 62], [307, 80], [465, 87], [113, 102], [408, 102], [404, 132], [477, 146], [149, 163], [325, 163], [237, 183], [432, 216], [172, 236], [499, 50], [250, 24], [385, 22], [190, 128], [22, 232], [584, 226], [60, 385], [535, 385], [452, 372], [190, 380], [420, 22]]) bit(g, x, y, (th ? .95 : .78) + R() * .25, th, R);
    const out = [];
    const ox = (a, b, n) => { for (let i = 0; i < n; i++) out.push([a + R() * (b - a), Y0 + R() * VH]); };
    if (X0 < -40) ox(X0, -40, (-40 - X0) * VH / 9000); if (X1 > 632) ox(632, X1, (X1 - 632) * VH / 9000); if (Y0 < -20) ox(90, 500, -Y0 / 14);
    for (const [x, y] of out) { if (x > 80 && x < 510 && y > -8) continue; bit(g, x, y, .9 + R() * .4, th, R); }

    // Strassen und Randsteine über Masken
    const MY1 = 640, mw = VW + 20, mh = MY1 - Y0 + 10, mk = fn => { const c = canvas(mw * s, mh * s), q = c.getContext('2d'); q.scale(s, s); q.translate(10 - X0, 10 - Y0); q.fillStyle = q.strokeStyle = '#000'; fn(q); return c; };
    const road = mk(q => { roads(q, V, 0); });
    const ring = mk(q => { roads(q, V, KERB); q.globalCompositeOperation = 'destination-out'; roads(q, V, 0); q.globalCompositeOperation = 'source-over'; roundPoly(q, ISLAND, 11); q.fill(); q.globalCompositeOperation = 'destination-out'; const I = ISLAND; roundPoly(q, [[I[0][0] + 4, I[0][1] + KERB], [I[1][0] - 4, I[1][1] + KERB], [I[2][0] - 9, I[2][1] - KERB], [I[3][0] + 9, I[3][1] - KERB]], 7); q.fill(); });
    const lay = (c, dx, dy) => g.drawImage(c, X0 - 10 + dx, Y0 - 10 + dy, c.width / s, c.height / s);
    const fillMask = (c, f) => { const q = c.getContext('2d'); q.globalCompositeOperation = 'source-in'; q.fillStyle = f(q); q.fillRect(X0 - 10, Y0 - 10, mw, mh); return c; };
    fillMask(road, q => { const k = lin(q, 0, 0, 0, 563, '#696979', '#67677a'); k.addColorStop(.7, '#666677'); k.addColorStop(.99, '#73758a'); return k; });
    lay(road, 0, 0);
    // feiner Asphaltglanz
    for (let i = 0; i < 260 + VW / 2; i++) { const x = X0 + R() * VW, y = 405 + R() * 155; if ((x < 0 || x > 592) && y < 490) continue; if (x > -30 && x < 622 && (x < 50 || x > 542) && y < 470) continue; g.fillStyle = R() < .5 ? 'rgba(255,255,255,.05)' : 'rgba(20,20,45,.07)'; circ(g, x, y, .6 + R() * 1); g.fill(); }
    // Inselboden
    g.save(); roundPoly(g, ISLAND, 11); g.clip(); g.fillStyle = lin(g, 0, 281, 0, 309, mix(T.isl, T.spot[0], .3), T.isl); g.fillRect(220, 275, 150, 40); bit(g, 270, 297, .62, th, R); bit(g, 318, 296, .7, th, R); g.restore();
    // Randstein: Schatten, dunkle Flanke, helle Oberseite mit Glanzkante
    g.save(); g.shadowColor = 'rgba(28,22,50,.55)'; g.shadowBlur = 5 * s; g.shadowOffsetY = 4 * s; lay(fillMask(ring, () => '#8c8ca4'), 0, 1); g.restore();
    lay(ring, 0, 3.2); lay(ring, 0, 1.8);
    lay(fillMask(ring, () => '#f6f6ff'), 0, 0); lay(fillMask(ring, () => '#dadaec'), 0, .9);

    // Parkplatz
    const yL = 571, x0 = V.x0 < LOTX[0] ? LOTX[0] : X0 - 30, x1 = V.x1 > LOTX[1] ? LOTX[1] : X1 + 30, yB = Y1 + 40;
    const lotPath = e => { rr(g, x0 - e, yL - e, x1 - x0 + 2 * e, yB - yL + 2 * e, [20, 20, 0, 0].map(v => v ? v + e : 0)); };
    if (V.x0 < LOTX[0] || V.x1 > LOTX[1]) { g.save(); g.shadowColor = 'rgba(28,22,50,.45)'; g.shadowBlur = 5 * s; g.shadowOffsetY = 3 * s; lotPath(KERB); g.fillStyle = '#8c8ca4'; g.fill(); g.restore(); lotPath(KERB); g.fillStyle = '#dfdff0'; g.fill(); }
    lotPath(0); g.fillStyle = lin(g, 0, yL, 0, 1280, '#d3d7ef', '#cdd0e6', '#c3c5da', '#b9bbd1'); g.fill();
    g.save(); lotPath(0); g.clip();
    for (let i = 0; i < 60; i++) { const x = x0 + R() * (x1 - x0), y = yL + R() * (Y1 - yL), r = 50 + R() * 110; disc(g, x, y, r, radial(g, x, y, r, i % 2 ? 'rgba(255,255,255,.07)' : 'rgba(120,120,175,.05)', 'rgba(200,200,230,0)')); }
    for (let i = 0; i < 1400; i++) { g.fillStyle = i % 2 ? 'rgba(255,255,255,.16)' : 'rgba(110,110,160,.1)'; circ(g, x0 + R() * (x1 - x0), yL + R() * (Y1 - yL), .5 + R() * .8); g.fill(); }
    g.fillStyle = lin(g, 0, yL, 0, yL + 13, 'rgba(88,90,130,.55)', 'rgba(110,112,150,.16)', 'rgba(120,120,160,0)'); g.fillRect(x0, yL, x1 - x0, 13); g.restore();
    // Kante zwischen Strasse und Parkplatz
    g.fillStyle = 'rgba(40,40,66,.28)'; g.fillRect(X0, 560, VW, 3); g.fillStyle = lin(g, 0, 563, 0, 569, '#f4f4ff', '#dcdef0'); g.fillRect(X0, 563, VW, 6); g.fillStyle = '#a3a5bf'; g.fillRect(X0, 569, VW, 2.6);

    // Dekoration, von hinten nach vorne
    const items = []; const add = (y, f) => items.push([y, f]);
    add(366, () => tree(g, -2, 372, .98, th, 5)); add(404, () => tree(g, 590, 404, 1.12, th, 9)); add(408, () => rock(g, 5, 412, 1.05, th)); add(386, () => rock(g, 55, 383, .5, th));
    add(372, () => [fountain, pond, castle, snowman][th](g, [105, 102, 106, 108][th], [368, 374, 374, 378][th]));
    add(380, () => { if (th === 1) { g.save(); g.translate(494, 382); g.scale(.72, .72); bench(g, 0, 0); g.restore(); } else [lantern, 0, parasol, lamp][th](g, 494, 382); });
    const sideItems = (a, b) => { // Gärten links und rechts auf breiten Bildschirmen
      if (b - a < 30) return; const put2 = (ya, yb, n) => { const done = []; for (let i = 0; i < n * 6 && done.length < n; i++) { const x = a + R() * (b - a), y = ya + R() * (yb - ya); if (done.some(p => Math.hypot((p[0] - x), (p[1] - y) * 1.25) < 78)) continue; done.push([x, y]); const v = R(), sd = 100 + i * 7 + (x | 0);
        add(y, v < .5 ? () => tree(g, x, y, .9 + v * .6, th, sd) : v < .78 ? () => bush(g, x, y, 1 + v * .3, th, sd) : v < .9 ? () => rock(g, x, y, .6 + v * .5, th) : () => [lantern, pond, parasol, lamp][th](g, x, y)); } };
      put2(Y0 + 30, 468, (b - a) * (468 - Y0) / 15000); put2(688, Y1 + 70, (b - a) * (Y1 - 620) / 15000); };
    sideItems(X0 - 30, -60); sideItems(652, X1 + 30);
    // unter der Strasse: Abstand zum Parkplatz halten
    items.sort((a, b) => a[0] - b[0]);
    g.save(); g.beginPath(); g.rect(X0, Y0, VW, 482 - KERB - Y0 + 8); g.rect(X0, 574, Math.max(0, x0 - KERB - X0), VH); g.rect(x1 + KERB, 574, Math.max(0, X1 - x1), VH); g.clip();
    for (const [, f] of items) f(); g.restore();
    g.restore();
  }

  window.Art = { PAL, FONT, scene, slot, vehicle, person, uiButton, smoke, heli };
})();
