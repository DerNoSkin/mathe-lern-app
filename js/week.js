// Wochenrückblick: die vergangene Woche (Montag bis Sonntag) mit der Woche davor verglichen, dazu ein Thema und ein Satz, der
// zu den Zahlen passt. Wie in der iPhone-App (ios/KopfkapitalCore/WeekReview.swift).
import { dayActive } from './state.js';
import { period, skillTrends, strengths } from './stats.js';
import { addDays, monday, dayStr } from './util.js';

/** Montag der letzten abgeschlossenen Woche, in der gelernt wurde (null: es gibt noch keine) */
export function lastWeek(s, today = dayStr()) {
  const start = monday(today);
  const day = Object.keys(s.days).filter((d) => d < start && dayActive(s.days[d])).sort().at(-1);
  return day ? monday(day) : null;
}

/** Liegt diese Woche direkt hinter uns? Nur dann gibt es im Lernpfad eine Karte. */
export const isFresh = (from, today = dayStr()) => from === addDays(monday(today), -7);

/** Rückblick auf die Woche ab Montag from. before: null, wenn in der Woche davor nicht gelernt wurde */
export function weekReview(s, from) {
  const to = addDays(from, 6);
  const now = period(s, from, to);
  const prev = period(s, addDays(from, -7), addDays(from, -1));
  const before = prev.activeDays ? prev : null;
  const started = Object.keys(s.days).some((d) => d < from && dayActive(s.days[d]));
  return { from, to, now, before, topic: topic(s, from), ...verdict(now, before, started) };
}

/** Von den seither geübten Themen das mit der größten Verbesserung, sonst das stärkste (null: noch zu wenig Aufgaben) */
function topic(s, from) {
  const recent = (x) => s.skills[x.id].last >= from;
  const up = skillTrends(s).find((x) => x.score > 2 && recent(x));
  if (up) return { better: true, id: up.id, title: up.title, unit: up.unit, early: up.early, recent: up.recent };
  const top = strengths(s, Infinity).find(recent);
  return top ? { better: false, id: top.id, title: top.title, unit: top.unit, acc: top.acc, answers: top.answers } : null;
}

/** Überschrift und Satz. Das Erfreulichste zuerst; war es weniger, steht es ehrlich da – ohne Vorwurf. */
function verdict(now, before, started) {
  const days = now.activeDays;
  if (days === 7) return { title: 'Jeden Tag gelernt!', text: 'Sieben von sieben Tagen. Mehr Regelmäßigkeit geht nicht.' };
  if (!before) {
    return started
      ? { title: 'Schön, dass du wieder da bist!', text: 'Nach einer Pause ist der Wiedereinstieg das Schwerste, und den hast du geschafft.' }
      : { title: 'Der Anfang ist gemacht!', text: 'Das war deine erste Woche. Ab jetzt siehst du hier jeden Montag, wie es weitergeht.' };
  }
  const enough = now.answers >= 20 && before.answers >= 20;
  const surer = enough && now.accuracy - before.accuracy >= 0.03;
  const faster = enough && now.avgMs !== null && before.avgMs !== null && now.avgMs <= 0.95 * before.avgMs;
  if (10 * now.xp >= 11 * before.xp) {
    return { title: 'Mehr geschafft als davor!', text: surer ? 'Mehr XP und dazu noch sicherer gerechnet. Stark!' : faster ? 'Mehr XP und dazu noch schneller gerechnet. Stark!' : 'Du hast mehr XP gesammelt als in der Woche davor. Weiter so!' };
  }
  const less = 10 * now.xp <= 9 * before.xp;
  if (surer || faster) {
    const how = surer && faster ? 'sicherer und schneller' : surer ? 'sicherer' : 'schneller';
    return { title: `${how[0].toUpperCase()}${how.slice(1)} geworden!`, text: less ? `Etwas weniger gerechnet als in der Woche davor, dafür ${how}. Das zählt.` : `Du rechnest ${how} als in der Woche davor. Dein Üben zahlt sich aus.` };
  }
  if (less) return { title: 'Eine ruhigere Woche', text: 'Es war weniger als in der Woche davor, und das ist in Ordnung. Schon eine kurze Lektion am Tag hält dich im Rhythmus.' };
  return { title: 'Schön drangeblieben!', text: 'Etwa so viel wie in der Woche davor. Genau diese Regelmäßigkeit bringt dich voran.' };
}
