// Kurze Klänge, selbst erzeugt (keine Audiodateien) – dieselben wie in der iPhone-App (Services.swift):
// Grundton mit abklingenden Obertönen, sanft ein- und ausgeblendet. Dazu die Vibration, soweit der Browser sie kennt.

// [Frequenz, Einsatz s, Länge s, Pegel, Obertöne, Frequenzfaktor am Ende, Einblenden s]
const TONES = {
  ok: [[660, 0, 0.13, 0.2], [990, 0.085, 0.26, 0.22]],
  bad: [[349, 0, 0.16, 0.15, 0.6], [262, 0.14, 0.28, 0.15, 0.6, 0.94]],
  combo: [[784, 0, 0.1, 0.18], [988, 0.07, 0.1, 0.18], [1319, 0.14, 0.3, 0.2]],
  done: [523, 659, 784, 1047].map((f, i) => [f, i * 0.09, i === 3 ? 0.42 : 0.24, 0.16]),
  goal: [659, 784, 988, 1319].map((f, i) => [f, i * 0.11, i === 3 ? 0.55 : 0.32, 0.16]),
  tap: [[1250, 0, 0.028, 0.07, 0, 0.85, 0.002]],
};
const RATE = 44100;
const RELEASE = 0.03;

/** Klang als Folge von Abtastwerten */
export function render(name) {
  const tones = TONES[name];
  const total = Math.max(...tones.map(([, start, dur]) => start + dur + RELEASE)) + 0.02;
  const buf = new Float32Array(Math.floor(total * RATE));
  for (const [f0, start, dur, gain, bright = 0.35, glide = 1, attack = 0.006] of tones) {
    const n0 = Math.floor(start * RATE);
    const len = Math.floor((dur + RELEASE) * RATE);
    const decay = Math.exp(-1 / (Math.max(0.01, dur / 3.2) * RATE));
    const shimmer = Math.exp(-1 / (0.07 * RATE));
    let env = 1;
    let harm = 1;
    let phase = 0;
    for (let k = 0; k < len && n0 + k < buf.length; k++) {
      const time = k / RATE;
      phase += (2 * Math.PI * f0 * (1 + (glide - 1) * Math.min(1, time / dur))) / RATE;
      const w = Math.sin(phase) + bright * harm * (0.5 * Math.sin(2 * phase) + 0.2 * Math.sin(3 * phase));
      let gate = time < attack ? 0.5 - 0.5 * Math.cos((Math.PI * time) / attack) : 1;
      if (time > dur) gate *= 0.5 + 0.5 * Math.cos(Math.PI * Math.min(1, (time - dur) / RELEASE));
      buf[n0 + k] += gain * env * gate * w;
      env *= decay;
      harm *= shimmer;
    }
  }
  return buf;
}

let ctx = null;
let enabled = true;
const buffers = {};

export function setSound(on) {
  enabled = !!on;
  if (!enabled) sleepAudio();
}

function wake() {
  const C = globalThis.AudioContext || globalThis.webkitAudioContext;
  if (!C) return null;
  if (!ctx) {
    // Wie „ambient“ auf dem iPhone: Musik anderer Apps läuft weiter, der Lautlos-Schalter gilt
    try {
      if (navigator.audioSession) navigator.audioSession.type = 'ambient';
    } catch {
      /* ältere Browser */
    }
    ctx = new C();
  }
  if (ctx.state !== 'running') ctx.resume().catch(() => {});
  return ctx;
}

/** iOS gibt Ton erst nach einer Berührung frei: beim ersten Antippen aufrufen */
export function unlockAudio() {
  if (enabled) wake();
}

/** Tonausgabe freigeben (App im Hintergrund oder Töne aus) */
export function sleepAudio() {
  if (ctx?.state === 'running') ctx.suspend().catch(() => {});
}

export function sfx(name) {
  if (!enabled) return;
  try {
    const c = wake();
    if (!c) return;
    if (!buffers[name]) {
      const data = render(name);
      buffers[name] = c.createBuffer(1, data.length, RATE);
      buffers[name].copyToChannel(data, 0);
    }
    const s = c.createBufferSource();
    s.buffer = buffers[name];
    s.connect(c.destination);
    s.start();
  } catch {
    /* Ton ist Beiwerk */
  }
}

// ---------- Vibration ----------
let buzzing = true;
export function setHaptics(on) {
  buzzing = !!on;
}

/** Android kennt navigator.vibrate. iPhones ab iOS 18 tippen kurz an, wenn ein Schalter umspringt – den legen wir unsichtbar um. */
function tick() {
  const label = document.createElement('label');
  label.hidden = true;
  label.innerHTML = '<input type="checkbox" switch>';
  document.head.append(label);
  label.click();
  label.remove();
}
function buzz(pattern, ticks) {
  if (!buzzing) return;
  try {
    if (navigator.vibrate) navigator.vibrate(pattern);
    else if (CSS.supports('-webkit-touch-callout', 'none')) for (let k = 0; k < ticks; k++) setTimeout(tick, k * 110);
  } catch {
    /* Vibration ist Beiwerk */
  }
}
export const haptic = {
  tap: () => buzz(8, 1),
  selection: () => buzz(6, 1),
  bump: () => buzz(18, 1),
  success: () => buzz([12, 70, 20], 2),
  error: () => buzz([20, 60, 20, 60, 30], 3),
};
