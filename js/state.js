// Fortschritt: Modell, Speichern, Zusammenführen, abgeleitete Werte.
// Das JSON-Format ist dasselbe wie in der iPhone-App (ios/KopfkapitalCore/State.swift):
// Sicherungscodes („KK1:…“) und der Abgleich passen in beide Richtungen.
import { NODES, UNITS, LEVELS } from './curriculum/index.js';
import { questDays } from './quests.js';
import { dayStr, addDays, dayNumber, validDay, shuffle } from './util.js';
import { T } from './i18n.js';

export const KEY = 'kopfkapital.v1';

/** Länge der Verläufe „Anfang“ und „zuletzt“ je Fertigkeit */
export const HISTORY = 10;
/** So viele offene Fehler zählen je Art höchstens */
export const MISTAKE_CAP = 3;
const SKILL_ORDER = UNITS.flatMap((u) => u.skills.map((s) => s.id));

// ---------- Leere Werte ----------
/** ms/k: Summe und Anzahl gemessener Antwortzeiten, e/r: die ersten und letzten Antworten (siehe encodeAnswer) */
export const newSkill = () => ({ lv: 0, c: 0, t: 0, last: '', seen: false, ms: 0, k: 0, e: [], r: [] });
/** xp, Lektionen, richtig, Antworten, Lernzeit; rt/rn: gemessene Antwortzeiten, p: Lektionen im Lernpfad */
export const newDay = () => ({ xp: 0, n: 0, c: 0, t: 0, ms: 0, rt: 0, rn: 0, p: 0 });
const newSettings = () => ({ goal: 20, sound: true, haptics: true, reminder: false, reminderHour: 19, reminderMinute: 0 });

export function defaultState(today = dayStr()) {
  return {
    v: 1,
    createdAt: today,
    updatedAt: 0,
    onboarded: false,
    settings: newSettings(),
    skills: {}, // Fertigkeit → newSkill()
    reviews: {}, // Einheit → Datum
    days: {}, // Tag → newDay()
    perfect: 0,
    blitzBest: 0,
    examBest: 0, // beste Probeprüfung in Punkten (0–100)
    ach: {}, // Erfolg → Datum
    resetAt: 0, // Zeitpunkt des letzten Zurücksetzens (ältere Stände anderer Geräte zählen dann nicht mehr)
    hours: Array(24).fill(0), // abgeschlossene Lektionen je Uhrzeit
    comboBest: 0,
    mistakes: {}, // „Fertigkeit:Stufe“ → offene Fehler dieser Art
  };
}

// ---------- Lesen (nachsichtig: beschädigte Einträge gehen einzeln verloren, nicht gleich alles) ----------
const isObj = (x) => x !== null && typeof x === 'object' && !Array.isArray(x);

function num(x) {
  if (typeof x === 'number') return x;
  if (typeof x === 'boolean') return x ? 1 : 0;
  if (typeof x === 'string' && x.trim() !== '') return Number(x);
  return NaN;
}

/** Ganzzahl; Werte jenseits von ±10¹⁵ gelten als fehlend */
function int(x, def = 0) {
  const d = num(x);
  return Number.isFinite(d) && Math.abs(d) <= 1e15 ? Math.round(d) : def;
}
const nat = (x) => Math.max(0, int(x));
const bool = (x, def) => (typeof x === 'boolean' ? x : def);
const text = (x) => (typeof x === 'string' ? x : '');
const within = (x, a, b, def) => Math.min(b, Math.max(a, int(x, def)));

function mapObj(o, read) {
  const out = {};
  if (isObj(o)) {
    for (const [k, v] of Object.entries(o)) {
      const r = read(v, k);
      if (r !== undefined) out[k] = r;
    }
  }
  return out;
}

const readHistory = (a) =>
  Array.isArray(a) && a.every((x) => typeof x === 'number')
    ? a.filter((x) => Number.isFinite(x) && x >= 0 && x <= 1201).map(Math.round).slice(-HISTORY)
    : [];

function readSkill(o) {
  if (!isObj(o)) return undefined;
  const t = nat(o.t);
  return {
    lv: nat(o.lv), c: Math.min(t, nat(o.c)), t, last: text(o.last), seen: bool(o.seen, false),
    ms: nat(o.ms), k: nat(o.k), e: readHistory(o.e), r: readHistory(o.r),
  };
}

function readDay(o, key) {
  if (!isObj(o) || !validDay(key)) return undefined;
  const t = nat(o.t);
  return { xp: nat(o.xp), n: nat(o.n), c: Math.min(t, nat(o.c)), t, ms: nat(o.ms), rt: nat(o.rt), rn: nat(o.rn), p: nat(o.p) };
}

function readSettings(o) {
  const d = newSettings();
  if (!isObj(o)) return d;
  const g = int(o.goal, 20);
  return {
    goal: g >= 1 && g <= 1000 ? g : 20,
    sound: bool(o.sound, d.sound),
    haptics: bool(o.haptics, d.haptics),
    reminder: bool(o.reminder, d.reminder),
    reminderHour: within(o.reminderHour, 0, 23, 19),
    reminderMinute: within(o.reminderMinute, 0, 59, 0),
  };
}

const someText = (x) => (typeof x === 'string' ? x : undefined);

/** „add:2“ → { skill, lv }; null bei unbekannter Fertigkeit oder unmöglicher Stufe */
export function mistakeKind(key) {
  const p = /^(.+):([1-9])$/.exec(key);
  return p && +p[2] <= LEVELS && SKILL_ORDER.includes(p[1]) ? { skill: p[1], lv: +p[2] } : null;
}

/** Wurde an diesem Tag gelernt? */
export const dayActive = (d) => d.n > 0 || d.xp > 0 || d.t > 0;

/** Gespeicherten oder fremden Stand lesen: fehlende Felder ergänzen, Unsinn aussortieren */
export function normalize(s) {
  const d = defaultState();
  if (!isObj(s)) return d;
  const days = mapObj(s.days, readDay);
  const hours = Array.isArray(s.hours) && s.hours.every((x) => typeof x === 'number') ? s.hours.slice(0, 24).map((x) => (Number.isFinite(x) && x >= 0 && x <= 1e9 ? Math.round(x) : 0)) : [];
  return {
    v: int(s.v, 1),
    createdAt: validDay(s.createdAt) ? s.createdAt : (Object.keys(days).filter((k) => dayActive(days[k])).sort()[0] ?? d.createdAt),
    updatedAt: int(s.updatedAt),
    onboarded: bool(s.onboarded, false),
    settings: readSettings(s.settings),
    skills: mapObj(s.skills, readSkill),
    reviews: mapObj(s.reviews, someText),
    days,
    perfect: nat(s.perfect),
    blitzBest: nat(s.blitzBest),
    examBest: Math.min(100, nat(s.examBest)),
    ach: mapObj(s.ach, someText),
    resetAt: int(s.resetAt),
    hours: [...hours, ...Array(24 - hours.length).fill(0)],
    comboBest: nat(s.comboBest),
    mistakes: mapObj(s.mistakes, (n, key) => (typeof n === 'number' && n >= 1 && n <= MISTAKE_CAP && mistakeKind(key) ? Math.floor(n) : undefined)),
  };
}

// ---------- Schreiben ----------
const sorted = (o, f = (x) => x) => Object.fromEntries(Object.keys(o).sort().map((k) => [k, f(o[k])]));

/** Stand als schlankes, immer gleich sortiertes Objekt: leere Messwerte fehlen wie in der iPhone-App */
export function compact(s) {
  const out = {
    v: 1, createdAt: s.createdAt, updatedAt: s.updatedAt, onboarded: s.onboarded, settings: { ...s.settings },
    skills: sorted(s.skills, ({ lv, c, t, last, seen, ms, k, e, r }) => (k > 0 ? { lv, c, t, last, seen, ms, k, e, r } : { lv, c, t, last, seen })),
    reviews: sorted(s.reviews),
    days: sorted(s.days, ({ xp, n, c, t, ms, rt, rn, p }) => ({ xp, n, c, t, ms, ...(rn > 0 && { rt, rn }), ...(p > 0 && { p }) })),
    perfect: s.perfect, blitzBest: s.blitzBest, ach: sorted(s.ach), resetAt: s.resetAt, hours: [...s.hours], comboBest: s.comboBest,
  };
  if (s.examBest > 0) out.examBest = s.examBest;
  if (Object.keys(s.mistakes).length) out.mistakes = sorted(s.mistakes);
  return out;
}

export const toJSON = (s) => JSON.stringify(compact(s));

export function fromJSON(json) {
  try {
    const o = JSON.parse(json);
    return isObj(o) && int(o.v, 1) === 1 ? normalize(o) : null;
  } catch {
    return null;
  }
}

export function loadLocal() {
  try {
    const raw = localStorage.getItem(KEY);
    if (!raw) return defaultState();
    const s = fromJSON(raw);
    // Unlesbar? Beiseitelegen statt beim nächsten Speichern zu überschreiben
    if (!s) localStorage.setItem(KEY + '.unlesbar', raw);
    return s || defaultState();
  } catch {
    return defaultState();
  }
}

export function saveLocal(s) {
  try {
    localStorage.setItem(KEY, toJSON(s));
    return true;
  } catch {
    return false;
  }
}

// ---------- Zusammenführen ----------
const clone = (s) => normalize(JSON.parse(toJSON(s)));
const keys = (a, b) => new Set([...Object.keys(a), ...Object.keys(b)]);
const max = Math.max;

/** So viele Aufgaben sind zum Thema eines offenen Fehlers beantwortet */
const answered = (s, k) => s.skills[mistakeKind(k)?.skill]?.t || 0;

/** Zwei Stände zusammenführen (z. B. nach einem Sicherungscode): Fortschritt geht nie verloren. */
export function merge(a, b) {
  a = normalize(a);
  b = normalize(b);
  // Wurde auf einem Gerät zurückgesetzt, zählt der ältere Stand des anderen nicht mehr.
  if (a.resetAt > b.updatedAt) return a;
  if (b.resetAt > a.updatedAt) return b;
  const aNewer = a.updatedAt >= b.updatedAt;
  const out = clone(aNewer ? a : b);
  // Offene Fehler: Der neuere Stand weiß, was inzwischen erledigt ist. Wurde dort zu dem Thema nichts mehr beantwortet, bleiben
  // die des älteren – auch weil eine ältere App neue Themen nicht kennt und deren Fehler verwirft.
  const old = aNewer ? b : a;
  for (const [k, n] of Object.entries(old.mistakes)) if (answered(old, k) >= answered(out, k)) out.mistakes[k] = max(out.mistakes[k] || 0, n);
  out.onboarded = a.onboarded || b.onboarded;
  out.createdAt = a.createdAt < b.createdAt ? a.createdAt : b.createdAt;
  for (const k of ['updatedAt', 'resetAt', 'perfect', 'blitzBest', 'comboBest', 'examBest']) out[k] = max(a[k], b[k]);
  out.hours = a.hours.map((n, h) => max(n, b.hours[h]));
  for (const id of keys(a.skills, b.skills)) {
    const x = a.skills[id] || newSkill();
    const y = b.skills[id] || newSkill();
    // Zeiten und Verlauf stammen zusammen aus dem Stand mit mehr Messungen
    const z = x.k >= y.k ? x : y;
    out.skills[id] = {
      lv: max(x.lv, y.lv), c: max(x.c, y.c), t: max(x.t, y.t), last: x.last > y.last ? x.last : y.last, seen: x.seen || y.seen,
      ms: z.ms, k: z.k, e: [...z.e], r: [...z.r],
    };
  }
  for (const id of keys(a.reviews, b.reviews)) out.reviews[id] = a.reviews[id] || b.reviews[id];
  for (const d of keys(a.days, b.days)) {
    const x = a.days[d] || newDay();
    const y = b.days[d] || newDay();
    const z = x.rn >= y.rn ? x : y;
    out.days[d] = { xp: max(x.xp, y.xp), n: max(x.n, y.n), c: max(x.c, y.c), t: max(x.t, y.t), ms: max(x.ms, y.ms), rt: z.rt, rn: z.rn, p: max(x.p, y.p) };
  }
  for (const id of keys(a.ach, b.ach)) out.ach[id] = a.ach[id] || b.ach[id];
  return out;
}

/**
 * Abgleich mit gemeinsamem Ausgangsstand: Was hier seit dem letzten Abgleich dazukam, wird zum fremden Stand
 * dazugezählt. So gehen auch zwei Lektionen vom selben Tag nicht verloren, die auf zwei Geräten ohne Netz entstanden.
 * base: Stand nach dem letzten Abgleich dieses Geräts (null: noch keiner)
 */
export function mergeSync(local, remote, base) {
  const out = merge(local, remote);
  // Nach dem Zurücksetzen auf einem der Geräte fehlt der gemeinsame Ausgangsstand
  if (!base || base.resetAt !== local.resetAt || base.resetAt !== remote.resetAt) return out;
  const gain = (now, was) => max(0, now - was);
  const sum = (o, r, l, b) => max(o, r + gain(l, b));
  out.perfect = sum(out.perfect, remote.perfect, local.perfect, base.perfect);
  out.hours = out.hours.map((n, h) => sum(n, remote.hours[h], local.hours[h], base.hours[h]));
  for (const d of Object.keys(out.days)) {
    const [l, r, b] = [local, remote, base].map((s) => s.days[d] || newDay());
    const o = out.days[d];
    for (const k of ['xp', 'n', 'c', 't', 'ms', 'p']) o[k] = sum(o[k], r[k], l[k], b[k]);
    if (l.rn > b.rn && r.rn > b.rn) {
      o.rn = r.rn + l.rn - b.rn;
      o.rt = r.rt + gain(l.rt, b.rt);
    }
  }
  for (const id of Object.keys(out.skills)) {
    const [l, r, b] = [local, remote, base].map((s) => s.skills[id] || newSkill());
    const o = out.skills[id];
    for (const k of ['c', 't']) o[k] = sum(o[k], r[k], l[k], b[k]);
    const fresh = l.k - b.k;
    if (fresh > 0 && r.k > b.k) {
      const mine = l.r.slice(-Math.min(fresh, HISTORY));
      o.k = r.k + fresh;
      o.ms = r.ms + gain(l.ms, b.ms);
      o.e = [...r.e, ...mine].slice(0, HISTORY);
      o.r = [...r.r, ...mine].slice(-HISTORY);
    }
  }
  out.mistakes = {};
  // Eine ältere App kennt neue Fertigkeiten nicht und verwirft deren Fehler. Wurde dort nichts dazu beantwortet, ist auch nichts erledigt.
  for (const k of [...keys(local.mistakes, remote.mistakes)].sort()) {
    const b = base.mistakes[k] || 0;
    const r = answered(remote, k) > answered(base, k) ? remote.mistakes[k] || 0 : max(remote.mistakes[k] || 0, b);
    const n = Math.min(MISTAKE_CAP, r + (local.mistakes[k] || 0) - b);
    if (n > 0) out.mistakes[k] = n;
  }
  // Einstellungen: was hier geändert wurde, gilt; sonst der fremde Wert
  for (const k of Object.keys(out.settings)) out.settings[k] = local.settings[k] !== base.settings[k] ? local.settings[k] : remote.settings[k];
  return out;
}

// ---------- Abgeleitete Werte ----------
export const today = () => dayStr();
const sumDays = (s, k) => Object.values(s.days).reduce((n, d) => n + d[k], 0);
export const totalXP = (s) => sumDays(s, 'xp');
export const lessonsDone = (s) => sumDays(s, 'n');
export const todayXP = (s, t = today()) => s.days[t]?.xp || 0;
/** Anzahl der offenen Fehler */
export const openMistakes = (s) => Object.values(s.mistakes).reduce((n, x) => n + x, 0);
/** Wurde schon etwas gelernt oder freigeschaltet? */
export const hasProgress = (s) => Object.values(s.days).some((d) => d.n > 0 || d.xp > 0) || Object.values(s.skills).some((k) => k.lv > 0);

export function accuracy(s) {
  const t = sumDays(s, 't');
  return t ? sumDays(s, 'c') / t : 0;
}

/** So viele Lerntage in Folge bringen einen Serienschutz, und so viele lassen sich höchstens ansparen */
export const SHIELD_DAYS = 7;
export const SHIELD_MAX = 2;

/** Lerntage (aufsteigende Tagesnummern) durchgehen; end: Tag, bis zu dem verpasste Tage zählen */
function walkStreak(list, end = null) {
  const w = { run: 0, have: 0, step: 0, saved: [], earned: false, best: 0 };
  let prev = null;
  /** Verpasste Tage bis d überbrücken – reicht der Schutz nicht, endet die Serie */
  const bridge = (d) => {
    const gap = prev === null ? 0 : d - prev - 1;
    if (gap > w.have) Object.assign(w, { run: 0, have: 0, step: 0, saved: [] });
    else if (gap > 0) {
      for (let k = 1; k <= gap; k++) w.saved.push(prev + k);
      w.have -= gap;
    }
  };
  for (const d of list) {
    bridge(d);
    w.run++;
    w.earned = w.have < SHIELD_MAX && ++w.step === SHIELD_DAYS;
    if (w.earned) {
      w.have++;
      w.step = 0;
    }
    w.best = max(w.best, w.run);
    prev = d;
  }
  if (end !== null && prev !== end) {
    bridge(end);
    w.earned = false;
  }
  return w;
}

/**
 * Serie mit Serienschutz: Ein verpasster Tag verbraucht einen Schutz, statt die Serie zu beenden. Alles ergibt sich aus
 * den Lerntagen selbst – es gibt nichts zu speichern, und beim Abgleich kommen beide Apps auf dasselbe.
 * run: Lerntage der Serie · have: Schutz übrig · next: Lerntage bis zum nächsten (0: Vorrat voll) · saved: gerettete Tage ·
 * earned: heute einen verdient · best: längste Serie überhaupt
 */
export function streakInfo(s, t = today()) {
  const num = dayNumber(t);
  const list = Object.keys(s.days).filter((d) => s.days[d].xp > 0).sort().map(dayNumber);
  // Tage nach t (Uhr verstellt) zählen nur für den Rekord
  const w = walkStreak(list.filter((d) => d <= num), num);
  return {
    run: w.run, have: w.have, next: w.have >= SHIELD_MAX ? 0 : SHIELD_DAYS - w.step, saved: w.saved.map((d) => addDays(t, d - num)),
    earned: w.earned, best: walkStreak(list).best,
  };
}

/** Aktuelle Serie. Heute noch offen zählt nicht als Bruch. */
export const streak = (s, t = today()) => streakInfo(s, t).run;
export const bestStreak = (s) => streakInfo(s).best;

export const skillLv = (s, id) => s.skills[id]?.lv || 0;

export function nodeDone(s, node) {
  if (node.type === 'skill') return skillLv(s, node.skill) >= LEVELS;
  return !!s.reviews[node.id];
}

/** Index des ersten offenen Knotens (= aktuelle Lektion). NODES.length, wenn alles geschafft ist. */
export function currentNode(s) {
  const i = NODES.findIndex((n) => !nodeDone(s, n));
  return i < 0 ? NODES.length : i;
}

export const unitDone = (s, ui) => NODES.filter((n) => n.unit === ui).every((n) => nodeDone(s, n));

export function unitProgress(s, ui) {
  const nodes = NODES.filter((n) => n.unit === ui);
  let done = 0;
  for (const n of nodes) done += n.type === 'skill' ? Math.min(skillLv(s, n.skill), LEVELS) / LEVELS : nodeDone(s, n) ? 1 : 0;
  return nodes.length ? done / nodes.length : 0;
}

/** Erste Einheit, die noch nicht abgeschlossen ist. */
export const currentUnit = (s) => {
  const i = currentNode(s);
  return i >= NODES.length ? UNITS.length - 1 : NODES[i].unit;
};

/** Fertigkeiten, die schon begonnen wurden (für Training). */
export const startedSkills = (s) => SKILL_ORDER.filter((id) => skillLv(s, id) >= 1);

/** Trefferquote und Tempo eines Verlaufs (null: leer) */
export function historyWindow(a) {
  if (!a.length) return null;
  return { n: a.length, acc: a.filter((x) => x % 2 === 1).length / a.length, ms: a.reduce((s, x) => s + Math.floor(x / 2) * 100, 0) / a.length };
}

/** Aktuelle Trefferquote: die letzten Antworten, wenn es genug gibt, sonst alle (null: noch keine) */
export function currentAcc(k) {
  if (k.r.length >= 5) return historyWindow(k.r).acc;
  return k.t > 0 ? k.c / k.t : null;
}

/** Jeder offene Fehler einzeln, häufige Arten zuerst (bei Gleichstand gemischt) */
export function mistakeKinds(s) {
  return shuffle(Object.entries(s.mistakes).sort((a, b) => (a[0] < b[0] ? -1 : 1)))
    .sort((a, b) => b[1] - a[1])
    .flatMap(([key, n]) => (mistakeKind(key) ? Array(n).fill(mistakeKind(key)) : []));
}

// ---------- Änderungen ----------
export function addDay(s, add, t = today()) {
  const cur = { ...newDay(), ...s.days[t] };
  for (const [k, v] of Object.entries(add)) cur[k] += v;
  s.days[t] = cur;
}

/** Antwort kompakt: Zehntelsekunden (höchstens 60 s) × 2, plus 1 wenn richtig */
export const encodeAnswer = (ok, ms) => Math.min(600, max(0, Math.floor((ms + 50) / 100))) * 2 + (ok ? 1 : 0);

/** Antwort für eine Fertigkeit zählen; mit Zeit (ms) auch für Tempo und Verlauf */
export function recordAnswer(s, skillId, ok, ms = null, t = today()) {
  const k = { ...newSkill(), ...s.skills[skillId] };
  k.t++;
  if (ok) k.c++;
  k.last = t;
  if (ms !== null) {
    const v = encodeAnswer(ok, ms);
    k.ms += max(0, ms);
    k.k++;
    if (k.e.length < HISTORY) k.e = [...k.e, v];
    k.r = [...k.r, v].slice(-HISTORY);
  }
  s.skills[skillId] = k;
}

/** Falsch gelöste Aufgabe fürs Fehler-Training merken */
export function addMistake(s, skill, lv) {
  const key = `${skill}:${lv}`;
  s.mistakes[key] = Math.min(MISTAKE_CAP, (s.mistakes[key] || 0) + 1);
}

/** Einen offenen Fehler dieser Art erledigen (false: es war keiner offen) */
export function fixMistake(s, skill, lv) {
  const key = `${skill}:${lv}`;
  const n = s.mistakes[key];
  if (!n) return false;
  if (n > 1) s.mistakes[key] = n - 1;
  else delete s.mistakes[key];
  return true;
}

export function setSkillLevel(s, skillId, lv) {
  const k = { ...newSkill(), ...s.skills[skillId] };
  k.lv = max(k.lv, lv);
  s.skills[skillId] = k;
}

/** Schließt alle Einheiten vor target ab (bestandener Einstufungstest). */
export function completeUnitsBefore(s, target, t = today()) {
  for (let u = 0; u < Math.min(target, UNITS.length); u++) {
    for (const sk of UNITS[u].skills) {
      setSkillLevel(s, sk.id, LEVELS);
      s.skills[sk.id].seen = true;
    }
    s.reviews[UNITS[u].id] = s.reviews[UNITS[u].id] || t;
  }
}

// ---------- Erfolge ----------
export const ACHIEVEMENTS = [
  { id: 'first', title: 'Erste Schritte', desc: 'Erste Lektion abgeschlossen', icon: 'flag', test: (s) => lessonsDone(s) >= 1 },
  { id: 'streak3', title: 'Dranbleiber', desc: '3 Tage in Folge gelernt', icon: 'flame', test: (s) => bestStreak(s) >= 3 },
  { id: 'streak7', title: 'Wochenserie', desc: '7 Tage in Folge gelernt', icon: 'flame', test: (s) => bestStreak(s) >= 7 },
  { id: 'streak30', title: 'Monatsserie', desc: '30 Tage in Folge gelernt', icon: 'flame', test: (s) => bestStreak(s) >= 30 },
  { id: 'quests7', title: 'Dreierpack', desc: 'An 7 Tagen alle Tagesaufgaben geschafft', icon: 'target', test: (s) => questDays(s) >= 7 },
  { id: 'quests30', title: 'Dauerbrenner', desc: 'An 30 Tagen alle Tagesaufgaben geschafft', icon: 'target', test: (s) => questDays(s) >= 30 },
  { id: 'perfect10', title: 'Perfektionist', desc: '10 fehlerfreie Lektionen', icon: 'star', test: (s) => s.perfect >= 10 },
  { id: 'xp500', title: 'Fleißig', desc: '500 XP gesammelt', icon: 'coin', test: (s) => totalXP(s) >= 500 },
  { id: 'xp2000', title: 'Ehrgeizig', desc: '2.000 XP gesammelt', icon: 'coin', test: (s) => totalXP(s) >= 2000 },
  { id: 'xp5000', title: 'Großverdiener', desc: '5.000 XP gesammelt', icon: 'coin', test: (s) => totalXP(s) >= 5000 },
  { id: 'blitz15', title: 'Blitzmerker', desc: '15 Punkte in einer Blitzrunde', icon: 'bolt', test: (s) => s.blitzBest >= 15 },
  { id: 'exam1', title: 'Prüfungsreif', desc: 'Note 1 in der Probeprüfung', icon: 'grad', test: (s) => s.examBest >= 92 },
  { id: 'u1', title: 'Solides Fundament', desc: 'Grundlagen abgeschlossen', icon: 'trophy', test: (s) => unitDone(s, 0) },
  { id: 'u6', title: 'Prozent-Profi', desc: 'Prozentrechnung gemeistert', icon: 'trophy', test: (s) => unitDone(s, 5) },
  { id: 'u8', title: 'Zinsfuchs', desc: 'Zinsrechnung gemeistert', icon: 'trophy', test: (s) => unitDone(s, 7) },
  { id: 'u10', title: 'Devisenkenner', desc: 'Devisen gemeistert', icon: 'trophy', test: (s) => unitDone(s, 9) },
  { id: 'u12', title: 'Praxisprofi', desc: 'Bankpraxis gemeistert', icon: 'trophy', test: (s) => unitDone(s, 11) },
  { id: 'all', title: 'Kopfkapitalist', desc: 'Alle Einheiten abgeschlossen', icon: 'crown', test: (s) => currentNode(s) >= NODES.length },
];

/** Neu erreichte Erfolge markieren und zurückgeben. */
export function newAchievements(s, t = today()) {
  const out = ACHIEVEMENTS.filter((a) => !s.ach[a.id] && a.test(s));
  for (const a of out) s.ach[a.id] = t;
  return out;
}

// ---------- Sicherung als Text ----------
export function exportCode(s) {
  let bin = '';
  for (const b of new TextEncoder().encode(toJSON(s))) bin += String.fromCharCode(b);
  return 'KK1:' + btoa(bin);
}

export function importCode(code) {
  const t = String(code || '').trim();
  if (!t.startsWith('KK1:')) throw new Error(T('Kein gültiger Sicherungscode.'));
  let o;
  try {
    const bin = atob(t.slice(4).replace(/\s/g, ''));
    o = JSON.parse(new TextDecoder().decode(Uint8Array.from(bin, (c) => c.charCodeAt(0))));
  } catch {
    o = null;
  }
  if (!isObj(o)) throw new Error(T('Der Code ist unvollständig oder beschädigt.'));
  if (int(o.v, 0) !== 1) throw new Error(T('Unbekanntes Format.'));
  return normalize(o);
}
