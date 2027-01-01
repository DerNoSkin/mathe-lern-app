/* Darstellung, Eingabe, Dialoge und Ton. Regeln stehen in core.js, Zeichnungen in art.js / menu.js. */
{
  const { W, H, TYPES, N, FLY, STEP, Game, dir, rad } = Core;
  const $ = id => document.getElementById(id);
  const cv = $('c'), ctx = cv.getContext('2d'), calm = matchMedia('(prefers-reduced-motion:reduce)').matches;
  const clamp = (x, a = 0, b = 1) => Math.max(a, Math.min(b, x)), lerp = (a, b, t) => a + (b - a) * t;
  const smooth = t => t * t * (3 - 2 * t), rnd = (a, b) => a + Math.random() * (b - a);

  // ---------- Spielstand ----------
  const PRICE = 80, SLOT_PRICE = 100, REWARD = 60;
  const save = { level: 1, coins: 300, boost: { vip: 1, sort: 1, mix: 1 }, mute: false };
  try { const s = JSON.parse(localStorage.getItem('bus-party')); if (s && s.level > 0) Object.assign(save, s, { boost: { ...save.boost, ...s.boost } }); } catch (e) {}
  const store = () => { try { localStorage.setItem('bus-party', JSON.stringify(save)); } catch (e) {} };

  // ---------- Ton ----------
  let ac = null;
  function tone(f, d, { to = f, type = 'sine', v = .12, at = 0 } = {}) {
    if (save.mute || !ac) return;
    const t = ac.currentTime + at, o = ac.createOscillator(), g = ac.createGain();
    o.type = type; o.frequency.setValueAtTime(f, t); o.frequency.exponentialRampToValueAtTime(to, t + d);
    g.gain.setValueAtTime(v, t); g.gain.exponentialRampToValueAtTime(.0008, t + d);
    o.connect(g).connect(ac.destination); o.start(t); o.stop(t + d);
  }
  const wake = () => { try { ac = ac || new (window.AudioContext || window.webkitAudioContext)(); if (ac.state !== 'running') ac.resume(); } catch (e) {} };
  const sfx = {
    tap: () => tone(520, .09, { to: 760 }), drive: () => tone(95, .5, { to: 190, type: 'sawtooth', v: .045 }),
    bump: () => tone(170, .16, { to: 65, type: 'square', v: .09 }), no: () => { tone(240, .13, { type: 'square', v: .06 }); tone(180, .18, { type: 'square', v: .06, at: .12 }); },
    sit: n => tone(430 + n * 11, .07, { to: 620 + n * 11, v: .05 }),
    full: () => [660, 880, 1100].forEach((f, i) => tone(f, .16, { at: i * .07, v: .09 })),
    win: () => [523, 659, 784, 1047, 784, 1047].forEach((f, i) => tone(f, .26, { at: i * .12, type: 'triangle', v: .15 })),
    lose: () => [392, 330, 262].forEach((f, i) => tone(f, .32, { at: i * .2, type: 'triangle', v: .14 })),
  };

  // ---------- Bildschirm ----------
  let view, scale = 1, bg = null, bgKey = '';
  function resize() {
    const w = cv.clientWidth || innerWidth, h = cv.clientHeight || innerHeight, dpr = Math.min(devicePixelRatio || 1, 2.5);
    cv.width = Math.round(w * dpr); cv.height = Math.round(h * dpr);
    scale = Math.min(cv.width / W, cv.height / H);
    const vw = cv.width / scale, vh = cv.height / scale;
    view = { x0: (W - vw) / 2, y0: (H - vh) / 2, x1: (W + vw) / 2, y1: (H + vh) / 2 };
  }
  addEventListener('resize', resize); resize();
  const world = c => c.setTransform(scale, 0, 0, scale, -view.x0 * scale, -view.y0 * scale);
  function drawBg(theme) {
    const key = [theme, cv.width, cv.height].join();
    if (key !== bgKey) { bgKey = key; bg = document.createElement('canvas'); bg.width = cv.width; bg.height = cv.height;
      const c = bg.getContext('2d'); world(c); Art.scene(c, view, theme); }
    ctx.setTransform(1, 0, 0, 1, 0, 0); ctx.drawImage(bg, 0, 0); world(ctx);
  }

  // ---------- Wege der Leute ----------
  const R = 53, CX0 = 238, CX1 = 354, CY = 295, ARC = Math.PI * R, STR = CX1 - CX0, P = 2 * STR + 2 * ARC, PITCH = P / N;
  function ring(s) { // s=0 am Ausgang, im Uhrzeigersinn; n = Richtung nach aussen
    s = ((s % P) + P) % P; let u = s, f;
    if (u < STR / 2) return { x: W / 2 - u, y: CY + R, nx: 0, ny: 1 }; u -= STR / 2;
    if (u < ARC) { f = u / R; return { x: CX0 - R * Math.sin(f), y: CY + R * Math.cos(f), nx: -Math.sin(f), ny: Math.cos(f) }; } u -= ARC;
    if (u < STR) return { x: CX0 + u, y: CY - R, nx: 0, ny: -1 }; u -= STR;
    if (u < ARC) { f = u / R; return { x: CX1 + R * Math.sin(f), y: CY - R * Math.cos(f), nx: Math.sin(f), ny: -Math.cos(f) }; } u -= ARC;
    return { x: CX1 - u, y: CY + R, nx: 0, ny: 1 };
  }
  const ROW = 17, feed = []; // feed[i] = Punkt auf der linken Zufahrt, i px hinter der Spitze
  { const B = [[30, -60], [40, 130], [55, 262], [134, 284]], raw = [];
    for (let i = 0; i <= 400; i++) { const t = 1 - i / 400, m = 1 - t, c = [m * m * m, 3 * m * m * t, 3 * m * t * t, t * t * t];
      raw.push([0, 1].map(k => c.reduce((a, w, j) => a + w * B[j][k], 0))); }
    raw.push([30 - 40, -60 - 760]);
    let d = 0;
    for (let i = 1; i < raw.length; i++) { const [ax, ay] = raw[i - 1], [bx, by] = raw[i], l = Math.hypot(bx - ax, by - ay);
      while (feed.length <= d + l) { const t = (feed.length - d) / l; feed.push({ x: lerp(ax, bx, t), y: lerp(ay, by, t), nx: -(by - ay) / l, ny: (bx - ax) / l }); }
      d += l; } }
  const onFeed = (side, d) => { const p = feed[Math.round(d)]; if (!p) return null;
    return side === 'left' ? p : { x: W - p.x, y: p.y, nx: -p.nx, ny: p.ny }; };
  const LANE = [-25.5, -8.5, 8.5, 25.5];

  // ---------- Zustand ----------
  let screen = 'menu', g = null, lvl = 1, vis = [], fx = [], flying = [], inLoop = [], qOff, intro = 0, paused = false, mode = null, hint = false;
  let T = 0, pressed = null, wipe = null, idle = 0, endAt = 0;
  const theme = () => Math.floor((lvl - 1) / 5) % 4;

  function levelData(n) { // nach dem letzten Level geht es gespiegelt von vorne los
    const L = LEVELS[(n - 1) % LEVELS.length], flip = Math.floor((n - 1) / LEVELS.length) % 2;
    return flip ? { ...L, vehicles: L.vehicles.map(v => ({ ...v, x: W - v.x, a: -v.a })) } : L;
  }
  function start(n) {
    lvl = n; g = new Game(levelData(n)); screen = 'game'; paused = false; mode = null; hint = n === 1; endAt = 0; idle = 0;
    vis = g.vehicles.map(v => ({ v, x: v.x, y: v.y, a: v.a, s: 1, n: 0, anim: null }));
    fx = []; flying = []; inLoop = Array(N).fill(null); qOff = { left: 620, right: 620 }; intro = 1.5;
    toast(n === 1 ? 'Tippe Fahrzeuge an! Gleiche Farben steigen ein.' : n === 2 ? 'Der Pfeil zeigt, wohin ein Auto fährt.' : g.level.name, 2600);
  }
  const go = fn => { if (!wipe) wipe = { t: 0, fn }; };

  // ---------- Dialoge ----------
  let toastT;
  function toast(s, ms = 1400) { const e = $('toast'); e.textContent = s; e.classList.add('on'); clearTimeout(toastT); toastT = setTimeout(() => e.classList.remove('on'), ms); }
  function dialog(title, cls, html, buttons) { // html stammt nur aus festem Text und Zahlen
    paused = true; const b = $('box'); b.className = cls; b.innerHTML = `<h2>${title}</h2>${html}`;
    for (const [label, fn, o = {}] of buttons) { const e = document.createElement('button'); e.innerHTML = label; e.disabled = !!o.off; if (o.go) e.className = 'go';
      e.onclick = () => { wake(); sfx.tap(); $('dlg').hidden = true; paused = false; fn(); }; b.append(e); }
    $('dlg').hidden = false;
  }
  const pauseMenu = () => dialog('Pause', '', '', [
    ['Weiter', () => {}, { go: 1 }], ['Neu starten', () => go(() => start(lvl))],
    [save.mute ? 'Ton einschalten' : 'Ton ausschalten', () => { save.mute = !save.mute; store(); pauseMenu(); }], ['Zum Menü', toMenu]]);
  const toMenu = () => go(() => { screen = 'menu'; g = null; });
  const pay = n => { if (save.coins < n) return false; save.coins -= n; store(); return true; };
  function buySlot() {
    dialog('Mehr Platz?', '', `<p>Ein zusätzlicher Parkplatz für dieses Level. Du hast ${save.coins} Münzen.</p>`, [
      [`Freischalten für ${SLOT_PRICE} Münzen`, () => { if (pay(SLOT_PRICE)) g.unlock(); }, { go: 1, off: save.coins < SLOT_PRICE }], ['Abbrechen', () => {}]]);
  }
  function won() {
    save.coins += REWARD; save.level = Math.max(save.level, lvl + 1); store(); sfx.win();
    dialog('Geschafft!', 'win', `<p>Level ${lvl} ist gelöst, alle sind unterwegs.</p><p class="big">+${REWARD} Münzen</p>`, [
      ['Nächstes Level', () => go(() => start(lvl + 1)), { go: 1 }], ['Zum Menü', toMenu]]);
  }
  function lost() {
    sfx.lose(); const b = [];
    if (g.slots.some(s => !s.vip && !s.open)) b.push([`Extra Parkplatz<small>${SLOT_PRICE} Münzen, du hast ${save.coins}</small>`, () => { if (pay(SLOT_PRICE)) g.unlock(); }, { go: 1, off: save.coins < SLOT_PRICE }]);
    if (save.boost.sort) b.push(['Leute anordnen<small>Noch ' + save.boost.sort + '-mal</small>', () => { g.status = 'play'; useSort(); }, { go: 1 }]);
    dialog('Alles voll!', 'lose', '<p>Kein Parkplatz ist frei, und niemand im Kreisel passt zu deinen Fahrzeugen.</p>', [...b, ['Nochmal', () => go(() => start(lvl))], ['Zum Menü', toMenu]]);
  }

  // ---------- Hilfen ----------
  const spend = k => { save.boost[k]--; store(); };
  const useSort = () => { if (g.arrange()) spend('sort'); else toast('Gerade gibt es nichts zu ordnen'); };
  function booster(k) {
    if (mode) { mode = null; $('toast').classList.remove('on'); if (k === 'vip') return; }
    if (!save.boost[k]) { const name = { vip: 'VIP', sort: 'Anordnen', mix: 'Mischen' }[k];
      const what = { vip: 'Ein beliebiges Fahrzeug fliegt auf den VIP-Platz.', sort: 'Passende Leute rücken im Kreisel vor.', mix: 'Die Fahrzeugfarben werden neu verteilt.' }[k];
      return dialog(name, '', `<p>${what} Du hast ${save.coins} Münzen.</p>`, [
        [`Kaufen für ${PRICE} Münzen`, () => { if (pay(PRICE)) { save.boost[k]++; store(); booster(k); } }, { go: 1, off: save.coins < PRICE }], ['Abbrechen', () => {}]]); }
    if (k === 'vip') { if (g.slots[0].v) return toast('Der VIP-Platz ist belegt'); mode = 'vip'; toast('Wähle ein Fahrzeug für den VIP-Platz', 4000); }
    if (k === 'sort') useSort();
    if (k === 'mix') { if (g.shuffle()) spend('mix'); else toast('Hier lässt sich nichts mischen'); }
  }
  const BTN = [
    { id: 'restart', x: 46, y: 127, w: 52, h: 56, act: () => dialog('Neu starten?', '', '<p>Das Level beginnt von vorne.</p>', [['Neu starten', () => go(() => start(lvl)), { go: 1 }], ['Abbrechen', () => {}]]) },
    { id: 'pause', x: 546, y: 127, w: 52, h: 56, act: pauseMenu },
    { id: 'vip', x: 130, y: 1158, w: 126, h: 84, label: 'VIP', act: () => booster('vip') },
    { id: 'sort', x: 296, y: 1158, w: 126, h: 84, label: 'Anordnen', act: () => booster('sort') },
    { id: 'mix', x: 462, y: 1158, w: 126, h: 84, label: 'Mischen', act: () => booster('mix') }];

  // ---------- Ereignisse aus der Spiellogik ----------
  function puff(x, y, n = 1, r = 9) { if (calm) n = Math.min(n, 1); while (n--) fx.push({ k: 'smoke', x: x + rnd(-6, 6), y: y + rnd(-6, 6), vx: rnd(-22, 22), vy: rnd(-30, 8), r: rnd(r * .6, r * 1.2), t: 0, d: rnd(.4, .8) }); }
  function confetti(x, y, n) { if (calm) return; while (n--) fx.push({ k: 'conf', x, y, vx: rnd(-170, 170), vy: rnd(-260, -40), c: Art.PAL[Core.COLORS[n % 9]].base, r: rnd(3, 6), a: rnd(0, 6), t: 0, d: rnd(.7, 1.3) }); }
  // Ecken des Fahrwegs abrunden und gleichmäßig abtasten
  function sample(p) {
    const q = [p[0]];
    for (let i = 1; i < p.length - 1; i++) { const a = p[i - 1], b = p[i], c = p[i + 1], la = Math.hypot(a.x - b.x, a.y - b.y), lc = Math.hypot(c.x - b.x, c.y - b.y);
      if (la < 1 || lc < 1) continue; const r = Math.min(30, la / 2, lc / 2);
      const s = { x: b.x + (a.x - b.x) * r / la, y: b.y + (a.y - b.y) * r / la }, e = { x: b.x + (c.x - b.x) * r / lc, y: b.y + (c.y - b.y) * r / lc };
      for (let t = 0; t <= 1.001; t += .125) { const m = 1 - t; q.push({ x: m * m * s.x + 2 * m * t * b.x + t * t * e.x, y: m * m * s.y + 2 * m * t * b.y + t * t * e.y }); } }
    q.push(p[p.length - 1]); let L = 0; q[0].d = 0;
    for (let i = 1; i < q.length; i++) q[i].d = L += Math.hypot(q[i].x - q[i - 1].x, q[i].y - q[i - 1].y);
    return q;
  }
  function along(q, d) { let i = 1; while (i < q.length - 1 && q[i].d < d) i++; const a = q[i - 1], b = q[i], l = b.d - a.d || 1, t = clamp((d - a.d) / l);
    return { x: lerp(a.x, b.x, t), y: lerp(a.y, b.y, t), a: Math.atan2(b.x - a.x, a.y - b.y) * 180 / Math.PI }; }
  const turn = (a, b, t) => a + ((((b - a) % 360) + 540) % 360 - 180) * t;

  const on = {
    bump({ v, by, d }) { const o = vis[v.id]; if (o.anim) return; o.anim = { k: 'bump', t: 0, d, by: vis[by.id], dur: .16 + d / 900 }; },
    noslot() { toast('Kein Parkplatz frei'); sfx.no(); },
    drive({ v, path, dur }) { const q = sample(path); vis[v.id].anim = { k: 'drive', t: 0, dur, q, L: q[q.length - 1].d, sm: 0 }; sfx.drive(); },
    fly({ v, slot, dur }) { const o = vis[v.id]; o.anim = { k: 'fly', t: 0, dur, x: o.x, y: o.y, a: o.a, slot }; sfx.drive(); },
    park({ v }) { const o = vis[v.id], s = g.slots[v.slot]; o.anim = null; Object.assign(o, { x: s.x, y: s.y, a: s.a, s: 1 }); puff(s.x + 12, s.y + 34, 4); },
    board({ v, c }) { const p = ring(0), s = g.slots[v.slot];
      LANE.forEach((l, i) => flying.push({ x: p.x + p.nx * l, y: p.y + p.ny * l, c, o: vis[v.id], tx: s.x + 4, ty: s.y - 12, t: -(3 - i) * .09, d: FLY - .29 })); },
    enter({ side, i }) { const p = onFeed(side, qOff[side]); inLoop[i] = { p, t: 0 }; qOff[side] += ROW; if (side === 'right') idle = 0; },
    full({ v }) { const o = vis[v.id]; confetti(o.x, o.y - 20, 26); puff(o.x, o.y, 5, 13); sfx.full(); },
    leave({ v }) { const o = vis[v.id]; o.anim = { k: 'leave', t: 0, x: o.x, y: o.y, sm: 0 }; },
    unlock({ slot }) { confetti(slot.x, slot.y, 16); sfx.full(); },
    shuffle() { vis.forEach(o => { if (o.v.state === 'lot' && !o.anim) o.anim = { k: 'pop', t: -rnd(0, .2), dur: .35 }; }); sfx.full(); },
    arrange() { for (let i = 0; i < N; i++) { const p = ring((i + g.k) % N * PITCH); if (g.loop[i] && i % 2) puff(p.x, p.y, 1, 14); } sfx.full(); },
    won() { endAt = .9; }, lost() { endAt = .5; },
  };
  function updateVehicle(o, dt) {
    const m = o.anim; if (!m) return; m.t += dt; const u = clamp(m.t / m.dur), v = o.v;
    if (m.k === 'drive') { const p = along(m.q, m.L * (u < .2 ? u * u * 2.5 : .1 + (u - .2) * 1.125));
      o.a = turn(o.a, p.a, 1 - Math.exp(-dt * 22)); o.x = p.x; o.y = p.y;
      if ((m.sm -= dt) < 0) { m.sm = .035; const d = dir(o.a), l = TYPES[v.t].l / 2; puff(o.x - d.x * l, o.y - d.y * l); }
    } else if (m.k === 'fly') { const e = smooth(u); o.x = lerp(m.x, m.slot.x, e); o.y = lerp(m.y, m.slot.y, e) - Math.sin(u * Math.PI) * 40; o.a = turn(m.a, m.slot.a, e); o.s = 1 + Math.sin(u * Math.PI) * .45;
    } else if (m.k === 'bump') { const d = dir(v.a), h = m.dur * .5, f = m.t < h ? m.t / h : 1 - (m.t - h) / (m.dur * .9);
      o.x = v.x + d.x * m.d * clamp(f); o.y = v.y + d.y * m.d * clamp(f);
      if (m.t >= h && !m.hit) { m.hit = 1; const l = TYPES[v.t].l / 2; puff(o.x + d.x * l, o.y + d.y * l, 4, 8); sfx.bump(); if (!m.by.anim) m.by.anim = { k: 'shake', t: 0, dur: .3 }; }
      if (f <= 0) { o.anim = null; o.x = v.x; o.y = v.y; }
    } else if (m.k === 'shake') { o.x = v.x + Math.sin(m.t * 60) * 3 * (1 - u); if (u >= 1) { o.anim = null; o.x = v.x; }
    } else if (m.k === 'pop') { o.s = 1 + Math.sin(u * Math.PI) * .25; if (u >= 1) { o.anim = null; o.s = 1; }
    } else if (m.k === 'leave') { const e = smooth(clamp(m.t / .32)), q = Math.max(0, m.t - .28);
      o.x = m.x + 26 * e + 900 * q * q; o.y = lerp(m.y, 532, e); o.a = turn(Core.SLOTS[0].a, 90, e);
      if ((m.sm -= dt) < 0) { m.sm = .035; puff(o.x - TYPES[v.t].l / 2, o.y + 4); }
      if (o.x > view.x1 + 80) { o.anim = null; o.gone = true; } }
  }
  function update(dt) {
    if (!paused && !(wipe && wipe.t < .5)) {
      if (intro > 0) intro -= dt; else { g.update(dt); idle += dt; }
      for (const s of ['left', 'right']) qOff[s] = Math.max(0, qOff[s] - (95 + 3 * qOff[s]) * dt);
      for (const e of g.events.splice(0)) on[e.type]?.(e);
      if (endAt > 0 && (endAt -= dt) <= 0) g.status === 'won' ? won() : lost();
    }
    vis.forEach(o => updateVehicle(o, dt));
    inLoop.forEach(l => l && (l.t += dt));
    for (const f of flying) { f.t += dt; if (f.t >= f.d) { f.o.n++; sfx.sit(f.o.n % 24); } }
    flying = flying.filter(f => f.t < f.d);
    for (const f of fx) { f.t += dt; f.x += f.vx * dt; f.y += f.vy * dt; if (f.k === 'conf') f.vy += 520 * dt; }
    fx = fx.filter(f => f.t < f.d);
  }

  // ---------- Zeichnen ----------
  function text(s, x, y, size, fill = '#fff', line = '#2c3050', lw = size * .22) {
    ctx.font = `800 ${size}px "Baloo 2",system-ui,sans-serif`; ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.lineJoin = 'round';
    if (lw) { ctx.lineWidth = lw; ctx.strokeStyle = line; ctx.strokeText(s, x, y + 1.5); } ctx.fillStyle = fill; ctx.fillText(s, x, y);
  }
  function drawVehicle(o) {
    const lot = o.v.state === 'lot', m = o.anim;
    ctx.save(); ctx.translate(o.x, o.y); ctx.rotate(rad(o.a)); let s = o.s;
    if (mode === 'vip' && lot) s *= 1 + Math.sin(T * 7 + o.v.id) * .04;
    if (hint && o === hintCar()) s *= 1 + Math.sin(T * 6) * .06;
    ctx.scale(s, s); if (m && m.k === 'fly') Art.heli(ctx, T);
    Art.vehicle(ctx, o.v.t, o.v.c, { arrow: lot || (m && m.k !== 'leave') });
    ctx.restore();
  }
  const hintCar = () => vis.find(o => g.isFree(o.v));
  function drawPeople() {
    const L = [];
    const row = (p, c, seed) => { for (let i = 0; i < 4; i++) L.push({ x: p.x + p.nx * LANE[i], y: p.y + p.ny * LANE[i] + (calm ? 0 : Math.sin(T * 9 + seed * 1.3 + i) * .9), c }); };
    for (const side of ['left', 'right']) g[side].some((c, j) => { const p = onFeed(side, j * ROW + qOff[side]); if (!p || p.y < view.y0 - 60) return true; row(p, c, j); });
    const f = intro > 0 ? 0 : g.frac;
    g.loop.forEach((c, i) => { if (!c) return; let p = ring(((i + g.k) % N + f) * PITCH); const e = inLoop[i];
      if (e && e.p && e.t < .28) { const u = smooth(e.t / .28); p = { x: lerp(e.p.x, p.x, u), y: lerp(e.p.y, p.y, u), nx: lerp(e.p.nx, p.nx, u), ny: lerp(e.p.ny, p.ny, u) };
        const n = Math.hypot(p.nx, p.ny) || 1; p.nx /= n; p.ny /= n; }
      row(p, c, i); });
    for (const q of flying) { const u = clamp(q.t / q.d), m = 1 - u, gx = lerp(q.x, W / 2, .6), gy = 402;
      L.push({ x: m * m * q.x + 2 * m * u * gx + u * u * q.tx, y: m * m * q.y + 2 * m * u * gy + u * u * q.ty - Math.abs(Math.sin(u * 12)) * 4, c: q.c, s: u > .85 ? 1 - (u - .85) * 3 : 1 }); }
    L.sort((a, b) => a.y - b.y); for (const p of L) Art.person(ctx, p.x, p.y, p.c, p.s || 1);
  }
  function drawGame() {
    drawBg(theme());
    const free = g.slots.filter(s => !s.vip && s.open && !s.v);
    for (const s of g.slots) Art.slot(ctx, s, { hot: free.length === 1 && free[0] === s && T % 1 < .5 });
    const on = vis.filter(o => !o.gone).sort((a, b) => a.y - b.y), still = o => o.v.state === 'lot';
    on.filter(o => !still(o) && !(o.anim && o.anim.k !== 'pop')).forEach(drawVehicle);
    drawPeople();
    on.filter(still).forEach(drawVehicle);
    for (const f of fx) { const u = f.t / f.d;
      if (f.k === 'smoke') Art.smoke(ctx, f.x, f.y, f.r * (.7 + u * .7), 1 - u);
      else { ctx.save(); ctx.translate(f.x, f.y); ctx.rotate(f.a + f.t * 9); ctx.globalAlpha = Math.min(1, 3 - 3 * u); ctx.fillStyle = f.c; ctx.fillRect(-f.r / 2, -f.r, f.r, f.r * 1.6); ctx.restore(); } }
    on.filter(o => !still(o) && o.anim).forEach(drawVehicle);
    for (const o of on) if (o.v.state === 'parked' || o.v.state === 'leaving') { const s = g.slots[o.v.slot], n = o.v.cap - o.n;
      ctx.fillStyle = Art.PAL[o.v.c].dark; ctx.beginPath(); ctx.roundRect(s.x - 15, 511, 38, 25, 7); ctx.fill(); text(n > 0 ? n : '✓', s.x + 4, 525, 20, '#fff', '', 0); }
    if (idle > 5 && g.right.length && g.status === 'play') { ctx.save(); ctx.globalAlpha = clamp(idle - 5); ctx.font = '36px system-ui'; ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.fillStyle = '#000';
      ctx.fillText(['😒', '😩', '😤', '🥱'][Math.floor(T / 3) % 4], 484, 196 + Math.sin(T * 3) * 4); ctx.restore(); }
    text('Level ' + lvl, W / 2, 122, 31);
    const all = g.total || 1; ctx.fillStyle = '#2c305066'; ctx.beginPath(); ctx.roundRect(226, 146, 140, 12, 6); ctx.fill();
    if (g.done) { ctx.fillStyle = '#5fe04a'; ctx.beginPath(); ctx.roundRect(228, 148, Math.max(8, 136 * g.done / all), 8, 4); ctx.fill(); }
    for (const b of BTN) { const n = save.boost[b.id]; Art.uiButton(ctx, b.x, b.y, b.w, b.h, b.id, { pressed: pressed === b, label: b.label, badge: n === undefined ? undefined : n || '+' }); }
    if (hint && intro <= 0) { const o = hintCar(); if (o) { ctx.font = '52px system-ui'; ctx.fillStyle = '#000'; ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.fillText('👆', o.x + 8, o.y + 42 + Math.sin(T * 6) * 7); } }
  }
  function drawWipe() { // Himmel fährt über das Bild
    const h = view.y1 - view.y0, w = view.x1 - view.x0, y = view.y0 + (wipe.t < .5 ? smooth(wipe.t * 2) - 1 : smooth(wipe.t * 2 - 1)) * h * 1.12, hh = h * 1.12;
    const gr = ctx.createLinearGradient(0, y, 0, y + hh); gr.addColorStop(0, '#4b93f0'); gr.addColorStop(1, '#63bdfa'); ctx.fillStyle = gr; ctx.fillRect(view.x0, y, w, hh);
    for (let i = 0; i < 16; i++) { const cx = view.x0 + (i * .381 % 1) * w, cy = y + ((i + .5) / 16) * hh, r = 20 + i * 7 % 22; ctx.fillStyle = '#ffffffd9'; ctx.beginPath();
      for (const [a, b, c] of [[-1.3, .2, .7], [0, -.2, 1], [1.2, .2, .75], [2, .4, .5], [-2, .4, .45]]) { ctx.moveTo(cx + a * r + c * r, cy + b * r); ctx.arc(cx + a * r, cy + b * r, c * r, 0, 7); } ctx.fill(); }
  }
  let last = performance.now();
  function frame(now) {
    const dt = Math.min(.05, Math.max(0, now - last) / 1000); last = now; T += dt;
    if (screen === 'game') update(dt);
    world(ctx);
    if (screen === 'menu') MenuScene.draw(ctx, T, view, { level: save.level, coins: save.coins, pressed: pressed === 'play' }); else drawGame();
    if (wipe) { const a = wipe.t; wipe.t += dt / 1.1; if (a < .5 && wipe.t >= .5) { wipe.t = .5; wipe.fn(); } world(ctx); if (wipe.t < 1) drawWipe(); else wipe = null; }
    requestAnimationFrame(frame);
  }

  // ---------- Eingabe ----------
  const at = e => { const r = cv.getBoundingClientRect(), k = cv.width / r.width / scale; return { x: (e.clientX - r.left) * k + view.x0, y: (e.clientY - r.top) * k + view.y0 }; };
  const inBtn = (b, p) => Math.abs(p.x - b.x) < b.w / 2 + 10 && Math.abs(p.y - b.y) < b.h / 2 + 12;
  const inPlay = p => { const b = MenuScene.playButton; return p.x > b.x && p.x < b.x + b.w && p.y > b.y && p.y < b.y + b.h; };
  function carAt(p) { let best = null, bd = Infinity;
    for (const o of vis) if (o.v.state === 'lot') { const d = dir(o.v.a), x = p.x - o.v.x, y = p.y - o.v.y, t = TYPES[o.v.t];
      const e = Math.max(Math.abs(x * d.x + y * d.y) - t.l / 2, Math.abs(-x * d.y + y * d.x) - t.w / 2); if (e < 9 && e < bd) { bd = e; best = o; } }
    return best; }
  cv.addEventListener('pointerdown', e => {
    wake(); if (wipe || paused) return; const p = at(e);
    if (screen === 'menu') { if (inPlay(p)) { pressed = 'play'; sfx.tap(); } return; }
    if (endAt > 0) return;
    const b = BTN.find(b => inBtn(b, p)); if (b) { pressed = b; sfx.tap(); return; }
    const o = carAt(p);
    if (o) { if (mode === 'vip') { if (g.vip(o.v)) { spend('vip'); hint = false; } mode = null; $('toast').classList.remove('on'); }
      else if (!o.anim || o.anim.k === 'shake') { const r = g.tap(o.v); if (r === 'go') hint = false; } return; }
    const s = g.slots.find(s => !s.open && !s.vip && Math.abs(p.x - s.x) < 27 && Math.abs(p.y - s.y) < 42); if (s) { sfx.tap(); buySlot(); }
  });
  addEventListener('pointerup', e => { const b = pressed; pressed = null; if (!b || wipe || paused) return; wake(); const p = at(e);
    if (b === 'play') { if (inPlay(p)) go(() => start(save.level)); } else if (screen === 'game' && inBtn(b, p)) b.act(); });
  addEventListener('pointercancel', () => pressed = null);
  cv.addEventListener('contextmenu', e => e.preventDefault());
  addEventListener('keydown', e => { if (wipe || paused) return;
    if (screen === 'menu' && (e.key === 'Enter' || e.key === ' ')) go(() => start(save.level)); else if (screen === 'game' && e.key === 'Escape') pauseMenu(); });

  window.App = { get g() { return g; }, get view() { return view; }, save, start, go }; // zum Testen
  requestAnimationFrame(frame);
}
