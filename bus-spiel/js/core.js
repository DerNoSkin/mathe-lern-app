/* Spiellogik ohne Grafik. Läuft im Browser (window.Core) und in Node (require).
   Logische Spielfläche: 592 x 1280. Winkel a in Grad im Uhrzeigersinn, 0 = Nase nach oben. */
(function (root) {
  const W = 592, H = 1280;
  const COLORS = ['yellow', 'blue', 'green', 'red', 'purple', 'orange', 'cyan', 'pink', 'teal'];
  // l = Länge (Fahrtrichtung), w = Breite, seats = Plätze, immer Vielfache von 4 (eine Reihe = 4 Leute)
  const TYPES = {
    car: { l: 60, w: 34, seats: 16 },
    van: { l: 68, w: 32, seats: 24 },
    bus: { l: 92, w: 36, seats: 40 },
  };
  const LOT = { x0: 34, y0: 592, x1: 558, y1: 1076 };     // hier stehen die Fahrzeuge (komplett darin)
  const RING = { x0: 15, y0: 574, x1: 577, y1: 1094 };    // Fahrspur aussen herum
  const SLOTS = [106, 161, 216, 271, 326, 381, 436, 491].map((x, i) => ({ x, y: 468, a: -20, vip: i === 0 }));
  const BASE_SLOTS = 4;                                   // Plätze 1..4 offen, 5..7 freischaltbar
  const N = 32;                                           // Reihen im Kreisel
  const STEP = 0.19;                                      // Sekunden pro Kreisel-Schritt
  const JL = N / 4, JR = 3 * N / 4;                       // Einmündung links / rechts (0 = Ausgang)
  const FLY = 0.75;                                       // Laufzeit einer Reihe zum Fahrzeug
  const DRIVE = 760;                                      // px/s

  const rad = a => a * Math.PI / 180;
  const dir = a => ({ x: Math.sin(rad(a)), y: -Math.cos(rad(a)) });

  function half(v, pad) { const t = TYPES[v.t]; return { l: t.l / 2 + pad, w: t.w / 2 + pad }; }
  function proj(v, h, ax) {
    const d = dir(v.a), c = v.x * ax.x + v.y * ax.y;
    const r = h.l * Math.abs(d.x * ax.x + d.y * ax.y) + h.w * Math.abs(-d.y * ax.x + d.x * ax.y);
    return [c - r, c + r];
  }
  // Abstand, den v in Fahrtrichtung fahren kann, bis es o berührt (Infinity = frei)
  function sweep(v, o, pad) {
    const D = dir(v.a), dO = dir(o.a), hv = half(v, pad), ho = half(o, pad);
    let t0 = -Infinity, t1 = Infinity;
    for (const ax of [D, { x: -D.y, y: D.x }, dO, { x: -dO.y, y: dO.x }]) {
      const [a0, a1] = proj(v, hv, ax), [b0, b1] = proj(o, ho, ax), s = D.x * ax.x + D.y * ax.y;
      if (Math.abs(s) < 1e-9) { if (a1 <= b0 || b1 <= a0) return Infinity; continue; }
      let e = (b0 - a1) / s, f = (b1 - a0) / s; if (e > f) [e, f] = [f, e];
      t0 = Math.max(t0, e); t1 = Math.min(t1, f);
    }
    return t0 < t1 && t1 > 0 ? Math.max(0, t0) : Infinity;
  }
  // Echte Überlappung zweier Fahrzeuge (pad > 0 verlangt Abstand)
  function overlap(a, b, pad = 0) {
    for (const v of [a, b]) { const D = dir(v.a);
      for (const ax of [D, { x: -D.y, y: D.x }]) {
        const [p0, p1] = proj(a, half(a, pad / 2), ax), [q0, q1] = proj(b, half(b, pad / 2), ax);
        if (p1 <= q0 || q1 <= p0) return false;
      } }
    return true;
  }
  // Nächstes Hindernis: {d, by} oder null wenn freie Fahrt
  function blocker(v, list) {
    let best = null;
    for (const o of list) if (o !== v && (o.state === undefined || o.state === 'lot')) {
      const d = sweep(v, o, -1.5); if (d < Infinity && (!best || d < best.d)) best = { d, by: o };
    }
    return best;
  }
  const len = p => { let s = 0; for (let i = 1; i < p.length; i++) s += Math.hypot(p[i].x - p[i - 1].x, p[i].y - p[i - 1].y); return s; };

  // Fahrweg vom Stellplatz über den Aussenring in die Parklücke
  function route(v, slot) {
    const d = dir(v.a), R = RING, p = [{ x: v.x, y: v.y }];
    const tx = d.x > 1e-6 ? (R.x1 - v.x) / d.x : d.x < -1e-6 ? (R.x0 - v.x) / d.x : Infinity;
    const ty = d.y > 1e-6 ? (R.y1 - v.y) / d.y : d.y < -1e-6 ? (R.y0 - v.y) / d.y : Infinity;
    const t = Math.min(tx, ty), e = { x: v.x + d.x * t, y: v.y + d.y * t };
    p.push(e);
    if (ty <= tx && d.y > 0) { // unten raus: zur näheren Seite
      const sx = (d.x < -0.05 || (Math.abs(d.x) <= 0.05 && v.x < W / 2)) ? R.x0 : R.x1;
      p.push({ x: sx, y: R.y1 }, { x: sx, y: 540 });
    } else if (tx < ty) p.push({ x: e.x, y: 540 });
    else p.push({ x: e.x + d.x * 20, y: 540 });
    const sd = dir(slot.a);
    p.push({ x: slot.x - sd.x * 72, y: 540 }, { x: slot.x, y: slot.y });
    return p;
  }

  class Game {
    /* level = {name, vehicles:[{t,c,x,y,a}], left:[[farbe,reihen],..], right:[..]}  (erster Eintrag = vorne in der Schlange) */
    constructor(level) {
      this.level = level;
      this.vehicles = level.vehicles.map((v, i) => ({ ...v, id: i, state: 'lot', cap: TYPES[v.t].seats, load: 0, boarded: 0, slot: -1 }));
      const ex = q => q.flatMap(([c, n]) => Array.from({ length: n }, () => c));
      this.left = ex(level.left); this.right = ex(level.right);
      this.loop = Array(N).fill(null);      // Farbe oder null, Platz i steht an Position (i + k) % N
      this.k = 0; this.acc = 0; this.time = 0;
      this.slots = SLOTS.map((s, i) => ({ ...s, i, open: i >= 1 && i <= BASE_SLOTS, v: null }));
      this.timers = []; this.events = []; this.status = 'play';
      this.total = this.left.length + this.right.length; this.done = 0;
    }
    emit(type, data) { this.events.push({ type, ...data }); }
    after(s, fn) { this.timers.push({ at: this.time + s, fn }); }
    freeSlot() { return this.slots.find(s => s.open && !s.vip && !s.v) || null; }
    blocker(v) { return blocker(v, this.vehicles); }
    isFree(v) { return v.state === 'lot' && !this.blocker(v); }
    atPos(p) { return ((p - this.k) % N + N) % N; }       // Index im loop an Position p

    // Antippen. Ergebnis: 'go' | 'blocked' | 'noslot' | 'no'
    tap(v) {
      if (this.status !== 'play' || v.state !== 'lot') return 'no';
      const b = this.blocker(v);
      if (b) { this.emit('bump', { v, by: b.by, d: b.d }); return 'blocked'; }
      const s = this.freeSlot();
      if (!s) { this.emit('noslot', { v }); return 'noslot'; }
      const path = route(v, s), dur = Math.max(0.5, len(path) / DRIVE);
      this.send(v, s, dur); this.emit('drive', { v, path, dur });
      return 'go';
    }
    send(v, s, dur) {
      v.state = 'driving'; v.slot = s.i; s.v = v;
      this.after(dur, () => { v.state = 'parked'; this.emit('park', { v }); });
    }
    vip(v) { // beliebiges Fahrzeug auf den VIP-Platz fliegen
      const s = this.slots[0];
      if (this.status !== 'play' || v.state !== 'lot' || s.v) return false;
      this.send(v, s, 1.3); this.emit('fly', { v, slot: s, dur: 1.3 }); return true;
    }
    unlock() { const s = this.slots.find(s => !s.vip && !s.open); if (!s) return false;
      s.open = true; if (this.status === 'lost') this.status = 'play'; this.emit('unlock', { slot: s }); return true; }

    // Farben der Fahrzeuge gleicher Größe neu verteilen: fahrbereite bekommen gefragte Farben
    shuffle() {
      const lot = this.vehicles.filter(v => v.state === 'lot'), want = {};
      this.loop.forEach(c => c && (want[c] = (want[c] || 0) + 1));
      for (const v of this.vehicles) if (v.state === 'parked' || v.state === 'driving') want[v.c] = (want[v.c] || 0) - (v.cap - v.load) / 4;
      let changed = false;
      for (const t in TYPES) {
        const g = lot.filter(v => v.t === t), pool = g.map(v => v.c);
        g.sort((a, b) => this.isFree(b) - this.isFree(a));
        for (const v of g) {
          pool.sort((a, b) => (want[b] || 0) - (want[a] || 0) || Math.random() - .5);
          const c = pool.shift(); if (c !== v.c) changed = true; v.c = c; want[c] = (want[c] || 0) - v.cap / 4;
        }
      }
      this.emit('shuffle', {}); return changed;
    }
    // Passende Leute aus den Schlangen in den Kreisel tauschen
    arrange() {
      const need = {}; let n = 0;
      for (const v of this.vehicles) if (v.state === 'parked' || v.state === 'driving') need[v.c] = (need[v.c] || 0) + (v.cap - v.load) / 4;
      const keep = this.loop.map(c => c && need[c] > 0 ? (need[c]--, true) : false);
      for (let i = 0; i < N; i++) if (this.loop[i] && !keep[i]) {
        let q = null, j = -1;
        for (const c in need) if (need[c] > 0) for (const Q of [this.left, this.right]) {
          const x = Q.indexOf(c); if (x >= 0 && (j < 0 || x < j)) { q = Q; j = x; } }
        if (!q) break;
        need[q[j]]--; [q[j], this.loop[i]] = [this.loop[i], q[j]]; n++;
      }
      if (n) this.emit('arrange', {});
      return n > 0;
    }

    step() {
      this.k++;
      const g = this.atPos(0), c = this.loop[g];
      if (c) {
        const v = this.slots.map(s => s.v).find(v => v && v.state === 'parked' && v.c === c && v.load < v.cap);
        if (v) {
          this.loop[g] = null; v.load += 4;
          this.emit('board', { v, c });
          this.after(FLY, () => { v.boarded += 4; this.done++; this.emit('seated', { v });
            if (v.boarded >= v.cap) { v.state = 'leaving'; this.emit('full', { v });
              this.after(0.45, () => { this.slots[v.slot].v = null; v.state = 'gone'; this.emit('leave', { v });
                if (this.vehicles.every(v => v.state === 'gone')) { this.status = 'won'; this.emit('won', {}); } }); } });
        }
      }
      for (const [p, q, side] of [[JL, this.left, 'left'], [JR, this.right, 'right']]) {
        const i = this.atPos(p);
        if (!this.loop[i] && q.length) { this.loop[i] = q.shift(); this.emit('enter', { side, i, c: this.loop[i] }); }
      }
      if (this.stuck()) { this.status = 'lost'; this.emit('lost', {}); }
    }
    // Endgültig festgefahren: alle Plätze belegt, niemand im Kreisel passt, nichts bewegt sich mehr
    stuck() {
      if (this.freeSlot() || this.timers.length) return false;
      if (this.loop.includes(null) && this.left.length + this.right.length) return false;
      return !this.slots.some(s => s.v && s.v.load < s.v.cap && this.loop.includes(s.v.c));
    }
    update(dt) {
      if (this.status !== 'play') return;
      this.time += dt;
      const due = this.timers.filter(t => t.at <= this.time);
      this.timers = this.timers.filter(t => t.at > this.time);
      due.forEach(t => t.fn());
      this.acc += dt;
      while (this.acc >= STEP && this.status === 'play') { this.acc -= STEP; this.step(); }
    }
    get frac() { return this.acc / STEP; }
  }

  const Core = { W, H, COLORS, TYPES, LOT, RING, SLOTS, BASE_SLOTS, N, STEP, JL, JR, FLY, Game, dir, rad, overlap, blocker, sweep };
  if (typeof module !== 'undefined' && module.exports) module.exports = Core; else root.Core = Core;
})(this);
