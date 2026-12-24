// Lehrplan: Einheiten → Fertigkeiten (Skills). Jede Fertigkeit hat 3 Stufen.
import u1 from './u01-grundlagen.js';
import u2 from './u02-tricks.js';
import u3 from './u03-euro.js';
import u4 from './u04-dreisatz.js';
import u5 from './u05-prozent.js';
import u6 from './u06-prozentprofi.js';
import u7 from './u07-zinsen.js';
import u8 from './u08-zinsprofi.js';
import u9 from './u09-anlegen.js';
import u10 from './u10-devisen.js';
import u11 from './u11-kredite.js';
import u12 from './u12-bankpraxis.js';
import { nb } from './helpers.js';

export const LEVELS = 3;
export const UNITS = [u1, u2, u3, u4, u5, u6, u7, u8, u9, u10, u11, u12];

/** Karten und Aufgaben mit geschützten Leerzeichen zwischen Zahl und Einheit. */
const cardNb = (c) =>
  Object.fromEntries(Object.entries(c).map(([k, v]) => [k, k === 'table' ? v.map((row) => row.map(nb)) : Array.isArray(v) ? v.map(nb) : nb(v)]));
const rawNb = (r) => {
  const out = { ...r, q: nb(r.q), steps: r.steps.map(nb) };
  if (r.story) out.story = nb(r.story);
  if (r.label) out.label = nb(r.label);
  if (r.options) out.options = r.options.map(nb);
  return out;
};

export const SKILLS = {};
UNITS.forEach((u, ui) => {
  u.index = ui;
  u.skills.forEach((s, si) => {
    const gen = s.gen;
    s.gen = (lv) => rawNb(gen(lv));
    s.card = s.card.map(cardNb);
    s.unit = ui;
    s.index = si;
    SKILLS[s.id] = s;
  });
});

/** Lernpfad: alle Knoten in Reihenfolge (Fertigkeiten + Tresor-Wiederholung je Einheit). */
export const NODES = [];
UNITS.forEach((u, ui) => {
  u.skills.forEach((s) => NODES.push({ type: 'skill', unit: ui, skill: s.id }));
  NODES.push({ type: 'review', unit: ui, id: u.id });
});
