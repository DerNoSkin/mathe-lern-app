/* Hauptmenü: komplett mit Canvas-Vektoren gezeichnet. window.MenuScene = {draw, playButton, gearButton}
   Logische Fläche 592 x 1280, sichtbarer Bereich (view) darf grösser sein. Statisches liegt auf Zwischen-Canvases. */
(function () {
  const FONT = '"Baloo 2", system-ui, sans-serif';
  const TAU = Math.PI * 2;
  // Kamera: Fluchtpunkt (VX,VY), Bodenpunkt (X,Z) -> s = F/Z, Kamerahöhe 1000
  const VX = 330, VY = 250, F = 800;
  const P = (X, Y, Z) => { const s = F / Z; return [VX + s * X, VY + s * (1000 - Y)]; };
  const NAV = 1168;
  const btn = { x: 158, y: 908, w: 276, h: 144 };
  const gear = { x: 520, y: 42, w: 54, h: 54 };

  /* ---------- kleine Helfer ---------- */
  function rng(seed) { return () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647; }; }
  function lin(c, x0, y0, x1, y1, ...st) {
    const g = c.createLinearGradient(x0, y0, x1, y1);
    st.forEach((s, i) => g.addColorStop(st.length > 1 ? i / (st.length - 1) : 0, s)); return g;
  }
  function rad(c, x, y, r, ...st) {
    const g = c.createRadialGradient(x, y, 0, x, y, r);
    st.forEach((s, i) => g.addColorStop(i / (st.length - 1), s)); return g;
  }
  function rr(c, x, y, w, h, r) { c.beginPath(); c.roundRect(x, y, w, h, r); }
  function poly(c, pts) { c.beginPath(); pts.forEach((p, i) => i ? c.lineTo(p[0], p[1]) : c.moveTo(p[0], p[1])); c.closePath(); }
  function fillPoly(c, pts, f) { poly(c, pts); c.fillStyle = f; c.fill(); }
  function line(c, pts, col, w) { c.beginPath(); pts.forEach((p, i) => i ? c.lineTo(p[0], p[1]) : c.moveTo(p[0], p[1])); c.strokeStyle = col; c.lineWidth = w; c.stroke(); }
  function circ(c, x, y, r, f) { c.beginPath(); c.arc(x, y, r, 0, TAU); c.fillStyle = f; c.fill(); }
  function ell(c, x, y, rx, ry, f, rot = 0) { c.beginPath(); c.ellipse(x, y, rx, ry, rot, 0, TAU); c.fillStyle = f; c.fill(); }
  function softShadow(c, x, y, rx, ry, a, col = '38,28,78') {
    c.save(); c.translate(x, y); c.scale(1, ry / rx);
    circ(c, 0, 0, rx, rad(c, 0, 0, rx, `rgba(${col},${a})`, `rgba(${col},${a * 0.8})`, `rgba(${col},0)`)); c.restore();
  }
  function glow(c, col, blur, dy, k) { c.shadowColor = col; c.shadowBlur = blur * k; c.shadowOffsetY = dy * k; }
  function noGlow(c) { c.shadowColor = 'transparent'; c.shadowBlur = 0; c.shadowOffsetY = 0; }
  function fit(c, txt, size, max) { c.font = `800 ${size}px ${FONT}`; return Math.min(size, size * max / c.measureText(txt).width); }
  function label(c, txt, x, y, size, stroke, sw, drop) {
    c.font = `800 ${size}px ${FONT}`; c.textAlign = 'center'; c.textBaseline = 'alphabetic'; c.lineJoin = 'round';
    c.strokeStyle = stroke; c.lineWidth = sw;
    if (drop) c.strokeText(txt, x, y + drop);
    c.strokeText(txt, x, y); c.fillStyle = '#fff'; c.fillText(txt, x, y);
  }

  /* ---------- Zwischenspeicher ---------- */
  let cache = new Map(), cacheKey = '', K = 1;
  if (document.fonts && document.fonts.addEventListener) document.fonts.addEventListener('loadingdone', () => { cacheKey = ''; });
  function sprite(name, x, y, w, h, fn, mul = 1) {
    let s = cache.get(name);
    if (!s) {
      const k = K * mul, cv = document.createElement('canvas');
      cv.width = Math.max(1, Math.ceil(w * k)); cv.height = Math.max(1, Math.ceil(h * k));
      const c = cv.getContext('2d'); c.scale(k, k); c.translate(-x, -y); fn(c, k);
      s = { cv, x, y, w: cv.width / k, h: cv.height / k }; cache.set(name, s);
    }
    return s;
  }
  const put = (ctx, s) => ctx.drawImage(s.cv, s.x, s.y, s.w, s.h);
  // Ebene in Gerätepixeln: wird 1:1 kopiert und bleibt dadurch scharf
  function layer(ctx, name, r, fn, split) {
    const m = ctx.getTransform(); let s = cache.get(name);
    if (!s) {
      const ox = Math.floor(m.e + r.x0 * m.a), oy = Math.floor(m.f + r.y0 * m.d);
      const cv = document.createElement('canvas');
      cv.width = Math.ceil(m.e + r.x1 * m.a) - ox; cv.height = Math.ceil(m.f + r.y1 * m.d) - oy;
      const c = cv.getContext('2d'); c.setTransform(m.a, 0, 0, m.d, m.e - ox, m.f - oy); fn(c, m.a);
      s = [{ cv, ox, oy }]; cache.set(name, s);
      if (split) { // ab hier ist das Bild deckend: eigenes Canvas ohne Alpha ist schneller zu kopieren
        const cut = Math.ceil(m.f + split * m.d) - oy;
        s = [[0, cut, true], [cut, cv.height, false]].map(([a, b, alpha]) => { const n = document.createElement('canvas'); n.width = cv.width; n.height = Math.max(1, b - a); n.getContext('2d', { alpha }).drawImage(cv, 0, -a); return { cv: n, ox, oy: oy + a }; });
        cv.width = 1; cache.set(name, s);
      }
    }
    ctx.save(); ctx.setTransform(1, 0, 0, 1, 0, 0); for (const p of s) ctx.drawImage(p.cv, p.ox, p.oy); ctx.restore();
  }

  /* ---------- Hintergrund ---------- */
  function cloud(c, x, y, s) {
    c.save(); c.translate(x, y); c.scale(s, s);
    const b = [[-78, -8, 24], [-46, -26, 34], [0, -46, 48], [44, -26, 36], [80, -8, 24]];
    c.beginPath(); b.forEach(([a, d, r]) => { c.moveTo(a + r, d); c.arc(a, d, r, 0, TAU); }); c.roundRect(-102, -22, 206, 38, 19);
    c.fillStyle = lin(c, 0, -94, 0, 18, '#ffffff', '#f4faff', '#bcdaf8'); c.fill();
    c.clip(); b.forEach(([a, d, r]) => circ(c, a - r * .12, d + r * .16, r, rad(c, a + r * .1, d - r * .2, r * 1.3, 'rgba(255,255,255,0)', 'rgba(190,218,248,.12)', 'rgba(150,192,240,.3)')));
    b.forEach(([a, d, r]) => circ(c, a + r * .1, d - r * .1, r * 1.02, rad(c, a + r * .2, d - r * .35, r * 1.1, 'rgba(255,255,255,.95)', 'rgba(255,255,255,.5)', 'rgba(255,255,255,0)')));
    c.fillStyle = lin(c, 0, -6, 0, 18, 'rgba(160,196,240,0)', 'rgba(150,186,236,.55)'); c.fillRect(-110, -10, 220, 30);
    c.restore();
  }

  function skyline(c, v) {
    const rows = [
      { seed: 77, base: 380, min: 46, max: 128, w: [20, 38], a: '#b3d3f5', b: '#cfe6fb', win: 'rgba(255,255,255,.28)' },
      { seed: 4242, base: 380, min: 26, max: 92, w: [22, 42], a: '#8db4e6', b: '#bcd8f5', win: 'rgba(255,255,255,.36)' }];
    for (const r of rows) {
      const R = rng(r.seed), start = -2600;
      for (let x = start; x < v.x1 + 40;) {
        const w = r.w[0] + R() * (r.w[1] - r.w[0]), h = r.min + R() * R() * (r.max - r.min) + 14, kind = R(), gap = R() * 5;
        if (x + w > v.x0) {
          const y = r.base - h;
          c.fillStyle = lin(c, 0, y, 0, r.base, r.a, r.b);
          c.beginPath();
          if (kind < .2) { c.moveTo(x, r.base); c.lineTo(x, y + 9); c.lineTo(x + w * .5, y - 6); c.lineTo(x + w, y + 9); c.lineTo(x + w, r.base); }
          else if (kind < .36) { c.roundRect(x, y, w, h, [w * .5, w * .5, 0, 0]); }
          else { c.rect(x, y, w, h); if (kind > .72) c.rect(x + w * .25, y - 8, w * .5, 8); if (kind > .88) c.rect(x + w * .47, y - 24, 2, 18); }
          c.fill();
          c.fillStyle = 'rgba(255,255,255,.22)'; c.fillRect(x + w * .62, y + 12, w * .38, h);
          c.fillStyle = r.win;
          for (let yy = y + 16; yy < r.base - 6; yy += 8) for (let xx = x + 4; xx < x + w - 5; xx += 6) if (R() > .35) c.fillRect(xx, yy, 3, 4);
        }
        x += w + gap;
      }
    }
    // Fernsehturm als Blickfang
    c.fillStyle = lin(c, 0, 190, 0, 380, '#7fa6df', '#b6d3f4');
    poly(c, [[303, 380], [307, 262], [309, 200], [311, 262], [315, 380]]); c.fill();
    ell(c, 309, 262, 12, 9, '#86ade3'); ell(c, 309, 259, 12, 4, '#d6e9fc'); ell(c, 311, 264, 7, 4, 'rgba(255,255,255,.35)');
    c.fillStyle = '#7fa6df'; c.fillRect(308.3, 178, 1.4, 30);
  }

  function bridge(c, v) {
    const deck = 338, tw = [112, 366], topY = 236;
    const A = '#b9775a', B = '#8f5448', HI = '#d99b78';
    // Auffahrt links mit Bögen
    for (let x = -30; x > v.x0 - 60; x -= 74) {
      c.fillStyle = lin(c, x - 10, 0, x + 10, 0, B, A, HI); c.fillRect(x - 9, deck, 18, 52);
      c.beginPath(); c.moveTo(x - 74, deck + 4); c.lineTo(x, deck + 4); c.lineTo(x, deck + 30); c.quadraticCurveTo(x - 10, deck + 13, x - 37, deck + 12); c.quadraticCurveTo(x - 64, deck + 13, x - 74, deck + 30); c.fillStyle = '#a5664f'; c.fill();
    }
    // Seile
    const cab = (x) => {
      if (x < tw[0]) { const u = (x + 30) / (tw[0] + 30); return deck - 6 - (deck - topY - 14) * u * u; }
      if (x < tw[1]) { const u = (x - tw[0]) / (tw[1] - tw[0]) * 2 - 1; return deck - 14 - (deck - topY - 22) * u * u; }
      const u = Math.max(0, 1 - (x - tw[1]) / 142); return deck - 6 - (deck - topY - 14) * u * u;
    };
    c.lineCap = 'round';
    for (const off of [5, 0]) {
      const col = off ? '#a8705f' : '#c98a6e';
      c.beginPath(); for (let x = -30; x <= 508; x += 4) c[x === -30 ? 'moveTo' : 'lineTo'](x, cab(x) - off); c.strokeStyle = col; c.lineWidth = off ? 1.6 : 2.6; c.stroke();
      c.beginPath(); for (let x = -18; x <= 500; x += 11) { c.moveTo(x + off, cab(x) - off); c.lineTo(x + off, deck); } c.lineWidth = .9; c.globalAlpha = .75; c.stroke(); c.globalAlpha = 1;
    }
    // Pylone
    for (const x of tw) {
      const w = 46, x0 = x - w / 2;
      c.fillStyle = lin(c, x0, 0, x0 + w, 0, '#8d5248', '#b87459');
      c.fillStyle = lin(c, x0, 0, x0 + w, 0, '#8d5248', '#b87459', '#d99a76');
      c.beginPath(); c.rect(x0, topY, w, 158);
      for (const ax of [x0 + 8, x0 + 26]) for (const [ay, ah] of [[topY + 18, 76], [deck + 14, 60]]) {
        c.moveTo(ax, ay + ah); c.lineTo(ax, ay + 12); c.quadraticCurveTo(ax + 1, ay + 4, ax + 6, ay); c.quadraticCurveTo(ax + 11, ay + 4, ax + 12, ay + 12); c.lineTo(ax + 12, ay + ah); c.closePath();
      }
      c.fill('evenodd');
      c.fillStyle = '#e8b08b'; rr(c, x0 - 4, topY - 6, w + 8, 9, 2); c.fill();
      c.fillStyle = '#a2604f'; c.fillRect(x0 - 2, topY + 3, w + 4, 3);
      c.fillStyle = '#c98a6b'; rr(c, x0 - 5, 384, w + 10, 12, 3); c.fill();
      c.fillStyle = 'rgba(255,225,190,.35)'; c.fillRect(x0 + w - 4, topY + 6, 3, 145);
    }
    // Fahrbahn
    c.fillStyle = lin(c, 0, deck - 5, 0, deck + 11, '#e2a482', '#b06d55', '#87504a'); c.fillRect(v.x0 - 10, deck - 5, 560 - v.x0, 15);
    c.fillStyle = 'rgba(255,232,205,.7)'; c.fillRect(v.x0 - 10, deck - 5, 560 - v.x0, 1.8);
    c.fillStyle = 'rgba(95,50,55,.4)'; for (let x = Math.floor(v.x0 / 12) * 12; x < 540; x += 12) c.fillRect(x, deck + 1, 1.4, 8);
  }

  function blobTree(c, x, y, s, seed = 1, trunk = true) {
    const R = rng(seed * 991 + 7); c.save(); c.translate(x, y); c.scale(s, s);
    if (trunk) {
      c.fillStyle = lin(c, -9, 0, 9, 0, '#6d4434', '#a66c48', '#c48a5c');
      c.beginPath(); c.moveTo(-11, 0); c.quadraticCurveTo(-6, -30, -7, -80); c.lineTo(7, -80); c.quadraticCurveTo(6, -30, 11, 0); c.fill();
      c.translate(0, -112);
    } else c.translate(0, -34);
    const b = [[-40, 16, 32], [38, 18, 33], [-26, -20, 36], [26, -22, 37], [0, -42, 32], [0, 12, 42]].map(([a, d, r]) => [a + R() * 8 - 4, d + R() * 8 - 4, r]);
    c.beginPath(); b.forEach(([a, d, r]) => { c.moveTo(a + r, d + 4); c.arc(a, d + 4, r, 0, TAU); }); c.fillStyle = '#237a4b'; c.fill();
    c.save(); c.clip();
    b.forEach(([a, d, r]) => circ(c, a, d, r, rad(c, a + r * .35, d - r * .45, r * 1.25, '#a5e65f', '#58c552', 'rgba(44,148,76,.9)')));
    for (let i = 0; i < 34; i++) { const q = b[i % 6], an = R() * TAU, d = R() * q[2] * .8; ell(c, q[0] + Math.cos(an) * d, q[1] + Math.sin(an) * d, 4.5, 2.6, R() > .45 ? 'rgba(214,250,140,.42)' : 'rgba(25,105,65,.24)', an); }
    c.restore(); c.restore();
  }

  function edge(R, Zc, Xend, x) { // Strassenrand: gerade, dann Linkskurve, dann am Fluss entlang
    const p = [[x, 560], [x, 1000], [x, 1600], [x, Zc]];
    for (let i = 1; i <= 24; i++) { const a = i / 24 * Math.PI / 2; p.push([-1400 + R * Math.cos(a), Zc + R * Math.sin(a)]); }
    p.push([Xend, Zc + R]); return p;
  }
  const ground = pts => pts.map(([X, Z]) => P(X, 0, Z));
  const roadEdge = off => edge(1100 + off, 2300, -14000, -300 + off); // off 0 = linker Rand, 600 = rechter Rand

  function groundPlane(c, v) {
    const yb = v.y1 + 20;
    c.fillStyle = lin(c, 0, 420, 0, 1250, '#fbe3bd', '#f4cfa2', '#eab98c'); c.fillRect(v.x0, 428, v.x1 - v.x0, yb - 428);
    // Gehwegplatten in Perspektive
    const R = rng(99), dz = 170, dx = 190;
    for (let Z = 600, r = 0; Z < 4500; Z += dz, r++) {
      const sN = F / Z, sF = F / (Z + dz), y0 = VY + sF * 1000, y1 = VY + sN * 1000;
      if (y0 > yb) continue;
      const a = Math.floor((v.x0 - VX) / sF / dx) - 1, b = Math.ceil((v.x1 - VX) / sF / dx) + 1, o = (r % 2) * dx / 2;
      for (let i = a; i <= b; i++) {
        const X = i * dx + o, q = R();
        if (q > .5) fillPoly(c, [P(X, 0, Z), P(X + dx, 0, Z), P(X + dx, 0, Z + dz), P(X, 0, Z + dz)], q > .76 ? 'rgba(255,240,214,.34)' : 'rgba(222,156,112,.17)');
        line(c, [P(X, 0, Z), P(X, 0, Z + dz)], 'rgba(190,122,88,.42)', Math.max(.6, sN * 4.2));
        line(c, [[P(X, 0, Z)[0] + sN * 5, P(X, 0, Z)[1]], [P(X, 0, Z + dz)[0] + sF * 5, y0]], 'rgba(255,246,226,.5)', Math.max(.4, sN * 2.6));
      }
      c.fillStyle = 'rgba(190,122,88,.42)'; c.fillRect(v.x0, y1 - sN * 2, v.x1 - v.x0, Math.max(.6, sN * 4.2));
      c.fillStyle = 'rgba(255,246,226,.5)'; c.fillRect(v.x0, y1 + sN * 2.2, v.x1 - v.x0, Math.max(.4, sN * 2.6));
    }
    // Rasen links
    const lawn = [[-14000, 3120], [-1500, 3120], [-1180, 2980], [-960, 2640], [-860, 2200], [-860, 560], [-14000, 560]];
    fillPoly(c, ground(lawn.map(([X, Z]) => [X + 34, Z + 50])), '#f8e8cd');
    fillPoly(c, ground(lawn.map(([X, Z]) => [X + 30, Z])), '#d3a988');
    c.save(); poly(c, ground(lawn)); c.fillStyle = lin(c, 0, 500, 0, 1250, '#8ad85e', '#5fc04f', '#45a94b'); c.fill(); c.clip();
    for (let Z = 600, i = 0; Z < 3200; Z += 260, i++) if (i % 2) { const a = P(0, 0, Z)[1], b = P(0, 0, Z + 260)[1]; c.fillStyle = 'rgba(220,255,150,.13)'; c.fillRect(v.x0, b, v.x1 - v.x0, a - b); }
    const G = rng(5);
    for (let i = 0; i < 520; i++) {
      const Z = 640 + G() * 2450, s = F / Z, X = (v.x0 - VX) / s + G() * ((-860) - (v.x0 - VX) / s); if (X > -880) continue;
      const [x, y] = P(X, 0, Z), q = G();
      if (q < .76) line(c, [[x - 4 * s, y - 14 * s], [x, y], [x + 5 * s, y - 16 * s]], 'rgba(30,125,65,.4)', 2.4 * s);
      else { const col = ['#fff', '#ffd54a', '#ff8fc0'][i % 3]; for (let k = 0; k < 5; k++) circ(c, x + Math.cos(k * 1.256) * 6 * s, y - 8 * s + Math.sin(k * 1.256) * 5 * s, 4.6 * s, col); circ(c, x, y - 8 * s, 3.6 * s, col === '#ffd54a' ? '#f08a24' : '#ffc928'); }
    }
    c.restore();
  }

  function road(c, v) {
    const L = roadEdge(0), Rr = roadEdge(600);
    const kerbOut = ground(roadEdge(-46)).concat(ground(roadEdge(646)).reverse());
    c.save(); fillPoly(c, kerbOut.map(([x, y]) => [x, y + 3]), 'rgba(150,88,80,.35)');
    fillPoly(c, kerbOut, lin(c, 0, 440, 0, 1200, '#fff3dc', '#fbe6c8', '#f3d3ad'));
    // Fugen im Randstein
    for (const [a, b] of [[-46, 0], [600, 646]]) for (let Z = 620; Z < 2300; Z += 210) line(c, [P(-300 + a, 0, Z), P(-300 + b, 0, Z)], 'rgba(188,128,98,.6)', Math.max(.8, F / Z * 4));
    const inner = ground(L).concat(ground(Rr).reverse());
    fillPoly(c, inner, '#3f3c58');
    c.save(); poly(c, inner); c.clip();
    fillPoly(c, ground(roadEdge(12)).concat(ground(roadEdge(588)).reverse()), lin(c, 0, 440, 0, 1180, '#85829c', '#68657f', '#575470', '#4b4864'));
    // Körnung und Glanz
    const G = rng(31); for (let i = 0; i < 900; i++) { const Z = 620 + G() * 2200, s = F / Z, [x, y] = P(-290 + G() * 580, 0, Z); ell(c, x, y, 3.4 * s, 1.8 * s, G() > .5 ? 'rgba(255,255,255,.075)' : 'rgba(25,18,55,.11)'); }
    c.fillStyle = lin(c, 120, 0, 560, 0, 'rgba(255,226,196,0)', 'rgba(255,226,196,.12)', 'rgba(255,226,196,0)'); c.fillRect(0, 440, 640, 800);
    // Seitenlinien
    const band = (a, b, col) => fillPoly(c, ground(roadEdge(a)).concat(ground(roadEdge(b)).reverse()), col);
    band(52, 74, '#f6e6d3'); band(526, 548, '#f6e6d3');
    c.restore(); c.restore();
  }

  function awning(c, X, Z0, Z1, Y, out, drop, cols, n) { // Markise an der Strassenfront
    for (let i = 0; i < n; i++) {
      const a = Z0 + (Z1 - Z0) * i / n, b = Z0 + (Z1 - Z0) * (i + 1) / n, col = cols[i % 2];
      fillPoly(c, [P(X, Y, a), P(X, Y, b), P(X - out, Y - drop, b), P(X - out, Y - drop, a)], col[0]);
      const p = P(X - out, Y - drop, a), q = P(X - out, Y - drop, b), p2 = P(X - out, Y - drop - 46, a), q2 = P(X - out, Y - drop - 46, b);
      c.beginPath(); c.moveTo(...p); c.lineTo(...q); c.lineTo(...q2); c.quadraticCurveTo((p2[0] + q2[0]) / 2, (p2[1] + q2[1]) / 2 + (p[0] - q[0]) * .9, ...p2); c.closePath(); c.fillStyle = col[1]; c.fill();
    }
  }
  function house(c, o) { // Strassenfront bei X, von Zn (nah) bis Zf (fern)
    const { X, Zn, Zf, H, wall, trim, glass = ['#4f83c4', '#9fdcf6'] } = o;
    const q = (Y0, Y1, a, b, dx = 0) => [P(X - dx, Y0, a), P(X - dx, Y0, b), P(X - dx, Y1, b), P(X - dx, Y1, a)];
    const xn = P(X, 0, Zn)[0], xf = P(X, 0, Zf)[0], grad = (a, b) => lin(c, xf, 0, xn, 0, a, b);
    fillPoly(c, q(0, H, Zn, Zf), grad(wall[0], wall[1]));
    fillPoly(c, q(0, 46, Zn, Zf), 'rgba(90,40,60,.28)');
    fillPoly(c, q(480, 512, Zn, Zf, 16), trim[0]); fillPoly(c, q(466, 480, Zn, Zf, 6), 'rgba(100,40,50,.25)');
    const L = Zf - Zn, n = o.n || 3;
    for (let fl = 0; 590 + fl * 330 + 220 < H; fl++) for (let i = 0; i < n; i++) {
      const a = Zn + L * (i + .24) / n, b = Zn + L * (i + .76) / n, y = 590 + fl * 330;
      fillPoly(c, q(y - 22, y + 232, a - 22, b + 22, 8), trim[0]);
      fillPoly(c, q(y, y + 210, a, b, 8), lin(c, 0, P(X, y + 210, a)[1], 0, P(X, y, a)[1], glass[1], glass[0]));
      const m = (a + b) / 2; fillPoly(c, [P(X - 8, y + 210, a), P(X - 8, y + 210, m), P(X - 8, y + 60, a)], 'rgba(255,255,255,.35)');
      line(c, [P(X - 8, y, m), P(X - 8, y + 210, m)], trim[0], F / m * 12); line(c, [P(X - 8, y + 130, a), P(X - 8, y + 130, b)], trim[0], F / m * 10);
      fillPoly(c, q(y - 40, y - 14, a - 34, b + 34, 26), trim[1]);
      if (o.flowers) for (let k = 0; k < 6; k++) { const [x, yy] = P(X - 34, y - 2, a + (b - a) * k / 5), s = F / m; circ(c, x, yy, 21 * s, '#3fae58'); circ(c, x, yy - 11 * s, 12 * s, ['#ff6fa8', '#ffd24a', '#fff'][k % 3]); }
    }
    // Schaufenster
    for (let i = 0; i < n; i++) {
      const a = Zn + L * (i + .1) / n, b = Zn + L * (i + .9) / n, door = i === 1;
      fillPoly(c, q(door ? 0 : 74, 394, a, b, 6), trim[1]);
      fillPoly(c, q(door ? 12 : 92, 376, a + 20, b - 20, 8), lin(c, 0, P(X, 380, a)[1], 0, P(X, 60, a)[1], '#ffe9a8', door ? '#e59a5a' : '#8fd3ee'));
      fillPoly(c, [P(X - 8, 376, a + 40), P(X - 8, 376, a + L / n * .36), P(X - 8, 100, a + 40)], 'rgba(255,255,255,.34)');
    }
    awning(c, X, Zn + 20, Zf - 20, 440, 130, 84, o.awn, n * 4);
    // Dachgesims
    fillPoly(c, q(H - 40, H + 12, Zn, Zf, 20), 'rgba(110,50,50,.22)');
    fillPoly(c, q(H - 10, H + 56, Zn - 10, Zf, 44), grad(trim[0], trim[1])); fillPoly(c, q(H + 50, H + 70, Zn - 14, Zf, 58), '#fff6e3');
  }
  function gable(c, X, Z, H, wall, trim) { // Stirnseite, soweit sie über das Nachbarhaus ragt
    const q = (x0, Y0, Y1) => [P(x0, Y0, Z), P(X + 900, Y0, Z), P(X + 900, Y1, Z), P(x0, Y1, Z)];
    fillPoly(c, q(X, 0, H), wall); fillPoly(c, q(X, H - 44, H), 'rgba(110,50,50,.2)');
    fillPoly(c, q(X - 44, H - 10, H + 56), trim); fillPoly(c, q(X - 58, H + 50, H + 74), '#fffaf0');
  }
  function buildings(c, v, k) {
    const X = 560;
    house(c, { X, Zn: 2950, Zf: 3720, H: 1560, wall: ['#ffb255', '#f48b38'], trim: ['#ffe9c6', '#eebd8c'], awn: [['#ff6f8f', '#e44f74'], ['#fff6ec', '#f3dcd2']], n: 3, flowers: true });
    gable(c, X, 2950, 1560, '#ffbe6b', '#f6d3a4');
    house(c, { X, Zn: 2150, Zf: 2950, H: 1290, wall: ['#ffa3b4', '#ef7f9b'], trim: ['#fff1dd', '#f2c9ae'], awn: [['#8f6be8', '#7450cf'], ['#fff8ff', '#e9dcf3']], n: 3 });
    gable(c, X, 2150, 1290, '#ffb3c1', '#f8d6bd');
    house(c, { X, Zn: 1350, Zf: 2150, H: 1640, wall: ['#5fd0c8', '#37aeb4'], trim: ['#fff3da', '#ecc79c'], awn: [['#ffb43c', '#f09321'], ['#fffaf0', '#f5e2c4']], n: 3, flowers: true });
    // Eistüte als Ladenschild
    { const s = F / 2500, [x, y] = P(X - 90, 690, 2500); c.save(); c.translate(x, y); c.scale(s * 1.5, s * 1.5);
      c.strokeStyle = '#8b5a68'; c.lineWidth = 7; c.beginPath(); c.moveTo(70, -20); c.lineTo(10, -20); c.stroke();
      c.beginPath(); c.moveTo(-36, 4); c.lineTo(36, 4); c.lineTo(0, 104); c.closePath(); c.fillStyle = lin(c, -36, 0, 36, 0, '#d98a3c', '#ffc56b'); c.fill();
      c.save(); c.clip(); c.strokeStyle = 'rgba(160,90,35,.5)'; c.lineWidth = 3.5; for (let i = -6; i < 8; i++) { c.beginPath(); c.moveTo(i * 17, 0); c.lineTo(i * 17 + 60, 110); c.moveTo(i * 17, 0); c.lineTo(i * 17 - 60, 110); c.stroke(); } c.restore();
      circ(c, -18, -12, 30, rad(c, -10, -24, 40, '#ffd9ea', '#ff7fb2')); circ(c, 20, -12, 30, rad(c, 28, -24, 40, '#e6fff0', '#6fdcae')); circ(c, 1, -46, 32, rad(c, 9, -60, 44, '#fffdf2', '#ffdc86')); circ(c, 6, -80, 10, rad(c, 9, -84, 12, '#ff9a9a', '#e3263f')); c.restore(); }
    // Frontfassade (nur auf breiten Bildschirmen sichtbar)
    if (v.x1 > 660) cafe(c, v, k);
  }
  function cafe(c, v) {
    const Z = 1350, s = F / Z, x0 = P(560, 0, Z)[0], yb = P(0, 0, Z)[1], top = P(0, 1640, Z)[1], xe = v.x1 + 30, W = 236;
    c.fillStyle = lin(c, 0, top, 0, yb, '#56c9c6', '#43b9bd', '#37a6b2'); c.fillRect(x0, top, xe - x0, yb - top);
    c.fillStyle = 'rgba(255,255,255,.09)'; for (let y = top + 30, r = 0; y < yb; y += 17, r++) for (let x = x0 + (r % 2) * 20; x < xe; x += 40) c.fillRect(x, y, 38, 15);
    c.fillStyle = lin(c, x0, 0, x0 + 26, 0, '#fff6e2', '#f0cfa5'); c.fillRect(x0, top, 20, yb - top);
    c.fillStyle = 'rgba(20,70,95,.18)'; c.fillRect(x0 + 20, top, 8, yb - top);
    const fy = P(0, 500, Z)[1];
    for (let x = x0 + 58; x < xe; x += W) {
      for (const y of [fy - 210, fy - 430]) { // Fenster
        c.fillStyle = 'rgba(20,70,95,.22)'; rr(c, x - 3, y - 6, 132, 176, [66, 66, 6, 6]); c.fill();
        c.fillStyle = lin(c, x, 0, x + 120, 0, '#fff8e8', '#f2d3aa'); rr(c, x - 6, y - 12, 132, 176, [66, 66, 4, 4]); c.fill();
        c.save(); rr(c, x + 6, y, 108, 152, [54, 54, 0, 0]); c.fillStyle = lin(c, 0, y, 0, y + 152, '#4a86c9', '#a5e2f7'); c.fill(); c.clip();
        fillPoly(c, [[x + 30, y - 5], [x + 66, y - 5], [x + 2, y + 160], [x - 34, y + 160]], 'rgba(255,255,255,.28)'); fillPoly(c, [[x + 78, y - 5], [x + 90, y - 5], [x + 26, y + 160], [x + 14, y + 160]], 'rgba(255,255,255,.2)'); c.restore();
        c.fillStyle = '#fbe9cd'; c.fillRect(x + 57, y, 6, 152); c.fillRect(x + 6, y + 62, 108, 6);
        c.fillStyle = lin(c, 0, y + 152, 0, y + 184, '#b56a44', '#8d4b38'); rr(c, x - 10, y + 156, 140, 24, 5); c.fill();
        for (let i = 0; i < 9; i++) { circ(c, x + i * 15, y + 154 - (i % 2) * 5, 12, i % 2 ? '#56c25c' : '#3aa656'); } for (let i = 0; i < 8; i++) circ(c, x + 7 + i * 15, y + 148 - (i % 3) * 4, 6, ['#ff6fa8', '#ffd24a', '#ffffff'][i % 3]);
      }
      // Laden
      c.fillStyle = lin(c, x - 20, 0, x + 190, 0, '#a85f3e', '#8a4936'); rr(c, x - 24, fy + 74, W - 26, yb - fy - 74, 6); c.fill();
      const door = Math.round((x - x0 - 58) / W) % 2 === 1, gy = fy + 86;
      const pane = (px, pw, ph) => { c.save(); rr(c, px, gy, pw, ph, 5); c.fillStyle = lin(c, 0, gy, 0, gy + ph, '#ffe7a0', '#ffc977', '#eaa267'); c.fill(); c.clip(); c.fillStyle = 'rgba(130,65,55,.35)'; c.fillRect(px, gy + ph * .62, pw, 5); for (let i = 0; i < pw / 26; i++) { rr(c, px + 7 + i * 26, gy + ph * .62 - 20, 17, 20, 4); c.fill(); } fillPoly(c, [[px + pw * .3, gy], [px + pw * .55, gy], [px + pw * .1, gy + ph], [px - pw * .15, gy + ph]], 'rgba(255,255,255,.34)'); c.restore(); };
      if (door) { pane(x - 12, 84, yb - gy - 34); pane(x + 88, 84, yb - gy - 12); circ(c, x + 98, yb - 90, 5, '#ffe28a'); } else pane(x - 12, W - 50, yb - gy - 34);
    }
    // Markise über die ganze Breite
    const ay = fy + 20, ah = 74, sw = 34;
    c.fillStyle = 'rgba(60,25,50,.22)'; c.fillRect(x0 + 8, ay + ah, xe, 24);
    for (let x = x0 - 4, i = 0; x < xe; x += sw, i++) {
      c.fillStyle = i % 2 ? lin(c, 0, ay, 0, ay + ah, '#ffffff', '#f8e6cd') : lin(c, 0, ay, 0, ay + ah, '#ffc04e', '#f59423');
      c.beginPath(); c.moveTo(x, ay); c.lineTo(x + sw, ay); c.lineTo(x + sw, ay + ah); c.arc(x + sw / 2, ay + ah, sw / 2, 0, Math.PI); c.closePath(); c.fill();
    }
    c.fillStyle = 'rgba(160,80,20,.16)'; c.fillRect(x0 - 4, ay + ah - 5, xe, 5);
    c.fillStyle = lin(c, 0, fy - 14, 0, fy + 20, '#fff8e6', '#eecb9e'); rr(c, x0 - 10, fy - 12, xe, 34, 5); c.fill();
    softShadow(c, x0 + 400, yb + 4, 700, 16, .25);
  }

  function lamp(c, X, Z) {
    const s = F / Z, [x, y] = P(X, 0, Z); softShadow(c, x - 8 * s, y, 60 * s, 16 * s, .35);
    c.save(); c.translate(x, y); c.scale(s, s); const g = lin(c, -12, 0, 12, 0, '#1f3f63', '#4f86b5', '#2a5580');
    c.fillStyle = g; rr(c, -24, -26, 48, 26, 8); c.fill(); rr(c, -16, -60, 32, 40, 8); c.fill(); rr(c, -8, -500, 16, 450, 6); c.fill(); rr(c, -17, -380, 34, 12, 6); c.fill();
    circ(c, 0, -540, 92, rad(c, 0, -540, 92, 'rgba(255,240,170,.5)', 'rgba(255,240,170,0)'));
    c.beginPath(); c.moveTo(-26, -500); c.lineTo(26, -500); c.lineTo(36, -572); c.lineTo(-36, -572); c.closePath(); c.fillStyle = lin(c, -30, 0, 30, 0, '#ffe08a', '#fffbe0', '#ffd468'); c.fill(); c.strokeStyle = '#28517b'; c.lineWidth = 7; c.stroke();
    c.beginPath(); c.moveTo(-48, -570); c.quadraticCurveTo(0, -640, 48, -570); c.closePath(); c.fillStyle = g; c.fill(); circ(c, 0, -612, 9, '#4f86b5'); c.restore();
  }
  function planter(c, X, Z, k) {
    const s = F / Z, [x, y] = P(X, 0, Z); softShadow(c, x - 14 * s, y - 2, 115 * s, 24 * s, .38);
    c.save(); c.translate(x, y); c.scale(s * k, s * k);
    for (const [a, b, r] of [[-54, -96, 38], [52, -96, 38], [0, -112, 48], [-26, -84, 36], [28, -84, 36]]) circ(c, a, b, r, rad(c, a + 12, b - 16, r * 1.2, '#a3e55f', '#4fbf52', '#2c9650'));
    for (const [a, b, i] of [[-62, -108, 0], [-28, -132, 1], [8, -112, 2], [34, -136, 0], [62, -104, 1], [-34, -92, 2], [36, -92, 2]]) { const col = ['#ff5f9a', '#ffd142', '#ffffff'][i]; for (let p = 0; p < 5; p++) circ(c, a + Math.cos(p * 1.257) * 9, b + Math.sin(p * 1.257) * 9, 7.5, col); circ(c, a, b, 6, i === 1 ? '#ef8422' : '#ffbf2b'); }
    c.beginPath(); c.moveTo(-88, -70); c.lineTo(88, -70); c.lineTo(72, 0); c.lineTo(-72, 0); c.closePath(); c.fillStyle = lin(c, -88, 0, 88, 0, '#3566c8', '#5b9cf3', '#3c74d8'); c.fill();
    rr(c, -96, -82, 192, 22, 9); c.fillStyle = lin(c, 0, -82, 0, -60, '#a8d2ff', '#4d8bea'); c.fill(); c.restore();
  }
  function bench(c, X, Z) {
    const s = F / Z, [x, y] = P(X, 0, Z); softShadow(c, x, y, 190 * s, 26 * s, .32); c.save(); c.translate(x, y); c.scale(s, s);
    c.fillStyle = '#35507a'; for (const a of [-130, 118]) { rr(c, a, -150, 13, 150, 5); c.fill(); }
    for (const [yy, h] of [[-160, 24], [-130, 24], [-82, 26], [-62, 14]]) { rr(c, -150, yy, 300, h, 8); c.fillStyle = lin(c, 0, yy, 0, yy + h, '#f3b06a', '#c9753d'); c.fill(); } c.restore();
  }
  function parasol(c, X, Z, a, b) {
    const s = F / Z, [x, y] = P(X, 0, Z); softShadow(c, x - 30 * s, y, 190 * s, 42 * s, .36); c.save(); c.translate(x, y); c.scale(s, s);
    for (const d of [-130, 130]) { c.fillStyle = '#35609f'; for (const l of [-26, 18]) { rr(c, d + l, -80, 9, 80, 4); c.fill(); } rr(c, d - 34, -94, 68, 20, 9); c.fillStyle = lin(c, 0, -94, 0, -74, '#8cc4ff', '#3e7ee0'); c.fill(); rr(c, d + (d < 0 ? -36 : 24), -180, 13, 100, 6); c.fillStyle = '#4d8ce8'; c.fill(); }
    c.fillStyle = lin(c, -7, 0, 7, 0, '#d8c3a8', '#fffaf0', '#cbb294'); rr(c, -7, -420, 14, 420, 5); c.fill(); ell(c, 0, -4, 46, 13, '#7e88a8');
    ell(c, 0, -122, 92, 24, '#c98d5b'); ell(c, 0, -130, 92, 24, lin(c, -90, 0, 90, 0, '#fff3dc', '#f4d3a5'));
    c.fillStyle = '#fff'; rr(c, -34, -158, 24, 24, 5); c.fill(); c.fillStyle = '#ff7b93'; rr(c, 22, -166, 20, 32, 5); c.fill();
    const n = 6; for (let i = 0; i < n; i++) { const p = -210 + 420 * i / n, q = -210 + 420 * (i + 1) / n; c.beginPath(); c.moveTo(0, -470); c.quadraticCurveTo(p * .72, -430, p, -320); c.quadraticCurveTo((p + q) / 2, -292, q, -320); c.quadraticCurveTo(q * .72, -430, 0, -470); c.fillStyle = i % 2 ? b : a; c.fill(); }
    c.beginPath(); c.moveTo(0, -470); c.quadraticCurveTo(-150, -430, -210, -320); c.quadraticCurveTo(-60, -350, 0, -470); c.fillStyle = 'rgba(60,20,70,.12)'; c.fill(); circ(c, 0, -474, 10, '#fff3dc'); c.restore();
  }

  function scenery(c, v, k) {
    skyline(c, v);
    const w = v.x1 - v.x0;
    // dunstiger Horizont
    c.fillStyle = lin(c, 0, 300, 0, 382, 'rgba(226,243,255,0)', 'rgba(226,243,255,.75)'); c.fillRect(v.x0, 300, w, 82);
    // Ufergrün
    const R = rng(12); for (let x = Math.floor(v.x0 / 15) * 15; x < v.x1; x += 15) { const r = 7 + R() * 8; circ(c, x, 381, r, lin(c, 0, 366, 0, 388, '#a3dc9b', '#57b47f')); }
    // Fluss
    c.fillStyle = lin(c, 0, 380, 0, 440, '#8fe0f5', '#48bdec', '#2a9fe2'); c.fillRect(v.x0, 380, w, 66);
    c.fillStyle = 'rgba(255,255,255,.5)'; c.fillRect(v.x0, 380, w, 1.6);
    bridge(c, v);
    for (const x of [112, 366]) { c.fillStyle = lin(c, 0, 394, 0, 430, 'rgba(150,90,85,.4)', 'rgba(150,90,85,0)'); c.fillRect(x - 24, 395, 48, 34); }
    const W = rng(8); for (let i = 0; i < w / 5; i++) { const y = 386 + W() * 46, l = (3 + W() * 16) * (y - 360) / 50; rr(c, v.x0 + W() * w, y, l, 1.5, 1); c.fillStyle = W() > .4 ? 'rgba(255,255,255,.5)' : 'rgba(20,110,190,.28)'; c.fill(); }
    groundPlane(c, v);
    // Kaimauer und Geländer
    c.fillStyle = lin(c, 0, 424, 0, 433, '#fff6e2', '#dcae88'); c.fillRect(v.x0, 425, w, 7);
    c.fillStyle = '#f9fbff'; for (let x = Math.floor(v.x0 / 16) * 16; x < v.x1; x += 16) c.fillRect(x, 411, 1.8, 15); c.fillRect(v.x0, 410, w, 2.4); c.fillRect(v.x0, 417.5, w, 1.3);
    road(c, v);
    // Schatten der Häuser auf dem Gehweg
    const sh = lin(c, P(330, 0, 2000)[0], 0, P(560, 0, 2000)[0], 0, 'rgba(90,50,110,.10)', 'rgba(90,50,110,.34)');
    fillPoly(c, [P(560, 0, 1350), P(560, 0, 3720), P(430, 0, 3640), P(400, 0, 1300)], sh);
    if (v.x1 > 660) { const a = P(560, 0, 1350), b = P(470, 0, 1210); fillPoly(c, [a, [v.x1, a[1]], [v.x1, b[1]], b], lin(c, 0, a[1], 0, b[1], 'rgba(90,50,110,.34)', 'rgba(90,50,110,.14)')); }
    buildings(c, v, k);
    // Bäume: hinten -> vorne, in Bodenkoordinaten
    const tr = [[-1330, 2960, 3.3], [-1900, 2920, 3.9], [-2700, 2880, 3.5], [-3500, 2900, 4.1], [-4400, 2850, 3.6], [-5300, 2900, 4], [-1090, 2330, 3.3], [-1750, 2250, 3.9], [-2600, 2150, 3.5], [-3400, 2200, 3.9], [-2050, 1560, 3.7], [-1480, 1210, 2.9], [-2380, 1130, 3.3]];
    for (const [X, Z, m] of tr) { const [x, y] = P(X, 0, Z), s = F / Z; if (x < v.x0 - 400 * s) continue; softShadow(c, x - 40 * s, y, 230 * s, 52 * s, .36, '15,70,60'); blobTree(c, x, y, s * m * .92, X & 255); }
    for (const [X, Z] of [[-980, 2000], [-1010, 1760], [-960, 1540], [-1700, 1900]]) { const [x, y] = P(X, 0, Z), s = F / Z; softShadow(c, x, y, 130 * s, 28 * s, .32, '15,70,60'); blobTree(c, x, y, s * 1.5, X & 63, false); }
    bench(c, -1290, 1560); lamp(c, -690, 2420); lamp(c, -740, 1420);
    planter(c, -640, 1900, .85); planter(c, 470, 1900, .75);
    if (v.x0 < -60) { parasol(c, -1010, 1130, '#ff6d86', '#fff5ea'); planter(c, -700, 1010, 1); }
    if (v.x1 > 660) { parasol(c, 890, 1120, '#8f6be8', '#fff8ff'); planter(c, 560, 1180, .9); parasol(c, 1350, 1160, '#ff6d86', '#fff5ea'); planter(c, 1120, 960, .9); }
    // weiche Laubschatten im Vordergrund
    { const Q = rng(61); c.beginPath(); for (let x = v.x0 - 40; x < v.x1 + 60; x += 30) { const y = 1128 + Math.sin(x * .011) * 26 + Q() * 16, a = 34 + Q() * 22, b = 17 + Q() * 9; c.moveTo(x + a, y); c.ellipse(x, y, a, b, 0, 0, TAU); }
      c.moveTo(v.x0, 1120); for (let x = v.x0; x < v.x1 + 30; x += 30) c.lineTo(x, 1130 + Math.sin(x * .011) * 26); c.lineTo(v.x1 + 30, v.y1 + 20); c.lineTo(v.x0, v.y1 + 20); c.closePath(); c.fillStyle = 'rgba(52,30,92,.24)'; c.fill(); }
    // warmes Licht von rechts oben
    c.save(); c.globalCompositeOperation = 'source-atop'; c.fillStyle = lin(c, 640, 100, 180, 820, 'rgba(255,236,170,.24)', 'rgba(255,236,170,0)'); c.fillRect(v.x0, v.y0, w, 1200 - v.y0); c.restore();
  }

  /* ---------- Bus ---------- */
  function seat(c, X, s) {
    const x = VX + s * X - 12 * (.6 - s) / .215, y = VY + s * 730; c.save(); c.translate(x, y); c.scale(s, s);
    ell(c, 0, 2, 78, 20, 'rgba(5,25,95,.35)');
    rr(c, -52, -34, 104, 34, 8); c.fillStyle = '#9d8266'; c.fill();
    c.lineWidth = 7; c.strokeStyle = '#8a6a52'; rr(c, -62, -186, 124, 146, [42, 42, 18, 18]); c.stroke(); rr(c, -68, -66, 136, 44, 18); c.stroke();
    rr(c, -62, -182, 124, 140, [42, 42, 18, 18]); c.fillStyle = lin(c, -62, 0, 62, 0, '#c9a97f', '#e8cfa9', '#d8b78c'); c.fill();
    rr(c, -57, -186, 114, 136, [40, 40, 18, 18]); c.fillStyle = lin(c, -40, -186, 40, -50, '#fffaea', '#fbe9cb', '#eacda1'); c.fill();
    rr(c, -43, -174, 86, 46, 24); c.fillStyle = 'rgba(255,255,255,.55)'; c.fill();
    line(c, [[-36, -112], [36, -112]], 'rgba(178,132,88,.45)', 4);
    rr(c, -68, -66, 136, 44, 18); c.fillStyle = lin(c, 0, -66, 0, -22, '#fff8e4', '#eed3a9', '#cfa877'); c.fill(); rr(c, -54, -62, 108, 12, 6); c.fillStyle = 'rgba(255,255,255,.65)'; c.fill();
    c.restore();
  }
  const WHEELS = c => { for (const x of [250, 424]) { rr(c, x, 812, 36, 42, 9); c.fillStyle = lin(c, x, 0, x + 36, 0, '#17172a', '#3c3d57', '#1b1b30'); c.fill(); c.fillStyle = 'rgba(0,0,0,.35)'; for (let y = 840; y < 853; y += 4) c.fillRect(x + 4, y, 28, 1.5); } };
  function busBody(c, k, level) {
    const B = ['#4fa8ff', '#1f74f2', '#0f52d4', '#0a3bb0'];
    c.lineJoin = 'round'; c.lineCap = 'round';
    // Aussenhülle Oberdeck
    c.beginPath(); c.moveTo(229, 606); c.lineTo(247, 476); c.quadraticCurveTo(249, 460, 266, 460); c.lineTo(400, 460); c.quadraticCurveTo(416, 460, 421, 474); c.lineTo(481, 606); c.closePath();
    c.fillStyle = lin(c, 229, 0, 481, 0, '#3f97ff', '#2a80f7', '#0f50d0'); c.fill(); c.strokeStyle = '#08308f'; c.lineWidth = 2; c.stroke();
    // Innenraum
    const hole = () => { c.beginPath(); c.moveTo(240, 620); c.lineTo(256, 480); c.quadraticCurveTo(257, 469, 269, 469); c.lineTo(396, 469); c.quadraticCurveTo(408, 469, 412, 479); c.lineTo(469, 620); c.closePath(); };
    c.save(); hole(); c.clip();
    c.fillStyle = lin(c, 0, 530, 0, 680, '#1a56c4', '#2468da'); c.fillRect(220, 460, 270, 180);
    fillPoly(c, [[238, 620], [254, 466], [266, 466], [266, 533], [245, 640]], lin(c, 238, 0, 268, 0, '#0c3fa9', '#1553c4'));
    fillPoly(c, [[402, 466], [414, 466], [476, 620], [462, 660], [402, 533]], lin(c, 400, 0, 470, 0, '#1b62dc', '#3b8ff8'));
    c.fillStyle = lin(c, 0, 468, 0, 533, '#0c42b2', '#1a5bd0'); c.fillRect(264, 466, 140, 67); c.fillStyle = 'rgba(120,185,255,.28)'; c.fillRect(264, 531, 140, 2.5);
    c.fillStyle = 'rgba(8,38,120,.28)'; fillPoly(c, [[264, 533], [404, 533], [412, 552], [262, 552]], 'rgba(8,38,120,.3)');
    for (let i = 0; i < 9; i++) line(c, [P(-130 + i * 44, 270, 2000), P(-130 + i * 44, 270, 1333)].map(p => [p[0] - 8, p[1]]), 'rgba(140,195,255,.14)', 1.2);
    c.restore();
    for (const s of [.405, .468, .55]) { seat(c, -66, s); seat(c, 150, s); }
    // Haltestangen
    const rail = (a) => { line(c, a, '#6f7d99', 6); line(c, a, '#dfe7f4', 4); line(c, a.map(p => [p[0] - .8, p[1] - .8]), '#fff', 1.3); };
    rail([[243, 588], [246, 560]]); rail([[256, 488], [254, 506]]); rail([[246, 562], [254, 504]]);
    rail([[421, 498], [423, 512]]); rail([[424, 510], [456, 580]]); rail([[456, 580], [455, 592]]);
    // heller Rand
    c.beginPath(); c.moveTo(234, 604); c.lineTo(251, 477); c.quadraticCurveTo(252, 464.5, 267, 464.5); c.lineTo(398, 464.5); c.quadraticCurveTo(412, 464.5, 416.5, 476); c.lineTo(475, 604);
    c.strokeStyle = '#2b82fb'; c.lineWidth = 7; c.stroke(); c.strokeStyle = 'rgba(165,216,255,.95)'; c.lineWidth = 2; c.save(); c.translate(-.6, -1.6); c.stroke(); c.restore();

    // Spiegel
    for (const d of [-1, 1]) { c.save(); c.translate(355, 0); c.scale(d, 1);
      c.strokeStyle = '#5c6785'; c.lineWidth = 6; c.beginPath(); c.moveTo(116, 776); c.quadraticCurveTo(134, 780, 138, 764); c.stroke();
      rr(c, 127, 724, 25, 47, 9); c.fillStyle = lin(c, 127, 0, 152, 0, '#8d99b6', '#eef3fb', '#a7b2cc'); c.fill(); c.strokeStyle = '#4d5878'; c.lineWidth = 2; c.stroke(); rr(c, 132, 730, 15, 34, 6); c.fillStyle = 'rgba(255,255,255,.55)'; c.fill(); c.restore(); }

    // Front: oberer Teil
    const front = () => { c.beginPath(); c.moveTo(229, 600); c.quadraticCurveTo(231, 590, 244, 589); c.quadraticCurveTo(355, 562, 466, 589); c.quadraticCurveTo(479, 590, 481, 600); c.lineTo(477, 812); c.quadraticCurveTo(476, 826, 460, 826); c.lineTo(250, 826); c.quadraticCurveTo(234, 826, 233, 812); c.closePath(); };
    front(); c.fillStyle = lin(c, 0, 575, 0, 826, '#3d97ff', '#1f76f5', '#1763e6', '#0f4bc9'); c.fill();
    c.save(); c.clip();
    c.fillStyle = lin(c, 229, 0, 481, 0, 'rgba(130,200,255,.5)', 'rgba(130,200,255,0)', 'rgba(130,200,255,0)', 'rgba(5,30,120,.05)', 'rgba(5,30,120,.45)'); c.fillRect(225, 570, 260, 260);
    c.restore(); front(); c.strokeStyle = '#08318f'; c.lineWidth = 2.4; c.stroke();
    c.beginPath(); c.moveTo(238, 596); c.quadraticCurveTo(355, 568, 472, 596); c.strokeStyle = 'rgba(190,228,255,.95)'; c.lineWidth = 3.4; c.stroke();

    // oberes Fenster
    const up = o => { c.beginPath(); c.moveTo(270 - o, 606 - o); c.quadraticCurveTo(355, 589 - o, 440 + o, 606 - o); c.quadraticCurveTo(452 + o, 609, 454 + o, 622); c.quadraticCurveTo(454 + o, 630 + o, 446, 630 + o); c.lineTo(264, 630 + o); c.quadraticCurveTo(256 - o, 630 + o, 256 - o, 622); c.quadraticCurveTo(258 - o, 609, 270 - o, 606 - o); c.closePath(); };
    up(4); c.fillStyle = '#0a2c7c'; c.fill(); up(0); c.fillStyle = lin(c, 0, 598, 0, 632, '#21528f', '#5ba0d6', '#a9dbf4'); c.fill();
    c.save(); c.clip(); for (const x of [286, 424]) { rr(c, x - 24, 610, 48, 34, 9); c.fillStyle = 'rgba(255,240,212,.5)'; c.fill(); }
    fillPoly(c, [[320, 590], [352, 590], [330, 635], [298, 635]], 'rgba(255,255,255,.35)'); fillPoly(c, [[361, 590], [371, 590], [349, 635], [339, 635]], 'rgba(255,255,255,.28)'); c.restore();

    // Zielanzeige
    rr(c, 264, 639, 182, 43, 9); c.fillStyle = '#0c1d4f'; c.fill(); rr(c, 264, 639, 182, 43, 9); c.strokeStyle = 'rgba(120,185,255,.55)'; c.lineWidth = 1.6; c.stroke();
    rr(c, 270, 645, 170, 31, 5); c.fillStyle = lin(c, 0, 645, 0, 676, '#ffffff', '#f5f8ff', '#dbe6f8'); c.fill();
    const txt = 'LEVEL ' + level; let fs = 28; c.font = `800 ${fs}px ${FONT}`; const tw = c.measureText(txt).width; if (tw > 158) fs *= 158 / tw;
    c.font = `800 ${fs}px ${FONT}`; c.textAlign = 'center'; c.textBaseline = 'middle'; c.fillStyle = '#1c2459'; c.fillText(txt, 355, 662.5);

    // Vordach
    c.fillStyle = 'rgba(5,25,95,.4)'; rr(c, 234, 694, 242, 14, 6); c.fill();
    rr(c, 223, 685, 264, 16, 8); c.fillStyle = lin(c, 0, 685, 0, 701, '#79c0ff', '#2c85fb', '#1157d8'); c.fill(); c.strokeStyle = '#08318f'; c.lineWidth = 1.8; c.stroke();
    rr(c, 232, 687, 240, 3.6, 2); c.fillStyle = 'rgba(232,247,255,.9)'; c.fill();

    // Windschutzscheibe
    const ws = o => rr(c, 245 - o, 707 - o, 220 + 2 * o, 65 + 2 * o, 11 + o);
    ws(5); c.fillStyle = '#0b2264'; c.fill(); ws(0); c.fillStyle = lin(c, 0, 707, 0, 772, '#1d4f93', '#3f86c6', '#7fc6ea'); c.fill();
    c.save(); ws(0); c.clip();
    c.fillStyle = 'rgba(190,228,250,.34)'; for (const x of [256, 302, 348]) { rr(c, x, 714, 40, 24, 5); c.fill(); }
    c.fillStyle = 'rgba(12,45,110,.35)'; c.fillRect(245, 752, 220, 22);
    driver(c, 413, 738);
    c.fillStyle = 'rgba(8,28,80,.35)'; c.fillRect(245, 705, 220, 7);
    fillPoly(c, [[286, 700], [330, 700], [290, 780], [246, 780]], 'rgba(255,255,255,.27)'); fillPoly(c, [[342, 700], [356, 700], [316, 780], [302, 780]], 'rgba(255,255,255,.22)');
    c.restore(); ws(0); c.strokeStyle = 'rgba(190,232,255,.5)'; c.lineWidth = 1.4; c.stroke();
    line(c, [[300, 777], [346, 766]], '#14203f', 2.6); line(c, [[372, 777], [396, 768]], '#14203f', 2.6);

    // Nase mit Scheinwerfern
    c.beginPath(); c.moveTo(240, 786); c.quadraticCurveTo(355, 778, 470, 786); c.strokeStyle = 'rgba(160,214,255,.75)'; c.lineWidth = 2.6; c.stroke();
    for (const x of [275, 435]) {
      circ(c, x, 802, 19.5, '#0a3ba6'); circ(c, x, 801, 18, lin(c, 0, 783, 0, 819, '#ffffff', '#c4cee2', '#8994b3')); circ(c, x, 801, 13.5, rad(c, x - 3, 797, 17, '#fffef0', '#ffe478', '#ffb52c')); ell(c, x - 4, 795, 6, 3.6, 'rgba(255,255,255,.95)', -.5);
    }
    rr(c, 304, 790, 102, 24, 9); c.fillStyle = lin(c, 0, 790, 0, 814, '#f5f8ff', '#a8b3cc'); c.fill(); c.strokeStyle = '#3e4a70'; c.lineWidth = 1.6; c.stroke();
    rr(c, 310, 795, 90, 14, 5); c.fillStyle = '#1b2546'; c.fill(); for (const y of [798.5, 803.5]) { rr(c, 314, y, 82, 2.4, 1.2); c.fillStyle = '#8896b8'; c.fill(); }
    // Stossstange
    rr(c, 226, 817, 258, 25, 11); c.fillStyle = lin(c, 0, 817, 0, 842, '#ffffff', '#dfe6f3', '#a3aec9', '#7a86a6'); c.fill(); c.strokeStyle = '#424e74'; c.lineWidth = 2; c.stroke();
    rr(c, 236, 820, 238, 4, 2); c.fillStyle = 'rgba(255,255,255,.95)'; c.fill();
    for (const x of [262, 424]) { rr(c, x, 828, 24, 7, 3); c.fillStyle = lin(c, 0, 828, 0, 835, '#ffab5c', '#f2562a'); c.fill(); }
    rr(c, 325, 823, 60, 15, 4); c.fillStyle = '#fff'; c.fill(); c.strokeStyle = '#56618a'; c.lineWidth = 1.2; c.stroke(); c.font = `800 10.5px ${FONT}`; c.fillStyle = '#1c2459'; c.fillText('BUS ' + level, 355, 831.3);
  }
  function driver(c, x, y) {
    c.save(); c.translate(x, y);
    rr(c, -27, 14, 54, 40, 16); c.fillStyle = lin(c, -27, 0, 27, 0, '#eef6ff', '#a9cbf3'); c.fill(); fillPoly(c, [[-4, 15], [4, 15], [5, 34], [0, 38], [-5, 34]], '#d33a4f');
    circ(c, -18, 2, 5, '#dc9468'); circ(c, 18, 2, 5, '#dc9468'); rr(c, -18, -17, 36, 36, 16); c.fillStyle = lin(c, -18, 0, 18, 0, '#f0b387', '#ffd0a5'); c.fill();
    ell(c, -7, 2, 2.3, 3.1, '#32202a'); ell(c, 7, 2, 2.3, 3.1, '#32202a'); circ(c, -6.3, 1, .9, '#fff'); circ(c, 7.7, 1, .9, '#fff');
    c.beginPath(); c.moveTo(-10, 9.5); c.quadraticCurveTo(-5, 6.5, 0, 9); c.quadraticCurveTo(5, 6.5, 10, 9.5); c.quadraticCurveTo(5, 13, 0, 11); c.quadraticCurveTo(-5, 13, -10, 9.5); c.fillStyle = '#f4f4f8'; c.fill();
    rr(c, -21, -25, 42, 15, [12, 12, 4, 4]); c.fillStyle = lin(c, 0, -25, 0, -10, '#39488c', '#1e285c'); c.fill(); rr(c, -19, -13, 38, 7, 3.5); c.fillStyle = '#121939'; c.fill(); circ(c, 0, -18, 3.4, '#ffd04a');
    c.beginPath(); c.ellipse(0, 33, 24, 13, 0, 0, TAU); c.strokeStyle = '#151a30'; c.lineWidth = 5; c.stroke(); circ(c, -20, 28, 5.5, '#ffc79a'); circ(c, 20, 28, 5.5, '#ffc79a'); c.restore();
  }

  /* ---------- Figuren ---------- */
  const PEOPLE = [['#ff8ac4', '#ec3f96', '#ad1c67'], ['#ffb04a', '#f57c14', '#b04b06'], ['#5fe0e6', '#16aebd', '#087282'], ['#6bb4ff', '#1f76ee', '#0e45a8'], ['#7ee35f', '#2fae36', '#157028'], ['#ffe05a', '#f8b60e', '#b57602'], ['#c295ff', '#8646e6', '#5522a8'], ['#ff8276', '#e93842', '#a01529']];
  const SKIN = [['#ffdcb8', '#f0ae80'], ['#c98a5f', '#a0633f'], ['#ffd0a2', '#e49c68']];
  function person(c, i, skin) { // Füsse bei (0,0), Höhe ca. 100
    const [a, b, d] = PEOPLE[i % 8], [s0, s1] = SKIN[skin]; c.lineJoin = 'round';
    for (const x of [-9, 9]) { rr(c, x - 7.5, -20, 15, 20, 6); c.fillStyle = d; c.fill(); rr(c, x - 9, -8, 19, 9, 5); c.fillStyle = '#fff'; c.fill(); c.fillStyle = 'rgba(60,40,110,.22)'; c.fillRect(x - 7, -2, 15, 2.4); }
    const body = () => { c.beginPath(); c.moveTo(-15, -50); c.quadraticCurveTo(-24, -28, -20, -15); c.quadraticCurveTo(0, -8, 20, -15); c.quadraticCurveTo(24, -28, 15, -50); c.closePath(); };
    body(); c.fillStyle = lin(c, -20, 0, 20, 0, d, b, a); c.fill();
    for (const q of [-1, 1]) { c.save(); c.translate(q * 17, -44); c.rotate(-q * .28); rr(c, -5.5, 0, 11, 26, 5.5); c.fillStyle = q < 0 ? lin(c, -5, 0, 5, 0, d, b) : lin(c, -5, 0, 5, 0, b, a); c.fill(); circ(c, 0, 27, 5.2, s0); c.restore(); }
    rr(c, -4, -42, 8, 16, 4); c.fillStyle = 'rgba(255,255,255,.28)'; c.fill();
    // Kopf
    circ(c, 0, -70, 27, rad(c, 8, -74, 36, s0, s0, s1));
    circ(c, -14, -61, 5, 'rgba(240,90,90,.25)'); circ(c, 19, -61, 5, 'rgba(240,90,90,.25)');
    for (const x of [-5, 13]) { ell(c, x, -66, 3.1, 4.5, '#33212d'); circ(c, x + 1, -67.8, 1.3, '#fff'); }
    c.beginPath(); c.arc(4, -60, 5, .25, Math.PI - .25); c.strokeStyle = '#8a4438'; c.lineWidth = 1.9; c.lineCap = 'round'; c.stroke();
    // Mütze
    c.beginPath(); c.moveTo(-29, -72); c.bezierCurveTo(-31, -110, 31, -110, 29, -72); c.closePath(); c.fillStyle = rad(c, 9, -96, 42, a, b, d); c.fill();
    rr(c, -31, -80, 62, 11, 5.5); c.fillStyle = lin(c, -31, 0, 31, 0, d, b, a); c.fill(); rr(c, -24, -78.5, 50, 2.6, 1.3); c.fillStyle = 'rgba(255,255,255,.35)'; c.fill();
    ell(c, 11, -93, 8, 4, 'rgba(255,255,255,.62)', .45); circ(c, 0, -101, 6, rad(c, 2, -103, 7, '#fff', a));
  }

  const HAIR = ['#e8793a', '#b9481f', '#7f2a17'];
  function girlHead(c, blink) { // Mittelpunkt (0,0), Radius ca. 44
    // Haar hinten, zwei Lockenknoten
    const buns = [[-50, 8, 20], [50, 8, 20], [-45, 32, 15], [45, 32, 15], [-38, -14, 23], [38, -14, 23]];
    c.beginPath(); buns.forEach(([x, y, r]) => { c.moveTo(x + r + 2, y); c.arc(x, y, r + 2, 0, TAU); }); c.fillStyle = HAIR[2]; c.fill();
    buns.forEach(([x, y, r]) => circ(c, x, y, r, rad(c, x + r * .3, y - r * .4, r * 1.2, '#f79a55', HAIR[0], HAIR[1])));
    for (const d of [-1, 1]) { circ(c, d * 48, 46, 5.5, rad(c, d * 48 + 1, 44, 6, '#fff3a8', '#f5ab17')); }
    circ(c, 0, 4, 41, rad(c, 10, -4, 54, '#ffe2c2', '#ffcfa3', '#ec9f6d'));
    c.save(); c.beginPath(); c.arc(0, 4, 41, 0, TAU); c.clip();
    circ(c, -25, 19, 9, 'rgba(255,105,95,.32)'); circ(c, 25, 19, 9, 'rgba(255,105,95,.32)');
    // Pony
    c.beginPath(); c.moveTo(-46, 6); c.bezierCurveTo(-34, 4, -30, -12, -20, -15); c.bezierCurveTo(0, -4, 26, -6, 30, -15); c.bezierCurveTo(33, -6, 38, 4, 46, 6); c.lineTo(46, -50); c.lineTo(-46, -50); c.closePath(); c.fillStyle = lin(c, -40, 0, 40, 0, HAIR[1], HAIR[0], '#f58d49'); c.fill(); c.restore();
    for (const [x, y] of [[-29, 15], [-23, 18], [-19, 14], [29, 15], [23, 18], [19, 14]]) circ(c, x, y, 1.3, 'rgba(190,90,50,.6)');
    for (const x of [-15, 15]) {
      if (blink) { c.beginPath(); c.arc(x, 4, 6, .2, Math.PI - .2); c.strokeStyle = '#4a2622'; c.lineWidth = 3; c.lineCap = 'round'; c.stroke(); }
      else { ell(c, x, 6, 6, 8, '#3b211f'); ell(c, x, 9, 4, 4.3, '#8a4a2a'); circ(c, x + 2, 2.6, 2.5, '#fff'); circ(c, x - 2, 9.5, 1.3, 'rgba(255,255,255,.8)'); }
      c.beginPath(); c.arc(x, 1, 10.5, -Math.PI * .78, -Math.PI * .24); c.strokeStyle = '#9a3d1c'; c.lineWidth = 2.6; c.lineCap = 'round'; c.stroke();
    }
    ell(c, 0, 15, 3.2, 2.1, '#ea9468');
    c.beginPath(); c.moveTo(-10, 21); c.quadraticCurveTo(0, 24, 10, 21); c.quadraticCurveTo(8, 34, 0, 34); c.quadraticCurveTo(-8, 34, -10, 21); c.closePath(); c.fillStyle = '#9c2b3c'; c.fill(); ell(c, 0, 31, 5, 2.6, '#ff7d86'); c.beginPath(); c.moveTo(-8, 21.8); c.quadraticCurveTo(0, 24.4, 8, 21.8); c.lineTo(7, 24.6); c.quadraticCurveTo(0, 27, -7, 24.6); c.fillStyle = '#fff'; c.fill();
    // Schaffnermütze
    c.beginPath(); c.moveTo(-40, -19); c.bezierCurveTo(-58, -48, -38, -62, 0, -62); c.bezierCurveTo(38, -62, 58, -48, 40, -19); c.closePath(); c.fillStyle = rad(c, 14, -54, 66, '#5ae0cf', '#17b0a8', '#0a7d83'); c.fill();
    ell(c, 15, -53, 16, 5, 'rgba(255,255,255,.5)', .12);
    c.beginPath(); c.moveTo(-41, -30); c.quadraticCurveTo(0, -19, 41, -30); c.lineTo(41, -18); c.quadraticCurveTo(0, -7, -41, -18); c.closePath(); c.fillStyle = lin(c, -40, 0, 40, 0, '#e99a10', '#ffd64c', '#ffc22e'); c.fill();
    c.beginPath(); c.moveTo(-36, -17); c.quadraticCurveTo(0, -7, 36, -17); c.quadraticCurveTo(26, 2, 0, 1); c.quadraticCurveTo(-26, 2, -36, -17); c.closePath(); c.fillStyle = lin(c, 0, -16, 0, 2, '#0f6d78', '#07464f'); c.fill(); c.beginPath(); c.moveTo(-24, -9); c.quadraticCurveTo(0, -3, 24, -9); c.strokeStyle = 'rgba(190,255,245,.5)'; c.lineWidth = 2; c.stroke();
    circ(c, 0, -38, 9, '#fff'); circ(c, 0, -38, 7.3, '#f0524f'); rr(c, -4, -42, 8, 7, 2); c.fillStyle = '#fff'; c.fill(); c.fillRect(-3, -36, 2, 2); c.fillRect(1, -36, 2, 2);
  }
  function girlBody(c) {
    for (const x of [-11, 11]) { rr(c, x - 7, -34, 14, 30, 5); c.fillStyle = lin(c, x - 7, 0, x + 7, 0, '#e8a577', '#ffd2aa'); c.fill(); rr(c, x - 10, -12, 21, 13, 6); c.fillStyle = lin(c, 0, -12, 0, 1, '#f25f5c', '#b92c3c'); c.fill(); rr(c, x - 7, -17, 14, 7, 3); c.fillStyle = '#fff'; c.fill(); }
    c.beginPath(); c.moveTo(-21, -56); c.lineTo(21, -56); c.quadraticCurveTo(30, -38, 31, -27); c.quadraticCurveTo(0, -18, -31, -27); c.quadraticCurveTo(-30, -38, -21, -56); c.fillStyle = lin(c, -30, 0, 30, 0, '#19306f', '#3557ac', '#2a4797'); c.fill();
    c.beginPath(); c.moveTo(-17, -97); c.quadraticCurveTo(-28, -94, -25, -52); c.quadraticCurveTo(0, -44, 25, -52); c.quadraticCurveTo(28, -94, 17, -97); c.closePath(); c.fillStyle = lin(c, -26, 0, 26, 0, '#0b8188', '#1cb6ae', '#4bd8c9'); c.fill();
    c.fillStyle = '#ffc93a'; rr(c, -24.5, -59, 49, 6, 3); c.fill(); for (const y of [-80, -69]) circ(c, 0, y, 2.6, '#ffe48c');
    // linker Arm (Hüfte)
    c.lineCap = 'round'; c.lineJoin = 'round'; c.beginPath(); c.moveTo(21, -88); c.lineTo(36, -72); c.lineTo(25, -57); c.strokeStyle = '#149a98'; c.lineWidth = 12; c.stroke(); circ(c, 25, -56, 6.5, '#ffcfa3');
    c.beginPath(); c.moveTo(-19, -99); c.quadraticCurveTo(0, -84, 19, -99); c.lineTo(15, -89); c.quadraticCurveTo(0, -77, -15, -89); c.closePath(); c.fillStyle = lin(c, 0, -99, 0, -78, '#ffdd60', '#f5a51c'); c.fill(); fillPoly(c, [[-3, -85], [7, -85], [13, -70], [4, -72]], '#f8b02a');
  }

  /* ---------- Oberfläche ---------- */
  function button(c, k, pressed) {
    const { x, y, w, h } = btn, d = pressed ? 7 : 0;
    c.save(); glow(c, 'rgba(25,15,65,.5)', 16, 8, k); rr(c, x, y + 4, w, h - 2, 36); c.fillStyle = '#9aa3bf'; c.fill(); c.restore();
    rr(c, x, y + 2, w, h, 36); c.fillStyle = lin(c, 0, y + h - 30, 0, y + h, '#c3cbe0', '#8d97b6'); c.fill();
    rr(c, x, y, w, h - 7, 35); c.fillStyle = lin(c, 0, y, 0, y + h, '#ffffff', '#f3f6ff', '#d9e0f0'); c.fill();
    const ix = x + 12, iy = y + 10, iw = w - 24, ih = h - 27;
    rr(c, ix - 2, iy - 2, iw + 4, ih + 4, 27); c.fillStyle = '#a9b3cd'; c.fill();
    rr(c, ix, iy, iw, ih, 25); c.fillStyle = lin(c, 0, iy, 0, iy + ih, '#1d8a1c', '#128017', '#0c6413'); c.fill();
    const fh = ih - 15 + d * .6;
    rr(c, ix, iy + d, iw, fh - d * .2, 25); c.fillStyle = lin(c, 0, iy, 0, iy + fh, '#a6f03a', '#55d62c', '#2cbf2c', '#22ac2b'); c.fill();
    c.save(); rr(c, ix, iy + d, iw, fh - d * .2, 25); c.clip();
    rr(c, ix + 2.5, iy + d + 2.5, iw - 5, fh - 5, 23); c.strokeStyle = 'rgba(225,255,150,.75)'; c.lineWidth = 3; c.stroke();
    c.beginPath(); c.moveTo(ix, iy + d); c.lineTo(ix + iw, iy + d); c.lineTo(ix + iw, iy + d + fh * .36); c.quadraticCurveTo(ix + iw / 2, iy + d + fh * .56, ix, iy + d + fh * .36); c.closePath(); c.fillStyle = lin(c, 0, iy, 0, iy + fh * .55, 'rgba(255,255,255,.4)', 'rgba(255,255,255,.1)'); c.fill();
    ell(c, ix + 24, iy + d + 15, 11, 5, 'rgba(255,255,255,.8)', -.5); c.restore();
    label(c, 'Spielen', x + w / 2, iy + d + fh / 2 + 21, fit(c, 'Spielen', 66, 212), '#0f5f1b', 11, 4);
  }
  function coinIcon(c, x, y, r) {
    circ(c, x, y + 2.5, r, '#a85a06'); circ(c, x, y, r, lin(c, x, y - r, x, y + r, '#ffe677', '#ffbf1d', '#ee8f0a')); circ(c, x, y, r * .76, '#d98208'); circ(c, x, y + 1.2, r * .72, lin(c, x - r, y - r, x + r, y + r, '#ffd33c', '#ffb718'));
    c.save(); c.translate(x, y + .5); c.scale(r / 24, r / 24); c.beginPath(); for (let i = 0; i < 10; i++) { const a = -Math.PI / 2 + i * Math.PI / 5, q = i % 2 ? 5.4 : 12; c.lineTo(Math.cos(a) * q, Math.sin(a) * q); } c.closePath(); c.lineJoin = 'round'; c.strokeStyle = '#c87305'; c.lineWidth = 4; c.stroke(); c.fillStyle = '#fff3ae'; c.strokeStyle = '#fff3ae'; c.lineWidth = 1.5; c.stroke(); c.fill(); c.restore();
    c.beginPath(); c.arc(x, y, r * .88, Math.PI * 1.1, Math.PI * 1.5); c.strokeStyle = 'rgba(255,255,255,.85)'; c.lineWidth = r * .1; c.lineCap = 'round'; c.stroke();
  }
  function coinPill(c, k, coins) { // Ursprung (0,0) = Pille links oben
    c.save(); glow(c, 'rgba(25,40,110,.35)', 7, 3, k); rr(c, 20, 8, 136, 40, 20); c.fillStyle = '#b6c3de'; c.fill(); c.restore();
    rr(c, 20, 7, 136, 38, 19); c.fillStyle = lin(c, 0, 7, 0, 45, '#ffffff', '#eef3ff', '#d5dff3'); c.fill(); rr(c, 24, 10, 128, 32, 16); c.strokeStyle = 'rgba(255,255,255,.9)'; c.lineWidth = 2; c.stroke();
    let txt = String(coins).replace(/\B(?=(\d{3})+$)/g, '.'), fs = 27; c.font = `800 ${fs}px ${FONT}`; const tw = c.measureText(txt).width; if (tw > 86) fs *= 86 / tw;
    c.font = `800 ${fs}px ${FONT}`; c.textAlign = 'center'; c.textBaseline = 'middle'; c.fillStyle = '#26407c'; c.fillText(txt, 102, 28); coinIcon(c, 28, 26, 24);
  }
  function gearIcon(c, k) { // 54 x 54
    c.save(); glow(c, 'rgba(25,40,110,.4)', 7, 3, k); rr(c, 1, 3, 52, 51, 15); c.fillStyle = '#1552bd'; c.fill(); c.restore();
    rr(c, 1, 0, 52, 50, 15); c.fillStyle = lin(c, 0, 0, 0, 50, '#6cc3ff', '#2f8ff5', '#226fe2'); c.fill(); rr(c, 3, 2, 48, 46, 13); c.strokeStyle = 'rgba(200,236,255,.7)'; c.lineWidth = 2; c.stroke();
    const g = (dy, col) => { c.beginPath(); for (let i = 0; i < 8; i++) for (const [da, q] of [[-.27, 12.2], [-.17, 16.6], [.17, 16.6], [.27, 12.2]]) { const a = i * TAU / 8 + da; c.lineTo(27 + Math.cos(a) * q, 25 + dy + Math.sin(a) * q); } c.closePath(); c.moveTo(33, 25 + dy); c.arc(27, 25 + dy, 6, 0, TAU, true); c.fillStyle = col; c.strokeStyle = col; c.lineJoin = 'round'; c.lineWidth = 2; c.fill('evenodd'); };
    g(2.5, '#174fae'); g(0, '#fff');
  }
  function shopIcon(c) { // Mittelpunkt unten (0,0), ca. 74 hoch
    c.lineJoin = 'round'; rr(c, -32, -44, 64, 42, 4); c.fillStyle = lin(c, -32, 0, 32, 0, '#f0a04a', '#ffd089', '#f6ae58'); c.fill(); c.strokeStyle = '#8c4415'; c.lineWidth = 2; c.stroke();
    rr(c, -25, -30, 25, 17, 3); c.fillStyle = '#8c4415'; c.fill(); rr(c, -23, -28, 21, 13, 2); c.fillStyle = lin(c, -23, -28, -2, -15, '#b6ecff', '#4a8ff0'); c.fill(); rr(c, 7, -32, 18, 30, [9, 9, 0, 0]); c.fillStyle = '#8c4415'; c.fill(); rr(c, 9, -30, 14, 28, [7, 7, 0, 0]); c.fillStyle = lin(c, 9, 0, 23, 0, '#d8572c', '#f57a3e'); c.fill(); circ(c, 20, -15, 1.7, '#ffe28a');
    rr(c, -36, -5, 72, 7, 3.5); c.fillStyle = lin(c, 0, -5, 0, 2, '#ffd980', '#d88429'); c.fill(); c.strokeStyle = '#8c4415'; c.lineWidth = 1.6; c.stroke();
    for (let i = 0; i < 5; i++) { const a = -29 + i * 11.6, b = a + 11.6, p = -39 + i * 15.6, q = p + 15.6; c.beginPath(); c.moveTo(a, -60); c.lineTo(b, -60); c.lineTo(q, -41); c.arc((p + q) / 2, -41, 7.8, 0, Math.PI); c.closePath(); c.fillStyle = i % 2 ? lin(c, 0, -60, 0, -34, '#fff', '#ffe3cf') : lin(c, 0, -60, 0, -34, '#ff8a4c', '#e84a2a'); c.fill(); c.strokeStyle = '#8c3415'; c.lineWidth = 1.4; c.stroke(); }
    coinIcon(c, 0, -65, 14);
  }
  function podiumIcon(c) {
    const box = (x, w, h, a, b, l) => { rr(c, x, -h, w, h, [4, 4, 0, 0]); c.fillStyle = lin(c, x, 0, x + w, 0, a, b); c.fill(); c.strokeStyle = 'rgba(70,35,40,.75)'; c.lineWidth = 1.8; c.stroke(); rr(c, x - 2.5, -h - 3, w + 5, 9, 3.5); c.fillStyle = l; c.fill(); c.stroke(); };
    box(-34, 24, 31, '#a9b8de', '#8494c6', '#d9e3f8'); box(10, 24, 24, '#f08a4d', '#cf5d2c', '#ffb67d'); box(-13, 26, 42, '#ffd044', '#f0a015', '#ffe98a');
    c.font = `800 21px ${FONT}`; c.textAlign = 'center'; c.textBaseline = 'alphabetic'; c.fillStyle = '#a85f06'; c.fillText('1', 0, -12); c.fillStyle = '#fff6c8'; c.fillText('1', 0, -13.5);
    rr(c, -40, -5, 80, 8, 4); c.fillStyle = lin(c, 0, -5, 0, 3, '#ffdf72', '#dc8d14'); c.fill(); c.strokeStyle = 'rgba(70,35,40,.75)'; c.lineWidth = 1.6; c.stroke();
    // Pokal
    c.save(); c.translate(0, -46); c.strokeStyle = '#a65c05'; c.lineWidth = 6.5; for (const d of [-1, 1]) { c.beginPath(); c.arc(d * 13, -22, 7, 0, TAU); c.stroke(); } c.strokeStyle = '#ffc62c'; c.lineWidth = 3.4; for (const d of [-1, 1]) { c.beginPath(); c.arc(d * 13, -22, 7, 0, TAU); c.stroke(); }
    c.beginPath(); c.moveTo(-15, -33); c.lineTo(15, -33); c.quadraticCurveTo(15, -13, 4, -10); c.lineTo(4, -5); c.lineTo(10, -4); c.lineTo(10, 1); c.lineTo(-10, 1); c.lineTo(-10, -4); c.lineTo(-4, -5); c.lineTo(-4, -10); c.quadraticCurveTo(-15, -13, -15, -33); c.closePath(); c.fillStyle = lin(c, -15, 0, 15, 0, '#f09a0c', '#ffe26a', '#ffb81f'); c.fill(); c.strokeStyle = '#a65c05'; c.lineWidth = 1.8; c.stroke(); ell(c, -6, -24, 2.4, 6, 'rgba(255,255,255,.75)', .15); c.restore();
  }
  function navBar(c, v, k) {
    const w = v.x1 - v.x0, yb = v.y1 + 10;
    c.save(); glow(c, 'rgba(20,15,60,.45)', 12, -3, k); c.fillStyle = '#e9effc'; c.beginPath(); c.rect(v.x0 - 20, NAV, w + 40, 12); c.moveTo(352, NAV + 6); c.arc(296, NAV + 20, 54, 0, TAU); c.fill(); c.restore();
    c.fillStyle = lin(c, 0, NAV, 0, NAV + 9, '#ffffff', '#cfdaf0'); c.fillRect(v.x0, NAV, w, 9);
    c.beginPath(); c.moveTo(232, NAV + 2); c.quadraticCurveTo(247, NAV + 1, 250, NAV - 8); c.bezierCurveTo(262, NAV - 43, 330, NAV - 43, 342, NAV - 8); c.quadraticCurveTo(345, NAV + 1, 360, NAV + 2); c.lineTo(360, NAV + 9); c.lineTo(232, NAV + 9); c.closePath(); c.fillStyle = lin(c, 0, NAV - 36, 0, NAV + 6, '#ffffff', '#f3f6ff'); c.fill();
    c.fillStyle = lin(c, 0, NAV + 8, 0, 1280, '#4a8bff', '#2f66ec', '#2654d6'); c.fillRect(v.x0, NAV + 8, w, yb - NAV - 8);
    c.fillStyle = 'rgba(150,200,255,.6)'; c.fillRect(v.x0, NAV + 8, w, 2.5);
    // aktiver Reiter
    c.fillStyle = lin(c, 0, NAV + 6, 0, 1280, '#7ccaff', '#4aa5ff', '#3a91fb'); c.fillRect(200, NAV + 6, 192, yb - NAV); c.save(); c.beginPath(); c.rect(200, NAV + 6, 192, yb); c.moveTo(240, NAV + 8); c.clip();
    circ(c, 296, NAV + 44, 105, rad(c, 296, NAV + 44, 105, 'rgba(215,243,255,.75)', 'rgba(215,243,255,0)')); c.restore();
    const sep = x => { c.fillStyle = 'rgba(20,50,160,.55)'; c.fillRect(x - 2, NAV + 8, 2, yb - NAV); c.fillStyle = 'rgba(175,220,255,.75)'; c.fillRect(x, NAV + 8, 2, yb - NAV); }; sep(200); sep(392); if (v.x0 < -10) sep(0); if (v.x1 > 602) sep(592);
    for (const [x, f, s, y] of [[100, shopIcon, 1, 1259], [492, podiumIcon, 1, 1259]]) { softShadow(c, x, y + 2, 46, 8, .4, '10,25,110'); c.save(); c.translate(x, y); c.scale(s, s); f(c); c.restore(); }
  }

  /* ---------- Warteschlange entlang der Bordsteinkante ---------- */
  const QUEUE = (() => {
    const e = roadEdge(-118).filter(p => p[1] > 1650 && p[0] > -6000); e.unshift([-418, 1650]);
    const out = []; let acc = 0, next = 0;
    for (let i = 1; i < e.length; i++) { const [a, b] = [e[i - 1], e[i]], l = Math.hypot(b[0] - a[0], b[1] - a[1]); while (next <= acc + l && out.length < 13) { const u = (next - acc) / l, Z = a[1] + (b[1] - a[1]) * u, [x, y] = P(a[0] + (b[0] - a[0]) * u, 0, Z); out.push({ x, y, s: F / Z }); next += 158; } acc += l; }
    const seq = [0, 2, 1, 3, 4, 6, 0, 5, 7, 3, 2, 1, 4, 0, 6, 3, 5, 7, 2, 4, 1, 3]; out.forEach((p, i) => { p.c = seq[i]; p.skin = i; }); return out.reverse();
  })();
  const CLOUDS = [[90, 150, .72, 5], [505, 78, 1.0, 7], [300, 236, .44, 3], [-330, 120, 1.15, 6], [-700, 205, .7, 4], [850, 190, .8, 5], [1240, 95, 1.1, 7], [-1050, 90, .9, 6], [1560, 180, .7, 4]];

  function draw(ctx, t, view, state) {
    const v = { x0: Math.min(0, view.x0), y0: Math.min(0, view.y0), x1: Math.max(592, view.x1), y1: Math.max(1280, view.y1) };
    const m = ctx.getTransform(), key = [v.x0, v.y0, v.x1, v.y1, m.a, m.e, m.f].map(n => n.toFixed(3)).join();
    if (key !== cacheKey) { cacheKey = key; cache = new Map(); K = m.a; }
    const level = state.level || 1, coins = state.coins || 0, pressed = !!state.pressed;
    ctx.save(); ctx.globalAlpha = 1; ctx.imageSmoothingEnabled = true;

    // Himmel + Wolken
    ctx.fillStyle = lin(ctx, 0, v.y0, 0, 400, '#2f95f2', '#5bb6fb', '#a5dcff', '#dcf3ff'); ctx.fillRect(v.x0, v.y0, v.x1 - v.x0, 440 - v.y0);
    const cl = sprite('cloud', -112, -100, 224, 124, c => cloud(c, 0, 0, 1), 1.15);
    const span = Math.max(900, v.x1 - v.x0 + 300), x00 = (v.x0 + v.x1) / 2 - span / 2;
    for (const [x, y, s, sp] of CLOUDS) {
      if (span <= 900 && (x < -400 || x > 900)) continue;
      const xx = x00 + ((x + t * sp - x00) % span + span) % span; if (xx < v.x0 - 130 || xx > v.x1 + 130) continue;
      ctx.drawImage(cl.cv, xx + cl.x * s, y + cl.y * s + Math.sin(t * .4 + x) * 2, cl.w * s, cl.h * s);
    }
    layer(ctx, 'scene', { x0: v.x0, y0: v.y0, x1: v.x1, y1: v.y1 }, (c, k) => scenery(c, v, k), 440);

    // Segelboot
    const boat = sprite('boat', -24, -52, 48, 64, c => { ell(c, 0, 5, 20, 3, 'rgba(15,90,170,.3)'); c.fillStyle = '#9a6a4b'; c.fillRect(-1, -46, 2, 46); c.beginPath(); c.moveTo(2, -48); c.quadraticCurveTo(20, -22, 17, -6); c.lineTo(2, -6); c.closePath(); c.fillStyle = lin(c, 0, -48, 20, 0, '#fff', '#ffe3dc'); c.fill(); c.beginPath(); c.moveTo(-2, -40); c.quadraticCurveTo(-14, -18, -15, -6); c.lineTo(-2, -6); c.closePath(); c.fillStyle = lin(c, -15, 0, 0, 0, '#f0616b', '#ff9a8d'); c.fill(); c.beginPath(); c.moveTo(-20, -4); c.lineTo(21, -4); c.quadraticCurveTo(15, 6, 9, 6); c.lineTo(-11, 6); c.closePath(); c.fillStyle = lin(c, 0, -4, 0, 6, '#fff', '#c5d6ee'); c.fill(); c.fillStyle = '#e44b57'; c.fillRect(-18, -4, 38, 2); }, 1.3);
    for (const [bx, by, bs, r] of [[262, 400, .86, 22]]) { if (bx < v.x0 - 60) continue; ctx.save(); ctx.translate(bx + Math.sin(t * .13) * r, by + Math.sin(t * 1.3 + bx) * .9); ctx.rotate(Math.sin(t * 1.1 + bx) * .035); ctx.scale(bs, bs); put(ctx, boat); ctx.restore(); }

    // Warteschlange: kleine Welle läuft durch
    const sh = sprite('psh', -40, -12, 80, 24, c => softShadow(c, 0, 0, 38, 11, .5));
    const maxS = 1.05;
    QUEUE.forEach((p, i) => {
      const spr = sprite('p' + p.c + '_' + p.skin % 3, -42, -110, 84, 114, c => person(c, p.c, p.skin % 3), maxS);
      const ph = t * 2.6 + i * .52, hop = Math.max(0, Math.sin(ph)) ** 2 * 7, sq = 1 + Math.sin(ph) * .025, s = p.s * 1.82;
      ctx.save(); ctx.translate(p.x, p.y); ctx.scale(s, s); ctx.globalAlpha = 1 - hop * .05; ctx.drawImage(sh.cv, sh.x - 5, sh.y, sh.w, sh.h); ctx.globalAlpha = 1;
      ctx.translate(0, -hop); ctx.rotate(Math.sin(t * 1.3 + i * .9) * .03); ctx.scale(2 - sq, sq); put(ctx, spr); ctx.restore();
    });

    // Bus mit Leerlauf-Wippen
    put(ctx, sprite('bussh', 190, 780, 330, 100, c => { softShadow(c, 346, 842, 158, 32, .75, '20,14,48'); WHEELS(c); }));
    const body = sprite('bus' + level, 198, 450, 314, 400, (c, k) => busBody(c, k, level), 1);
    for (const k of cache.keys()) if (/^bus\d/.test(k) && k !== 'bus' + level) cache.delete(k);
    const idle = Math.sin(t * 9) * .55 + Math.sin(t * 2.1) * 1.1;
    ctx.save(); ctx.translate(355, 845); ctx.rotate(Math.sin(t * 1.7) * .0025); ctx.scale(1, 1 + Math.sin(t * 2.1) * .0022); ctx.translate(-355, -845 + idle); put(ctx, body);
    const gl = .55 + .25 * Math.sin(t * 2.4), hl = sprite('hl', -46, -46, 92, 92, c => circ(c, 0, 0, 45, rad(c, 0, 0, 45, 'rgba(255,246,180,.75)', 'rgba(255,232,130,.22)', 'rgba(255,232,130,0)')), .6);
    ctx.globalAlpha = gl; for (const x of [275, 435]) ctx.drawImage(hl.cv, x - 46, 801 - 46, 92, 92); ctx.restore();

    // Schaffnerin winkt
    const blink = (t % 3.7) > 3.56 || ((t + 1.1) % 9.1) > 8.98, G = .76;
    const gb = sprite('gbody', -48, -104, 96, 108, girlBody, G * 1.15);
    const gh = sprite(blink ? 'ghB' : 'ghA', -74, -66, 148, 122, c => girlHead(c, blink), G * 1.15);
    ctx.save(); ctx.translate(116, 900); ctx.scale(G, G); ctx.save(); ctx.scale(1.2, 1.1); ctx.drawImage(sh.cv, sh.x - 4, sh.y, sh.w, sh.h); ctx.restore();
    const br = Math.sin(t * 2.3); ctx.scale(1 - br * .006, 1 + br * .01); put(ctx, gb);
    ctx.save(); ctx.translate(0, -133 + br * .8); ctx.rotate(Math.sin(t * 1.5) * .045); put(ctx, gh); ctx.restore();
    const w = (Math.sin(t * .55) > -.35 ? Math.sin(t * 8.5) * .26 : Math.sin(t * 2) * .05);
    ctx.save(); ctx.translate(-20, -87); ctx.lineCap = 'round'; ctx.lineJoin = 'round'; ctx.rotate(w * .2);
    ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(-36, 2); ctx.strokeStyle = '#0c8a8e'; ctx.lineWidth = 12; ctx.stroke(); ctx.translate(-36, 2); ctx.rotate(w - .34);
    ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(0, -28); ctx.strokeStyle = '#17a8a4'; ctx.stroke(); rr(ctx, -7.5, -36, 15, 8, 4); ctx.fillStyle = '#ffc93a'; ctx.fill();
    for (const [col, lw, r] of [['#c9683f', 9, 10.4], ['#ffd2a8', 5.4, 8.6]]) {
      ctx.strokeStyle = col; ctx.lineWidth = lw; ctx.beginPath(); for (const a of [-.55, -.18, .18, .52]) { ctx.moveTo(0, -44); ctx.lineTo(Math.sin(a) * 18, -44 - Math.cos(a) * 17); } ctx.moveTo(0, -42); ctx.lineTo(14, -46); ctx.stroke(); circ(ctx, 0, -45, r, col);
    }
    ctx.restore();
    ctx.restore();

    // Spielen-Knopf
    const pu = pressed ? .965 : 1 + .018 * Math.sin(t * 3.1), bx = btn.x + btn.w / 2, by = btn.y + btn.h / 2;
    const bs = sprite(pressed ? 'btn1' : 'btn0', btn.x - 24, btn.y - 16, btn.w + 48, btn.h + 50, (c, k) => button(c, k, pressed), 1.02);
    ctx.save(); ctx.translate(bx, by); ctx.scale(pu, pu); ctx.translate(-bx, -by); put(ctx, bs);
    const sw = (t % 3.4) / .75; if (sw < 1 && !pressed) { const X = btn.x - 60 + sw * (btn.w + 120); ctx.beginPath(); ctx.roundRect(btn.x + 12, btn.y + 10, btn.w - 24, btn.h - 42, 25); ctx.clip(); ctx.fillStyle = 'rgba(255,255,255,.34)'; poly(ctx, [[X, btn.y], [X + 34, btn.y], [X - 8, btn.y + btn.h], [X - 42, btn.y + btn.h]]); ctx.fill(); poly(ctx, [[X + 44, btn.y], [X + 54, btn.y], [X + 12, btn.y + btn.h], [X + 2, btn.y + btn.h]]); ctx.fill(); }
    ctx.restore();

    // Leisten
    layer(ctx, 'nav', { x0: v.x0, y0: NAV - 60, x1: v.x1, y1: v.y1 }, (c, k) => navBar(c, v, k));
    const nh = sprite('navhead', -74, -66, 148, 122, c => girlHead(c, false), .98), nb = Math.sin(t * 2.2);
    ctx.save(); ctx.translate(296, 1197 + nb * 1.1); ctx.rotate(Math.sin(t * 1.1) * .035); ctx.scale(.86, .86); put(ctx, nh); ctx.restore();
    put(ctx, sprite('navtxt', 220, 1230, 152, 50, c => label(c, 'Start', 296, 1268, 34, '#1b3f9c', 7, 2)));
    gear.x = v.x1 - 72;
    ctx.save(); ctx.translate(v.x0 + 16, 42); const pk = 'coin' + coins; for (const k of cache.keys()) if (k.startsWith('coin') && k !== pk) cache.delete(k); put(ctx, sprite(pk, -6, -6, 178, 68, (c, k) => coinPill(c, k, coins))); ctx.restore();
    ctx.save(); ctx.translate(gear.x, gear.y); put(ctx, sprite('gear', -8, -8, 72, 76, gearIcon)); ctx.restore();
    ctx.restore();
  }

  window.MenuScene = { draw, playButton: btn, gearButton: gear };
})();
