// Statistik: Kennzahlen je Zeitraum, Verläufe, Fortschritt im Lernpfad, Prognose, Verbesserung, Stärken und
// Schwächen, Tageszeiten, Kalender und Rekorde. Wie in der iPhone-App (ios/KopfkapitalCore/Stats.swift).
import { NODES, UNITS, LEVELS } from './curriculum/index.js';
import { HISTORY, dayActive, historyWindow, currentAcc, skillLv, unitDone, unitProgress, bestStreak } from './state.js';
import { questDays } from './quests.js';
import { addDays, dayStr, dayCount, monday } from './util.js';
import { tr, T, dayName, shortDate, monthDate, monthName } from './i18n.js';

export const RANGES = [
  { id: 'week', title: T('7 Tage'), length: 7 },
  { id: 'month', title: T('30 Tage'), length: 30 },
  { id: 'all', title: T('Gesamt'), length: null },
];
const ALL = UNITS.flatMap((u, unit) => u.skills.map((s) => ({ id: s.id, title: s.title, unit })));

/** Zusammengezählte Werte mehrerer Tage */
function sum(list, days = 0) {
  const p = { xp: 0, lessons: 0, answers: 0, correct: 0, ms: 0, rt: 0, rn: 0, path: 0, activeDays: 0, days };
  for (const d of list) {
    p.xp += d.xp;
    p.lessons += d.n;
    p.answers += d.t;
    p.correct += d.c;
    p.ms += d.ms;
    p.rt += d.rt;
    p.rn += d.rn;
    p.path += d.p;
    if (dayActive(d)) p.activeDays++;
  }
  p.accuracy = p.answers > 0 ? p.correct / p.answers : null;
  p.avgMs = p.rn > 0 ? p.rt / p.rn : null;
  return p;
}

/** Erster Tag mit Daten (oder der Start der App, wenn früher) */
export function firstDay(s) {
  const a = Object.keys(s.days).filter((d) => dayActive(s.days[d])).sort()[0];
  return a && a < s.createdAt ? a : s.createdAt;
}

/** Werte der Tage from…to (beide mitgezählt) */
export function period(s, from, to) {
  return sum(Object.keys(s.days).filter((d) => d >= from && d <= to).map((d) => s.days[d]), dayCount(from, to));
}

/** Kennzahlen des Zeitraums und des gleich langen Zeitraums davor (before: null, wenn es ihn nicht gab) */
export function summary(s, range, today = dayStr()) {
  const n = RANGES.find((r) => r.id === range).length;
  if (!n) {
    const f = firstDay(s);
    const from = f < today ? f : today;
    return { now: period(s, from, today), before: null, from };
  }
  const from = addDays(today, -(n - 1));
  const until = addDays(today, -n);
  return { now: period(s, from, today), before: firstDay(s) <= until ? period(s, addDays(today, -(2 * n - 1)), until) : null, from };
}

const monthsBack = (m, n) => {
  const total = +m.slice(0, 4) * 12 + (+m.slice(5, 7) - 1) - n;
  return `${String(Math.floor(total / 12)).padStart(4, '0')}-${String((total % 12) + 1).padStart(2, '0')}-01`;
};

/** Punkte fürs Diagramm: 7 bzw. 30 Tage, bei „Gesamt“ Wochen (ab 27 Wochen Monate) */
export function series(s, range, today = dayStr()) {
  const n = RANGES.find((r) => r.id === range).length;
  if (n) {
    return Array.from({ length: n }, (_, k) => {
      const d = addDays(today, k - (n - 1));
      const wd = dayName(d);
      return { id: d, label: n <= 7 ? wd : shortDate(d), detail: `${wd}, ${shortDate(d)}`, stats: period(s, d, d), current: d === today };
    });
  }
  const f = firstDay(s);
  const start = f < today ? f : today;
  const thisWeek = monday(today);
  let weeks = Math.max(1, Math.floor(dayCount(monday(start), thisWeek) / 7) + 1);
  if (weeks <= 26) {
    weeks = Math.max(weeks, 4);
    return Array.from({ length: weeks }, (_, k) => {
      const mon = addDays(thisWeek, -7 * (weeks - 1 - k));
      const sun = addDays(mon, 6);
      return { id: mon, label: shortDate(mon), detail: `${shortDate(mon)}–${shortDate(sun)}`, stats: period(s, mon, sun), current: mon === thisWeek };
    });
  }
  // Monate vom ersten bis zum laufenden, höchstens die letzten 5 Jahre
  const last = today.slice(0, 7) + '-01';
  const earliest = monthsBack(last, 59);
  let m = start.slice(0, 7) + '-01';
  if (m < earliest) m = earliest;
  const out = [];
  while (m <= last) {
    const next = monthsBack(m, -1);
    out.push({ id: m, label: monthName(+m.slice(5, 7)), detail: monthDate(m), stats: period(s, m, addDays(next, -1)), current: m === last });
    m = next;
  }
  return out;
}

/** Die ersten und die letzten Lerntage mit je mindestens min Antworten, ohne Überschneidung (null: noch zu wenig) */
export function improvement(s, min = 40) {
  const list = Object.keys(s.days).filter((d) => s.days[d].t > 0).sort();
  if (list.length < 2) return null;
  const answers = (ds) => ds.reduce((n, d) => n + s.days[d].t, 0);
  let a = 0;
  while (a < list.length - 1 && answers(list.slice(0, a + 1)) < min) a++;
  let b = list.length - 1;
  while (b > 0 && answers(list.slice(b)) < min) b--;
  const earlyDays = list.slice(0, a + 1);
  const recentDays = list.slice(b);
  if (answers(earlyDays) < min || answers(recentDays) < min || a >= b) return null;
  const pack = (ds) => sum(ds.map((d) => s.days[d]), dayCount(ds[0], ds[ds.length - 1]));
  return { early: pack(earlyDays), recent: pack(recentDays), earlyFrom: list[0], earlyTo: list[a], recentFrom: list[b], recentTo: list[list.length - 1] };
}

/** Fertigkeiten mit genug Messungen für „Anfang gegen jetzt“, die größte Verbesserung zuerst */
export function skillTrends(s) {
  return ALL.filter((x) => (s.skills[x.id]?.k || 0) >= 2 * HISTORY && s.skills[x.id].e.length && s.skills[x.id].r.length)
    .map((x) => {
      const early = historyWindow(s.skills[x.id].e);
      const recent = historyWindow(s.skills[x.id].r);
      // 10 Prozentpunkte zählen so viel wie 1 Sekunde schneller
      return { ...x, early, recent, score: (recent.acc - early.acc) * 100 + ((early.ms - recent.ms) / 1000) * 10 };
    })
    .sort((a, b) => b.score - a.score);
}

/** Fertigkeiten mit mindestens min Antworten, in Reihenfolge des Lernpfads */
export function skillStats(s, min = 8) {
  return ALL.filter((x) => (s.skills[x.id]?.t || 0) >= min).map((x) => {
    const k = s.skills[x.id];
    return { ...x, lv: k.lv, answers: k.t, acc: currentAcc(k), basis: k.r.length >= 5 ? Math.min(k.r.length, k.t) : k.t, avgMs: k.k > 0 ? k.ms / k.k : null };
  });
}

/** Schwächen: unter 85 % richtig, die schwächste zuerst */
export const weaknesses = (s, n = 3) =>
  skillStats(s).filter((x) => x.acc < 0.85).sort((a, b) => a.acc - b.acc || b.answers - a.answers).slice(0, n);

/** Stärken: mindestens 85 % richtig, die stärkste zuerst */
export const strengths = (s, n = 3) =>
  skillStats(s).filter((x) => x.acc >= 0.85).sort((a, b) => b.acc - a.acc || b.answers - a.answers).slice(0, n);

/** Trefferquote und Tempo je Einheit */
export function unitStats(s) {
  return UNITS.map((u, id) => {
    const ks = u.skills.map((x) => s.skills[x.id]).filter(Boolean);
    const add = (k) => ks.reduce((n, x) => n + x[k], 0);
    const [c, t, ms, k] = ['c', 't', 'ms', 'k'].map(add);
    return { id, title: u.title, answers: t, acc: t > 0 ? c / t : null, avgMs: k > 0 ? ms / k : null, progress: unitProgress(s, id) };
  });
}

export function pathStats(s) {
  const levels = Array(LEVELS + 1).fill(0);
  let steps = 0;
  for (const x of ALL) {
    const lv = Math.min(Math.max(0, skillLv(s, x.id)), LEVELS);
    levels[lv]++;
    steps += lv;
  }
  const reviews = NODES.filter((n) => n.type !== 'skill');
  const reviewsDone = reviews.filter((n) => s.reviews[n.id]).length;
  const lessonsTotal = ALL.length * LEVELS + reviews.length;
  const done = steps + reviewsDone;
  return {
    lessonsDone: done, lessonsTotal, skillsTotal: ALL.length, mastered: levels[LEVELS], started: ALL.length - levels[0],
    unitsDone: UNITS.filter((_, u) => unitDone(s, u)).length, unitsTotal: UNITS.length, reviewsDone, levels,
    remaining: Math.max(0, lessonsTotal - done), fraction: lessonsTotal ? done / lessonsTotal : 0,
  };
}

/** Hochrechnung bis zum Ende des Lernpfads (null, wenn alles geschafft ist) */
export function forecast(s, today = dayStr()) {
  const { remaining } = pathStats(s);
  if (remaining <= 0) return null;
  // Tempo: Lernpfad-Lektionen an den letzten 14 Tagen, an denen der Pfad weiterging
  const pathDays = Object.keys(s.days).filter((d) => s.days[d].p > 0 && d <= today).sort().reverse().slice(0, 14);
  const measured = pathDays.length >= 3;
  // Noch zu wenig gelernt: eine Lektion bringt etwa 10 XP, das Tagesziel jeden Tag
  let perDay = Math.max(1, Math.floor(s.settings.goal / 10));
  let daysPerWeek = 7;
  if (measured) {
    perDay = pathDays.reduce((n, d) => n + s.days[d].p, 0) / pathDays.length;
    // Wie oft gelernt wird: Lerntage der letzten 4 Wochen (seit dem Start, falls kürzer)
    const window = Math.max(1, Math.min(28, dayCount(firstDay(s), today)));
    daysPerWeek = Math.min(7, Math.max(1, (period(s, addDays(today, -(window - 1)), today).activeDays / window) * 7));
  }
  const learnDays = Math.ceil(remaining / perDay);
  const calendarDays = Math.ceil((learnDays * 7) / daysPerWeek);
  return { remaining, perDay, daysPerWeek, learnDays, calendarDays, finish: addDays(today, calendarDays), measured };
}

export function records(s) {
  const r = { bestXP: null, mostAnswers: null, longestTime: null, fastestDay: null, totalMs: 0, totalAnswers: 0, activeDays: 0 };
  const top = (k, day, value) => {
    if (value > (r[k]?.value ?? 0)) r[k] = { day, value };
  };
  // Feste Reihenfolge: bei Gleichstand zählt der frühere Tag
  for (const day of Object.keys(s.days).sort()) {
    const v = s.days[day];
    r.totalMs += v.ms;
    r.totalAnswers += v.t;
    if (dayActive(v)) r.activeDays++;
    top('bestXP', day, v.xp);
    top('mostAnswers', day, v.t);
    top('longestTime', day, v.ms);
    if (v.rn >= 20) {
      const avg = Math.round(v.rt / v.rn);
      if (avg < (r.fastestDay?.value ?? Infinity)) r.fastestDay = { day, value: avg };
    }
  }
  return { ...r, bestStreak: bestStreak(s), comboBest: s.comboBest, blitzBest: s.blitzBest, perfect: s.perfect, examBest: s.examBest, questDays: questDays(s) };
}

const PARTS = [
  [T('Morgens'), T('5–11 Uhr'), [5, 6, 7, 8, 9, 10]],
  [T('Mittags'), T('11–14 Uhr'), [11, 12, 13]],
  [T('Nachmittags'), T('14–18 Uhr'), [14, 15, 16, 17]],
  [T('Abends'), T('18–23 Uhr'), [18, 19, 20, 21, 22]],
  [T('Nachts'), T('23–5 Uhr'), [23, 0, 1, 2, 3, 4]],
];
/** Lektionen nach Tageszeit */
export const dayParts = (s) => PARTS.map(([title, hours, list]) => ({ title, hours, lessons: list.reduce((n, h) => n + (s.hours[h] || 0), 0) }));

/** Lernkalender: Spalten zu je 7 Tagen (Montag oben), die letzte ist die laufende Woche.
 *  level: 0 nicht gelernt, 1 unter halbem Tagesziel, 2 unter Tagesziel, 3 Tagesziel, 4 doppeltes Tagesziel */
export function calendar(s, weeks, today = dayStr()) {
  const g = Math.max(1, s.settings.goal);
  const thisWeek = monday(today);
  return Array.from({ length: weeks }, (_, w) =>
    Array.from({ length: 7 }, (_, k) => {
      const id = addDays(thisWeek, -7 * (weeks - 1 - w) + k);
      const xp = s.days[id]?.xp || 0;
      return { id, xp, level: xp <= 0 ? 0 : 2 * xp < g ? 1 : xp < g ? 2 : xp < 2 * g ? 3 : 4, future: id > today };
    }),
  );
}
