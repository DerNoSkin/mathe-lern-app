// Eigenes Training: was man auswählt (Themen, Länge, Schwierigkeit) und was sich daraus ergibt.
// Dieselben Regeln wie in der iPhone-App (ios/KopfkapitalCore/CustomTraining.swift).
import { UNITS, SKILLS, LEVELS } from './curriculum/index.js';
import { startedSkills, skillLv } from './state.js';
import { weaknesses } from './stats.js';
import { dayStr, dayNumber } from './util.js';
import { tr, T } from './i18n.js';

export const COUNTS = [10, 20, 30];
export const MODES = [
  { id: 'easy', title: T('Leicht'), hint: T('Alles auf Stufe 1, zum Aufwärmen und für mehr Tempo.') },
  { id: 'reached', title: T('Wie erreicht'), hint: T('Jedes Thema auf der Stufe, die du geschafft hast.') },
  { id: 'hard', title: T('Schwer'), hint: T(`Alles auf Stufe ${LEVELS}, auch wo du noch nicht so weit bist.`) },
];
/** So viele Tage ohne Übung gelten als lange */
export const STALE_DAYS = 14;

/** Auswahl aus einer Menge von Themen; resetAt merkt sich, zu welchem Lernstand sie gehört */
export const makeChoice = (s, ids, count, mode) => ({ skills: startedSkills(s).filter((id) => ids.has(id)), count, mode, resetAt: s.resetAt });

/** Gemerkte Auswahl prüfen: Es zählen nur begonnene Themen (null: nichts übrig, oder inzwischen wurde zurückgesetzt) */
export function readChoice(c, s) {
  if (!c || c.resetAt !== s.resetAt || !Array.isArray(c.skills) || !COUNTS.includes(c.count) || !MODES.some((m) => m.id === c.mode)) return null;
  const out = makeChoice(s, new Set(c.skills), c.count, c.mode);
  return out.skills.length ? out : null;
}

/** Vorschlag, solange nichts gemerkt ist: Gibt es erst eine Einheit, ist sie schon gewählt. */
export function firstChoice(s) {
  const ids = startedSkills(s);
  const one = ids.every((id) => SKILLS[id].unit === SKILLS[ids[0]].unit);
  return makeChoice(s, new Set(one ? ids : []), COUNTS[0], 'reached');
}

/** Gewählte Themen mit der Stufe ihrer Aufgaben */
export const choicePool = (s, { skills, mode }) =>
  skills.map((id) => ({ id, lv: mode === 'easy' ? 1 : mode === 'hard' ? LEVELS : Math.min(LEVELS, skillLv(s, id)) }));

/**
 * XP für n Aufgaben: je Aufgabe einer, wie im Tagestraining. Leichter als schon geschafft zählt halb – sonst wären viele
 * leichte Aufgaben der bequemste Weg zu XP.
 */
export const customXP = (s, tasks, n) => (tasks.some((t) => t.lv < Math.min(LEVELS, skillLv(s, t.id))) ? Math.ceil(n / 2) : n);
export const choiceXP = (s, c) => customXP(s, choicePool(s, c), c.count);

/** Auswahl in Worten, schon übersetzt: ganze Einheiten mit ihrem Namen, sonst die Themen */
export function choiceName(s, { skills }) {
  const ids = startedSkills(s);
  if (skills.length === ids.length && ids.length > 1) return tr('Alle Themen');
  return UNITS.flatMap((u) => {
    const mine = u.skills.filter((x) => ids.includes(x.id));
    const on = mine.filter((x) => skills.includes(x.id));
    return on.length > 1 && on.length === mine.length ? [tr(u.title)] : on.map((x) => tr(x.title));
  }).join(', ');
}

/** Schnellauswahl; was leer wäre, fehlt */
export function presets(s, today = dayStr()) {
  const ids = startedSkills(s);
  const weak = weaknesses(s, Infinity).map((x) => x.id);
  const long = (id) => {
    const last = dayNumber(s.skills[id].last);
    return last === null || dayNumber(today) - last >= STALE_DAYS;
  };
  return [
    { id: 'all', title: T('Alle'), skills: ids },
    { id: 'weak', title: T('Schwächen'), skills: ids.filter((id) => weak.includes(id)) },
    { id: 'stale', title: T('Lange nicht geübt'), skills: ids.filter(long) },
  ].filter((p) => p.skills.length);
}
