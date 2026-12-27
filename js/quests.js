// Tagesaufgaben: jeden Tag drei kleine Ziele – ein leichtes, ein mittleres, ein forderndes. Alles ergibt sich aus Datum und
// Lerntag, gespeichert wird nichts. Wie in der iPhone-App (ios/KopfkapitalCore/Quests.swift).
import { dayActive } from './state.js';
import { dayNumber, plural } from './util.js';
import { tr } from './i18n.js';

/** Arten: Ziel je Schwierigkeit und der Wert eines Lerntags. Alle Werte wachsen nur – Geschafftes bleibt geschafft. */
const KINDS = {
  x: { goals: [20, 30, 45], value: (d) => d.xp },
  l: { goals: [2, 3, 4], value: (d) => d.n },
  c: { goals: [12, 25, 35], value: (d) => d.c },
  m: { goals: [2, 4, 6], value: (d) => Math.floor(d.ms / 60000) },
  p: { goals: [1, 2, 3], value: (d) => d.p },
  t: { goals: [1, 2, 3], value: (d) => Math.max(0, d.n - d.p) }, // alles außerhalb des Lernpfads
};

/**
 * Tag für Tag die Arten für leicht, mittel und fordernd, nach 52 Tagen von vorn (kein Vielfaches von 7, also hat kein
 * Wochentag immer dieselben). Mindestens ein Ziel lenkt auf Lernpfad oder Training, XP und Lektionen kommen nie zusammen
 * und liegen über dem, was Lernpfad und Training ohnehin bringen. Kein Ziel folgt am nächsten Tag noch einmal.
 * Bitte nicht ändern: Sonst hätten auch vergangene Tage andere Aufgaben.
 */
const PLAN = ('mpt ctx plc mtp tcx ptm tlc pcx tpm ctl pmc tpx cmt pcl txm ptc mpl tcm pxc tmp cpl pct tlm cpx mtc plm tpc mtx cmp tpl mct pxm ' +
  'ctp tml cpm ptx mcp ptl tmc mpx ctm pml cpt tmx mpc tcl pmt txc pcm mtl tcp pmx').split(' ');

/** Der allererste Lerntag ist überschaubar: nach etwa drei Lektionen geschafft */
const FIRST = [['p', 1], ['x', 20], ['c', 20]];

const EMPTY = { xp: 0, n: 0, c: 0, t: 0, ms: 0, p: 0 };
const firstLearned = (s) => Object.keys(s.days).filter((d) => dayActive(s.days[d])).sort()[0] ?? null;

function build(s, day, first) {
  const d = s.days[day] ?? EMPTY;
  const n = PLAN.length;
  const list = first === null || day <= first ? FIRST : [...PLAN[((dayNumber(day) % n) + n) % n]].map((k, i) => [k, KINDS[k].goals[i]]);
  return list.map(([kind, goal]) => {
    const value = KINDS[kind].value(d);
    return { kind, goal, value, done: value >= goal };
  });
}

/** Die drei Aufgaben eines Tages: [{ kind, goal, value, done }] */
export const quests = (s, day) => build(s, day, firstLearned(s));

/** An so vielen Tagen waren alle drei geschafft */
export function questDays(s) {
  const first = firstLearned(s);
  return Object.keys(s.days).filter((d) => build(s, d, first).every((q) => q.done)).length;
}

/** finished: Der Lernpfad ist durchgespielt – dann zählen wiederholte Tresore weiter als Lernpfad */
export function questText({ kind, goal }, finished = false) {
  switch (kind) {
    case 'x':
      return tr(`Sammle ${goal} XP`);
    case 'l':
      return tr(`Schließe ${goal} Lektionen ab`);
    case 'c':
      return tr(`Löse ${goal} Aufgaben richtig`);
    case 'm':
      return tr(`Lerne ${goal} Minuten`);
    case 'p':
      return finished ? tr(`Wiederhole ${plural(goal, 'Tresor', 'Tresore')}`) : tr(`Mach ${plural(goal, 'Lektion', 'Lektionen')} im Lernpfad`);
    default:
      return tr(`Mach ${plural(goal, 'Lektion', 'Lektionen')} im Training`);
  }
}
