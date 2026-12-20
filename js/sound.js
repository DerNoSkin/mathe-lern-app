// Kurze Töne per WebAudio (keine Audiodateien nötig). Abspielen nur nach Nutzeraktion.

let ctx = null;
let on = true;

export function setSound(v) {
  on = !!v;
}

function ac() {
  try {
    if (!ctx) {
      const C = window.AudioContext || window.webkitAudioContext;
      if (!C) return null;
      ctx = new C();
    }
    if (ctx.state === 'suspended') ctx.resume().catch(() => {});
    return ctx;
  } catch {
    return null;
  }
}

/** Beim ersten Antippen aufrufen: iOS gibt Audio erst nach einer Berührung frei. */
export function unlockAudio() {
  const c = ac();
  if (!c) return;
  try {
    const b = c.createBuffer(1, 1, 22050);
    const s = c.createBufferSource();
    s.buffer = b;
    s.connect(c.destination);
    s.start(0);
  } catch {
    /* egal */
  }
}

function tone(freq, start, dur, type = 'sine', gain = 0.12) {
  const c = ac();
  if (!c) return;
  const t = c.currentTime + start;
  const o = c.createOscillator();
  const g = c.createGain();
  o.type = type;
  o.frequency.setValueAtTime(freq, t);
  g.gain.setValueAtTime(0.0001, t);
  g.gain.exponentialRampToValueAtTime(gain, t + 0.015);
  g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
  o.connect(g).connect(c.destination);
  o.start(t);
  o.stop(t + dur + 0.03);
}

export function sfx(name) {
  if (!on) return;
  try {
    if (name === 'ok') {
      tone(660, 0, 0.12, 'triangle');
      tone(990, 0.09, 0.2, 'triangle');
    } else if (name === 'bad') {
      tone(233, 0, 0.16, 'square', 0.035);
      tone(196, 0.13, 0.24, 'square', 0.035);
    } else if (name === 'combo') {
      tone(784, 0, 0.09, 'triangle');
      tone(988, 0.07, 0.09, 'triangle');
      tone(1319, 0.14, 0.22, 'triangle');
    } else if (name === 'done') {
      [523, 659, 784, 1047].forEach((f, i) => tone(f, i * 0.09, 0.24, 'triangle', 0.1));
    } else if (name === 'goal') {
      [659, 784, 988, 1319].forEach((f, i) => tone(f, i * 0.11, 0.32, 'triangle', 0.1));
    } else if (name === 'tap') {
      tone(1100, 0, 0.03, 'sine', 0.025);
    }
  } catch {
    /* Ton ist optional */
  }
}
