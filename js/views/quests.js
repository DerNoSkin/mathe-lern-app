// Leiste unter der Kopfzeile des Lernpfads: Stand der Tagesaufgaben, montags darunter der Hinweis auf den Wochenrückblick.
// Sie liegt außerhalb der Liste, denn der Pfad öffnet sich bei der aktuellen Lektion – oben in der Liste sähe man sie nie.
import { store, unfinished } from '../store.js';
import { quests, questDays, questText } from '../quests.js';
import { currentNode } from '../state.js';
import { NODES } from '../curriculum/index.js';
import { $, $$, h, after, meter, setMeter, sheet } from '../ui.js';
import { icon, coin } from '../icons.js';
import { haptic } from '../sound.js';
import { plural } from '../util.js';
import { freshWeek, openWeek, seenWeek } from './week.js';
import { tr } from '../i18n.js';

const ICONS = { l: 'lessons', c: 'tasks', m: 'clock', p: 'map', t: 'dumbbell' };
/** Text der Aufgabe, passend zum Stand des Lernpfads */
export const questLabel = (q) => questText(q, currentNode(store.S) >= NODES.length);

/** Zeile im Blatt: Symbol (geschafft: Haken), Text, Balken, Stand */
const row = (q) => {
  const value = Math.min(q.value, q.goal);
  return `<li class="${q.done ? 'done' : ''}"><span class="o">${q.done ? icon('check') : q.kind === 'x' ? coin() : icon(ICONS[q.kind])}</span>
    <div><p>${questLabel(q)}</p>${meter(value / q.goal, 'thin', q.done ? '--c:var(--ok)' : '')}</div><b role="img" aria-label="${q.done ? tr('geschafft') : tr(`${value} von ${q.goal}`)}">${value}/${q.goal}</b></li>`;
};

function openQuests() {
  const list = quests(store.S, store.today);
  const days = questDays(store.S);
  sheet(
    `<div class="sheettitle"><h2>${tr('Tagesaufgaben')}</h2><button class="closex press" data-a="close" aria-label="${tr('Schließen')}">${icon('x')}</button></div>
     <ul class="quests">${list.map(row).join('')}</ul>
     <p class="small">${list.every((q) => q.done) ? tr('Alle geschafft! Morgen warten drei neue auf dich.') : tr('Jede Lektion zählt mit. Morgen warten drei neue auf dich.')}${days ? ` ${tr(`Bisher hast du an ${plural(days, 'Tag', 'Tagen')} alle drei geschafft.`)}` : ''}</p>`,
    { label: tr('Tagesaufgaben') },
  );
}

/** Setzt die Leiste vor die Seite und liefert die Funktion, die sie auf den Stand bringt */
export function pins(page) {
  const el = h(`<div class="pins"><button class="qbar press" data-a="quests"><b></b><span class="trio">${meter(0, 'thin').repeat(3)}</span><span class="num"></span>${icon('right')}</button></div>`);
  page.before(el);
  let week = null; // { from, bar }

  /** Hinweis auf den Rückblick der Woche ab from zeigen (null: ausblenden) */
  function hint(from) {
    if (from === (week?.from ?? null)) return;
    const old = week?.bar;
    old?.classList.add('out');
    if (old) after(200, () => old.remove());
    week = null;
    el.classList.toggle('two', from !== null);
    if (from === null) return;
    const bar = h(`<div class="wbar"><button class="press" data-a="week">${icon('calendar')}${tr('Dein Wochenrückblick ist da')}</button><button class="wx press" data-a="seen" aria-label="${tr('Wochenrückblick ausblenden')}">${icon('x')}</button></div>`);
    week = { from, bar };
    el.append(bar);
  }

  el.addEventListener('click', (e) => {
    const a = e.target.closest('[data-a]')?.dataset.a;
    if (!a) return;
    haptic.tap();
    if (a === 'quests') openQuests();
    else if (week) {
      // Geöffnet oder weggetippt: Der Hinweis hat seinen Zweck erfüllt, in der Statistik bleibt der Rückblick
      const { from } = week;
      if (a === 'week') openWeek(from);
      else seenWeek(from);
      hint(null);
    }
  });

  return () => {
    const list = quests(store.S, store.today);
    const done = list.filter((q) => q.done).length;
    const bar = $('.qbar', el);
    $('b', bar).textContent = done === 3 ? tr('Tagesaufgaben geschafft') : tr('Tagesaufgaben');
    $('.num', bar).textContent = `${done}/3`;
    bar.setAttribute('aria-label', tr(`Tagesaufgaben: ${done} von 3 geschafft`));
    $$('.meter', bar).forEach((m, i) => {
      m.style.setProperty('--c', `var(${list[i].done ? '--gold' : '--pri'})`);
      setMeter(m, list[i].value / list[i].goal);
    });
    // Eins nach dem anderen: Wartet eine unterbrochene Lektion, kommt der Rückblick danach
    hint(unfinished() ? null : freshWeek());
  };
}
