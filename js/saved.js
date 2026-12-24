// Unterbrochene Lektion: iOS beendet Apps im Hintergrund und lädt Web-Apps neu. Damit eine angefangene Lektion dann nicht
// weg ist, liegt sie nach jeder Antwort örtlich auf dem Gerät – nicht im abgeglichenen Lernstand. Dieselben Regeln wie in
// der iPhone-App (KopfkapitalCore/SavedLesson.swift).
import { UNITS, SKILLS, LEVELS } from './curriculum/index.js';
import { Lesson } from './lesson.js';
import * as St from './state.js';
import { dayStr } from './util.js';

const KEY = 'kopfkapital.lektion';
/** Hochzählen, wenn sich der Aufbau ändert: Ältere Lektionen werden dann nicht mehr angeboten */
const VERSION = 1;
/** Fortsetzen geht am selben Tag, über Mitternacht hinweg höchstens so lange */
const KEEP_MS = 3 * 3600000;

/** Die Blitzrunde läuft gegen die Uhr, und ohne Antwort ist nichts verloren */
export const resumable = (l) => l.kind !== 'blitz' && l.phase !== 'over' && l.log.length > 0;

/** Bringt die Lektion nichts Neues mehr? Dann ist sie inzwischen (auf einem anderen Gerät) geschafft. */
function achieved(l, S) {
  if (l.kind === 'skill') return St.skillLv(S, l.skill) >= l.lv;
  if (l.kind === 'review') return !!S.reviews[UNITS[l.unit].id];
  if (l.kind === 'jump') return St.currentUnit(S) >= l.target;
  if (l.kind === 'mistakes') return !St.openMistakes(S);
  return false;
}

export const pack = (l, S, now = Date.now()) => JSON.stringify({ v: VERSION, at: now, reset: S.resetAt, fresh: !achieved(l, S), lesson: l });

// ---------- Einlesen: nur, was die Lektion auch verarbeiten kann ----------
const int = (v, max = 1e6) => Number.isInteger(v) && v >= 0 && v <= max;
const text = (v) => typeof v === 'string';
const texts = (v) => Array.isArray(v) && v.length > 0 && v.every(text);
const bool = (v) => typeof v === 'boolean';
const goodSkill = (id, lv) => text(id) && Object.hasOwn(SKILLS, id) && int(lv, LEVELS);
const goodQuestion = (q) =>
  goodSkill(q.skill, q.level) && q.level > 0 && [q.story, q.prompt, q.unit, q.label, q.answerText].every(text) && texts(q.steps) &&
  (q.type === 'input' ? Number.isFinite(q.answer) : q.type === 'tf' ? bool(q.correct) : q.type === 'choice' && texts(q.options) && int(q.correct, q.options.length - 1));
const goodLesson = (l) =>
  text(l.kind) && resumable(l) && ['ask', 'feedback'].includes(l.phase) &&
  l.items.length > 0 && l.items.every((x) => goodQuestion(x.q) && int(x.slot, l.slots)) && l.slots > 0 &&
  [l.i, l.slots - 1].every((n) => int(n, l.items.length - 1)) &&
  [l.done, l.right, l.wrong, l.retries, l.combo, l.best, l.score, l.hints, l.lv].every((n) => int(n)) &&
  int(l.activeMs, 1e9) && [l.start, l.askedAt, l.answeredAt ?? 0].every(Number.isFinite) && l.blitzEnd === null &&
  l.log.every((e) => goodSkill(e.skill, e.lv) && e.lv > 0 && bool(e.ok) && int(e.ms)) &&
  l.missed.every((m) => goodQuestion(m.q) && text(m.given)) &&
  text(l.input) && /^\d*(,\d*)?$/.test(l.input) && (l.phase === 'ask' || bool(l.ok)) &&
  (l.kind === 'skill' || l.skill !== null ? goodSkill(l.skill, l.lv) : true) &&
  (l.kind === 'review' || l.unit !== null ? int(l.unit, UNITS.length - 1) : true) &&
  (l.kind === 'jump' ? int(l.target, UNITS.length - 1) : true);

/** Text aus dem Speicher → { lesson, at, reset, fresh }; null bei allem, was nicht stimmt (kaputt, ältere Version) */
export function unpack(raw) {
  try {
    const s = JSON.parse(raw);
    if (s?.v !== VERSION || !Number.isFinite(s.at)) return null;
    // Nur Felder, die eine Lektion hat. Was fehlt, behält den Anfangswert.
    const lesson = new Lesson(s.lesson.kind, []);
    for (const k of Object.keys(lesson)) if (k in s.lesson) lesson[k] = s.lesson[k];
    return goodLesson(lesson) ? { lesson, at: s.at, reset: s.reset, fresh: s.fresh === true } : null;
  } catch {
    return null;
  }
}

/** Darf sie noch angeboten werden? Nicht nach dem Zurücksetzen, nicht zu spät und nicht, wenn sie inzwischen geschafft ist. */
export const valid = (s, S, now = Date.now()) =>
  s.reset === S.resetAt && (dayStr(new Date(s.at)) === dayStr(new Date(now)) || Math.abs(now - s.at) < KEEP_MS) && !(s.fresh && achieved(s.lesson, S));

/** Weitermachen: Die Pause zählt nicht mit, und nach einer richtigen Antwort geht es gleich mit der nächsten Aufgabe weiter */
export function resume({ lesson, at }, now = Date.now()) {
  lesson.skip(now - at);
  if (lesson.phase === 'feedback' && lesson.ok) lesson.next(now);
  return lesson;
}

// ---------- Speicher ----------
export function load() {
  try {
    const raw = localStorage.getItem(KEY);
    const s = raw && unpack(raw);
    if (raw && !s) clear();
    return s || null;
  } catch {
    return null;
  }
}
export function keep(l, S) {
  try {
    localStorage.setItem(KEY, pack(l, S));
  } catch {
    // Speicher voll oder gesperrt: Dann lässt sich die Lektion nur nicht fortsetzen
  }
}
export function clear() {
  try {
    localStorage.removeItem(KEY);
  } catch {}
}
