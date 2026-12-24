// Wochenrückblick als Blatt: ein Satz, die sieben Tage, sechs Kennzahlen gegen die Woche davor und ein Thema
import { store } from '../store.js';
import { dayActive } from '../state.js';
import { lastWeek, isFresh, weekReview } from '../week.js';
import { sheet, UNIT_VARS } from '../ui.js';
import { icon, coin, taler } from '../icons.js';
import { addDays, duration, esc, fmt, seconds, shortDate, weekday, WEEKDAYS } from '../util.js';
import { delta, fitTiles, pct, tile } from './stats.js';

// Nur auf diesem Gerät gemerkt: Montag der Woche, deren Hinweis schon geöffnet oder weggetippt wurde
const SEEN = 'kopfkapital.woche';
let seen = null;
try {
  seen = localStorage.getItem(SEEN);
} catch {
  /* gesperrt: Dann kommt der Hinweis beim nächsten Start noch einmal */
}
export function seenWeek(from) {
  seen = from;
  try {
    localStorage.setItem(SEEN, from);
  } catch {
    /* siehe oben */
  }
}

/** Montag der vergangenen Woche, solange ihr Rückblick noch nicht angesehen wurde (sonst null) */
export function freshWeek() {
  const from = lastWeek(store.S, store.today);
  return from && isFresh(from, store.today) && from !== seen ? from : null;
}

export const weekSpan = (from) => `${shortDate(from)}–${shortDate(addDays(from, 6))}`;

function about(t) {
  if (!t) return '';
  const text = t.better
    ? `${pct(t.early.acc)} → ${pct(t.recent.acc)} · ${seconds(t.early.ms)} → ${seconds(t.recent.ms)}`
    : `${pct(t.acc)} richtig · ${fmt(t.answers)}\u00a0Aufgaben`;
  return `<div class="card roomy"><h3 class="gh s">${icon(t.better ? 'chart' : 'star')}${t.better ? 'Am meisten verbessert' : 'Deine Stärke'}</h3><div class="item u" style="${UNIT_VARS[t.unit]}"><i></i><span><b>${esc(t.title)}</b>${text}</span></div></div>`;
}

export function openWeek(from) {
  seenWeek(from);
  const S = store.S;
  const r = weekReview(S, from);
  const { now: n, before: b } = r;
  const num = (v) => fmt(v);
  const sec = (ms) => Math.floor(ms / 1000);
  const small = (label, ic, value, d, sub) => tile(label, ic, value, { small: true, d, sub });
  const dlg = sheet(
    `<div class="sheettitle"><h2>Deine Woche</h2><button class="closex press" data-a="close" aria-label="Schließen">${icon('x')}</button></div>
     <div class="wtop">${taler(b && n.xp < b.xp ? 'happy' : 'cheer', 84)}<div><small>${weekSpan(from)}</small><h3>${r.title}</h3><p>${r.text}</p></div></div>
     <ol class="week">${Array.from({ length: 7 }, (_, i) => addDays(from, i))
       .map((d) => {
         const on = !!S.days[d] && dayActive(S.days[d]);
         return `<li class="${on ? 'on' : ''}" aria-label="${WEEKDAYS[weekday(d)]}: ${on ? 'gelernt' : 'nicht gelernt'}">${WEEKDAYS[weekday(d)]}<i>${on ? icon('check') : ''}</i></li>`;
       })
       .join('')}</ol>
     <div class="tiles">
      ${small('Lerntage', icon('calendar'), `${n.activeDays} von 7`, delta.amount(n.activeDays, b?.activeDays, String), 'in dieser Woche')}
      ${small('XP', coin(), num(n.xp), delta.amount(n.xp, b?.xp, num), `Ø ${num(Math.round(n.xp / n.activeDays))} pro Lerntag`)}
      ${small('Aufgaben', icon('tasks'), num(n.answers), delta.amount(n.answers, b?.answers, num), `${num(n.correct)} richtig`)}
      ${small('Lernzeit', icon('clock'), duration(n.ms), delta.amount(sec(n.ms), b && sec(b.ms), (s) => duration(s * 1000)), `Ø ${duration(Math.floor(n.ms / n.activeDays))} pro Lerntag`)}
      ${small('Trefferquote', icon('target'), n.accuracy == null ? '–' : pct(n.accuracy), delta.accuracy(n.accuracy, b?.accuracy), 'aller Antworten')}
      ${small('Ø Antwortzeit', icon('timer'), n.avgMs == null ? '–' : seconds(n.avgMs), delta.speed(n.avgMs, b?.avgMs), 'pro Aufgabe')}
     </div>
     ${about(r.topic)}${b ? '<p class="small">Pfeile: Vergleich mit der Woche davor.</p>' : ''}`,
    { label: `Wochenrückblick ${weekSpan(from)}` },
  );
  fitTiles(dlg);
}
