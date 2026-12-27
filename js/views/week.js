// Wochenrückblick als Blatt: ein Satz, die sieben Tage, sechs Kennzahlen gegen die Woche davor und ein Thema
import { store } from '../store.js';
import { dayActive } from '../state.js';
import { lastWeek, isFresh, weekReview } from '../week.js';
import { sheet, UNIT_VARS } from '../ui.js';
import { icon, coin, taler } from '../icons.js';
import { addDays, esc, fmt } from '../util.js';
import { delta, fitTiles, pct, tile } from './stats.js';
import { tr, num, count, duration, seconds, shortDate, dayName } from '../i18n.js';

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
    : `${tr('%a richtig', pct(t.acc))} · ${count(t.answers, 'Aufgabe', 'Aufgaben')}`;
  return `<div class="card roomy"><h3 class="gh s">${icon(t.better ? 'chart' : 'star')}${t.better ? tr('Am meisten verbessert') : tr('Deine Stärke')}</h3><div class="item u" style="${UNIT_VARS[t.unit]}"><i></i><span><b>${esc(tr(t.title))}</b>${text}</span></div></div>`;
}

export function openWeek(from) {
  seenWeek(from);
  const S = store.S;
  const r = weekReview(S, from);
  const { now: n, before: b } = r;
  const sec = (ms) => Math.floor(ms / 1000);
  const small = (label, ic, value, d, sub) => tile(label, ic, value, { small: true, d, sub });
  const dlg = sheet(
    `<div class="sheettitle"><h2>${tr('Deine Woche')}</h2><button class="closex press" data-a="close" aria-label="${tr('Schließen')}">${icon('x')}</button></div>
     <div class="wtop">${taler(b && n.xp < b.xp ? 'happy' : 'cheer', 84)}<div><small>${weekSpan(from)}</small><h3>${tr(r.title)}</h3><p>${tr(r.text)}</p></div></div>
     <ol class="week">${Array.from({ length: 7 }, (_, i) => addDays(from, i))
       .map((d) => {
         const on = !!S.days[d] && dayActive(S.days[d]);
         return `<li class="${on ? 'on' : ''}" aria-label="${dayName(d)}: ${on ? tr('gelernt') : tr('nicht gelernt')}">${dayName(d)}<i>${on ? icon('check') : ''}</i></li>`;
       })
       .join('')}</ol>
     <div class="tiles">
      ${small(tr('Lerntage'), icon('calendar'), tr(`${n.activeDays} von 7`), delta.amount(n.activeDays, b?.activeDays, String), tr('in dieser Woche'))}
      ${small('XP', coin(), num(n.xp), delta.amount(n.xp, b?.xp, num), tr('Ø %a pro Lerntag', num(Math.round(n.xp / n.activeDays))))}
      ${small(tr('Aufgaben'), icon('tasks'), num(n.answers), delta.amount(n.answers, b?.answers, num), tr(`${fmt(n.correct)} richtig`))}
      ${small(tr('Lernzeit'), icon('clock'), duration(n.ms), delta.amount(sec(n.ms), b && sec(b.ms), (s) => duration(s * 1000)), tr('Ø %a pro Lerntag', duration(Math.floor(n.ms / n.activeDays))))}
      ${small(tr('Trefferquote'), icon('target'), n.accuracy == null ? '–' : pct(n.accuracy), delta.accuracy(n.accuracy, b?.accuracy), tr('aller Antworten'))}
      ${small(tr('Ø Antwortzeit'), icon('timer'), n.avgMs == null ? '–' : seconds(n.avgMs), delta.speed(n.avgMs, b?.avgMs), tr('pro Aufgabe'))}
     </div>
     ${about(r.topic)}${b ? '<p class="small">' + tr('Pfeile: Vergleich mit der Woche davor.') + '</p>' : ''}`,
    { label: tr('Wochenrückblick %a', weekSpan(from)) },
  );
  fitTiles(dlg);
}
