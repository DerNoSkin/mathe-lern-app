// Fortschritt: Modell, Speichern (Gerät + Cloud), Zusammenführen, abgeleitete Werte.
import { NODES, UNITS, SKILLS, LEVELS } from './curriculum/index.js';
import { dayStr, addDays } from './util.js';

const KEY = 'kopfkapital.v1';

export function defaultState() {
  return {
    v: 1,
    createdAt: dayStr(),
    updatedAt: 0,
    onboarded: false,
    settings: { goal: 20, sound: true },
    skills: {}, // id → { lv, c, t, last, seen }
    reviews: {}, // unitId → Datum
    days: {}, // YYYY-MM-DD → { xp, n, c, t, ms, goal }
    perfect: 0,
    blitzBest: 0,
    ach: {}, // Erfolg-ID → Datum (gesehen)
    resetAt: 0, // Zeitpunkt des letzten Zurücksetzens (ältere Stände anderer Geräte zählen dann nicht mehr)
  };
}

/** Fehlende Felder ergänzen (ältere Stände bleiben ladbar). */
export function normalize(s) {
  const d = defaultState();
  if (!s || typeof s !== 'object') return d;
  const out = { ...d, ...s };
  out.settings = { ...d.settings, ...(s.settings || {}) };
  for (const k of ['skills', 'reviews', 'days', 'ach']) out[k] = s[k] && typeof s[k] === 'object' ? s[k] : {};
  return out;
}

export function loadLocal() {
  try {
    const raw = localStorage.getItem(KEY);
    return raw ? normalize(JSON.parse(raw)) : defaultState();
  } catch {
    return defaultState();
  }
}

export function saveLocal(s) {
  try {
    localStorage.setItem(KEY, JSON.stringify(s));
    return true;
  } catch {
    return false;
  }
}

/** Zwei Stände zusammenführen (z. B. iPhone + Computer): Fortschritt geht nie verloren. */
export function merge(a, b) {
  a = normalize(a);
  b = normalize(b);
  // Wurde auf einem Gerät zurückgesetzt, zählt der ältere Stand des anderen nicht mehr.
  if ((a.resetAt || 0) > (b.updatedAt || 0)) return normalize(JSON.parse(JSON.stringify(a)));
  if ((b.resetAt || 0) > (a.updatedAt || 0)) return normalize(JSON.parse(JSON.stringify(b)));
  const newer = (a.updatedAt || 0) >= (b.updatedAt || 0) ? a : b;
  const out = normalize(JSON.parse(JSON.stringify(newer)));
  out.onboarded = a.onboarded || b.onboarded;
  out.createdAt = a.createdAt < b.createdAt ? a.createdAt : b.createdAt;
  out.updatedAt = Math.max(a.updatedAt || 0, b.updatedAt || 0);
  out.resetAt = Math.max(a.resetAt || 0, b.resetAt || 0);
  out.perfect = Math.max(a.perfect || 0, b.perfect || 0);
  out.blitzBest = Math.max(a.blitzBest || 0, b.blitzBest || 0);
  for (const id of new Set([...Object.keys(a.skills), ...Object.keys(b.skills)])) {
    const x = a.skills[id] || {};
    const y = b.skills[id] || {};
    out.skills[id] = {
      lv: Math.max(x.lv || 0, y.lv || 0),
      c: Math.max(x.c || 0, y.c || 0),
      t: Math.max(x.t || 0, y.t || 0),
      last: (x.last || '') > (y.last || '') ? x.last || '' : y.last || '',
      seen: !!(x.seen || y.seen),
    };
  }
  for (const id of new Set([...Object.keys(a.reviews), ...Object.keys(b.reviews)])) out.reviews[id] = a.reviews[id] || b.reviews[id];
  for (const d of new Set([...Object.keys(a.days), ...Object.keys(b.days)])) {
    const x = a.days[d] || {};
    const y = b.days[d] || {};
    out.days[d] = {};
    for (const k of new Set([...Object.keys(x), ...Object.keys(y)])) {
      out.days[d][k] = typeof (x[k] ?? y[k]) === 'boolean' ? !!(x[k] || y[k]) : Math.max(x[k] || 0, y[k] || 0);
    }
  }
  for (const id of new Set([...Object.keys(a.ach), ...Object.keys(b.ach)])) out.ach[id] = a.ach[id] || b.ach[id];
  return out;
}

// ---------- Abgeleitete Werte ----------
export const today = () => dayStr();
export const totalXP = (s) => Object.values(s.days).reduce((sum, d) => sum + (d.xp || 0), 0);
export const lessonsDone = (s) => Object.values(s.days).reduce((sum, d) => sum + (d.n || 0), 0);
export const todayXP = (s) => s.days[today()]?.xp || 0;

export function accuracy(s) {
  let c = 0;
  let t = 0;
  for (const d of Object.values(s.days)) {
    c += d.c || 0;
    t += d.t || 0;
  }
  return t ? c / t : 0;
}

/** Aktuelle Serie (Tage in Folge mit Lernaktivität). Heute noch offen zählt nicht als Bruch. */
export function streak(s) {
  let d = today();
  if (!(s.days[d]?.xp > 0)) d = addDays(d, -1);
  let n = 0;
  while (s.days[d]?.xp > 0) {
    n++;
    d = addDays(d, -1);
  }
  return n;
}

export function bestStreak(s) {
  const days = Object.keys(s.days)
    .filter((d) => s.days[d].xp > 0)
    .sort();
  let best = 0;
  let run = 0;
  let prev = null;
  for (const d of days) {
    run = prev && addDays(prev, 1) === d ? run + 1 : 1;
    best = Math.max(best, run);
    prev = d;
  }
  return best;
}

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

export function unitDone(s, ui) {
  return NODES.filter((n) => n.unit === ui).every((n) => nodeDone(s, n));
}

export function unitProgress(s, ui) {
  const nodes = NODES.filter((n) => n.unit === ui);
  let done = 0;
  for (const n of nodes) done += n.type === 'skill' ? Math.min(skillLv(s, n.skill), LEVELS) / LEVELS : nodeDone(s, n) ? 1 : 0;
  return done / nodes.length;
}

/** Erste Einheit, die noch nicht abgeschlossen ist. */
export const currentUnit = (s) => {
  const i = currentNode(s);
  return i >= NODES.length ? UNITS.length - 1 : NODES[i].unit;
};

/** Fertigkeiten, die schon begonnen wurden (für Training). */
export const startedSkills = (s) => Object.keys(SKILLS).filter((id) => skillLv(s, id) >= 1);

// ---------- Änderungen ----------
export function addDay(s, { xp = 0, n = 0, c = 0, t = 0, ms = 0 }) {
  const d = today();
  const cur = s.days[d] || { xp: 0, n: 0, c: 0, t: 0, ms: 0 };
  cur.xp = (cur.xp || 0) + xp;
  cur.n = (cur.n || 0) + n;
  cur.c = (cur.c || 0) + c;
  cur.t = (cur.t || 0) + t;
  cur.ms = (cur.ms || 0) + ms;
  s.days[d] = cur;
}

export function recordAnswer(s, skillId, ok) {
  const k = s.skills[skillId] || { lv: 0, c: 0, t: 0, last: '', seen: false };
  k.t = (k.t || 0) + 1;
  if (ok) k.c = (k.c || 0) + 1;
  k.last = today();
  s.skills[skillId] = k;
}

export function setSkillLevel(s, skillId, lv) {
  const k = s.skills[skillId] || { lv: 0, c: 0, t: 0, last: '', seen: false };
  k.lv = Math.max(k.lv || 0, lv);
  s.skills[skillId] = k;
}

/** Schließt alle Einheiten vor target ab (bestandener Einstufungstest). */
export function completeUnitsBefore(s, target) {
  for (let u = 0; u < target; u++) {
    for (const sk of UNITS[u].skills) {
      setSkillLevel(s, sk.id, LEVELS);
      s.skills[sk.id].seen = true;
    }
    s.reviews[UNITS[u].id] = s.reviews[UNITS[u].id] || today();
  }
}

// ---------- Erfolge ----------
export const ACHIEVEMENTS = [
  { id: 'first', title: 'Erste Schritte', desc: 'Erste Lektion abgeschlossen', icon: 'flag', test: (s) => lessonsDone(s) >= 1 },
  { id: 'streak3', title: 'Dranbleiber', desc: '3 Tage in Folge gelernt', icon: 'flame', test: (s) => bestStreak(s) >= 3 },
  { id: 'streak7', title: 'Wochenserie', desc: '7 Tage in Folge gelernt', icon: 'flame', test: (s) => bestStreak(s) >= 7 },
  { id: 'streak30', title: 'Monatsserie', desc: '30 Tage in Folge gelernt', icon: 'flame', test: (s) => bestStreak(s) >= 30 },
  { id: 'perfect10', title: 'Perfektionist', desc: '10 fehlerfreie Lektionen', icon: 'star', test: (s) => (s.perfect || 0) >= 10 },
  { id: 'xp500', title: 'Fleißig', desc: '500 XP gesammelt', icon: 'coin', test: (s) => totalXP(s) >= 500 },
  { id: 'xp2000', title: 'Ehrgeizig', desc: '2.000 XP gesammelt', icon: 'coin', test: (s) => totalXP(s) >= 2000 },
  { id: 'blitz15', title: 'Blitzmerker', desc: '15 Punkte in einer Blitzrunde', icon: 'bolt', test: (s) => (s.blitzBest || 0) >= 15 },
  { id: 'u1', title: 'Solides Fundament', desc: 'Grundlagen abgeschlossen', icon: 'trophy', test: (s) => unitDone(s, 0) },
  { id: 'u6', title: 'Prozent-Profi', desc: 'Prozentrechnung gemeistert', icon: 'trophy', test: (s) => unitDone(s, 5) },
  { id: 'u8', title: 'Zinsfuchs', desc: 'Zinsrechnung gemeistert', icon: 'trophy', test: (s) => unitDone(s, 7) },
  { id: 'u10', title: 'Devisenkenner', desc: 'Devisen gemeistert', icon: 'trophy', test: (s) => unitDone(s, 9) },
  { id: 'all', title: 'Kopfkapitalist', desc: 'Alle Einheiten abgeschlossen', icon: 'crown', test: (s) => currentNode(s) >= NODES.length },
];

/** Neu erreichte Erfolge markieren und zurückgeben. */
export function newAchievements(s) {
  const out = [];
  for (const a of ACHIEVEMENTS) {
    if (!s.ach[a.id] && a.test(s)) {
      s.ach[a.id] = today();
      out.push(a);
    }
  }
  return out;
}

// ---------- Sicherung als Text ----------
export function exportCode(s) {
  const json = JSON.stringify(s);
  const b64 = btoa(unescape(encodeURIComponent(json)));
  return 'KK1:' + b64;
}

export function importCode(code) {
  const t = String(code || '').trim();
  if (!t.startsWith('KK1:')) throw new Error('Kein gültiger Sicherungscode.');
  const json = decodeURIComponent(escape(atob(t.slice(4))));
  const s = JSON.parse(json);
  if (!s || s.v !== 1) throw new Error('Unbekanntes Format.');
  return normalize(s);
}

// ---------- Cloud (nur im claude.ai-Artefakt: db + user) ----------
const cloud = { ref: null, get: null, ready: false, busy: false, again: false, last: '', onStatus: null };

function cloudSet(st) {
  cloud.onStatus?.(st);
}

// Fehler, nach denen in diesem Besuch kein Speichern im Konto mehr gelingt (z. B. nur Leserecht).
const CLOUD_GONE = ['invalid_argument', 'revoked', 'not_granted', 'capability_disabled', 'capability_removed', 'transform_error'];

/** Speicher im Konto für diesen Besuch aufgeben; der Fortschritt bleibt auf dem Gerät. */
function cloudLost(e) {
  if (!CLOUD_GONE.includes(e?.code)) return false;
  cloud.ref = null;
  cloudSet('local');
  return true;
}

/**
 * Verbindet mit dem privaten Speicher des angemeldeten Nutzers (data/users/<id>/progress).
 * get(): aktueller Stand, apply(remote): fremden Stand einarbeiten, onStatus(s): Anzeige.
 */
export async function initCloud({ get, apply, onStatus }) {
  cloud.get = get;
  cloud.onStatus = onStatus;
  try {
    const c = window.claude;
    if (!c?.use) return;
    const db = await c.use('db');
    if (!db) return;
    const user = await c.use('user');
    const id = user ? await user.id() : null;
    if (!id) return;
    // Nur Leserecht (z. B. als „Betrachter“ geteilt): dann bleibt der Fortschritt auf dem Gerät.
    const may = await Promise.resolve()
      .then(() => (typeof user.can === 'function' ? user.can('data.write') : null))
      .catch(() => null);
    if (may === false) return;
    cloud.ref = db.doc('data/users/' + id + '/progress');
    cloudSet('connecting');
    const timer = setTimeout(() => {
      if (!cloud.ready) cloudSet('offline');
    }, 10000);
    cloud.ref.onSnapshot(
      (snap) => {
        if (snap.exists) {
          const body = snap.data() || {};
          try {
            const remote = normalize(JSON.parse(body.json));
            cloud.last = body.json;
            apply(remote);
          } catch {
            /* unlesbarer Stand: ignorieren */
          }
        }
        if (!snap.metadata?.fromCache && !cloud.ready) {
          cloud.ready = true;
          clearTimeout(timer);
          cloudSet('synced');
          // Eigenen, evtl. neueren Stand nachreichen – erst nachdem der Server geantwortet hat.
          setTimeout(() => pushCloud(), 0);
        }
      },
      (e) => {
        clearTimeout(timer);
        if (!cloudLost(e)) {
          cloud.ref = null;
          cloudSet('error');
        }
      },
    );
  } catch {
    cloudSet('error');
  }
}

/** Speichert den aktuellen Stand in der Cloud – immer nur ein Schreibvorgang gleichzeitig. */
export async function pushCloud() {
  if (!cloud.ref || !cloud.ready || !cloud.get) return;
  if (cloud.busy) {
    cloud.again = true;
    return;
  }
  cloud.busy = true;
  try {
    do {
      cloud.again = false;
      const s = cloud.get();
      if (!s || !s.updatedAt) continue; // unveränderter Startzustand wird nie gespeichert
      const json = JSON.stringify(s);
      if (json === cloud.last) continue;
      await cloud.ref.set({ v: 1, at: s.updatedAt, json });
      cloud.last = json;
    } while (cloud.again);
    cloudSet('synced');
  } catch (e) {
    if (!cloudLost(e)) cloudSet('error');
  } finally {
    cloud.busy = false;
  }
}
