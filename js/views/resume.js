// Karte ganz oben im Lernpfad: eine unterbrochene Lektion fortsetzen oder verwerfen. Sie bleibt beim Scrollen stehen, denn
// der Pfad öffnet sich bei der aktuellen Lektion.
import { UNITS, SKILLS } from '../curriculum/index.js';
import { unfinished, resumeLesson, dropLesson } from '../store.js';
import { $, h, ask, meter } from '../ui.js';
import { icon } from '../icons.js';
import { haptic } from '../sound.js';
import { esc } from '../util.js';

const NAMES = { train: 'Tagestraining', mistakes: 'Fehler wiederholen', exam: 'Probeprüfung', jump: 'Einstufungstest', custom: 'Eigenes Training' };
/** Neue Arten von Lektionen laufen mit: nach dem Thema benannt, sonst schlicht „Training“ */
function title(l) {
  if (l.kind === 'review') return `Tresor: ${UNITS[l.unit].title}`;
  const skill = SKILLS[l.skill]?.title;
  return NAMES[l.kind] ?? (skill ? skill + (l.kind === 'skill' ? ` · Stufe ${l.lv}` : '') : 'Training');
}

/** Liefert die Funktion, die die Karte auf den Stand bringt */
export function resumeCard(page) {
  let card = null;
  let shown = null;
  /** Karte einsetzen oder entfernen, ohne dass der Pfad darunter springt */
  function swap(change) {
    const mark = $('.unit', page);
    const y = mark.getBoundingClientRect().top;
    change();
    if (page.scrollTop > 0) page.scrollTop += mark.getBoundingClientRect().top - y;
  }
  return function update() {
    const s = unfinished();
    if (s?.lesson === shown?.lesson) return;
    shown = s;
    if (card) swap(() => card.remove());
    card = null;
    if (!s) return;
    const l = s.lesson;
    card = h(`<div class="resume" role="group" aria-label="Unterbrochene Lektion">
      <button class="go press" aria-label="Weitermachen: ${esc(title(l))}, ${l.done} von ${l.slots} Aufgaben geschafft"><span class="o">${icon('arrow')}</span>
        <span class="t"><b>Weitermachen?</b><span>${esc(title(l))}</span><span class="part">${meter(l.progress, 'thin')}<small>${l.done} / ${l.slots}</small></span></span></button>
      <button class="xbtn" aria-label="Lektion verwerfen">${icon('x')}</button></div>`);
    $('.go', card).addEventListener('click', () => {
      haptic.tap();
      resumeLesson();
    });
    $('.xbtn', card).addEventListener('click', async () => {
      const yes = await ask({
        title: 'Lektion verwerfen?',
        text: 'Die angefangene Lektion lässt sich dann nicht mehr fortsetzen.',
        ok: 'Verwerfen',
        cancel: 'Behalten',
        destructive: true,
      });
      if (yes) dropLesson();
    });
    swap(() => page.prepend(card));
  };
}
