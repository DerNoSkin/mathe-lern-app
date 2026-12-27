// Karte ganz oben im Lernpfad: eine unterbrochene Lektion fortsetzen oder verwerfen. Sie bleibt beim Scrollen stehen, denn
// der Pfad öffnet sich bei der aktuellen Lektion.
import { UNITS, SKILLS } from '../curriculum/index.js';
import { unfinished, resumeLesson, dropLesson } from '../store.js';
import { $, h, ask, meter } from '../ui.js';
import { icon } from '../icons.js';
import { haptic } from '../sound.js';
import { esc } from '../util.js';
import { tr, T } from '../i18n.js';

const NAMES = { train: T('Tagestraining'), mistakes: T('Fehler wiederholen'), exam: T('Probeprüfung'), jump: T('Einstufungstest'), custom: T('Eigenes Training') };
/** Neue Arten von Lektionen laufen mit: nach dem Thema benannt, sonst schlicht „Training“ */
function title(l) {
  if (l.kind === 'review') return tr('Tresor: %a', tr(UNITS[l.unit].title));
  const skill = tr(SKILLS[l.skill]?.title);
  if (NAMES[l.kind]) return tr(NAMES[l.kind]);
  return !skill ? tr('Training') : l.kind === 'skill' ? tr(`%a · Stufe ${l.lv}`, skill) : skill;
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
    card = h(`<div class="resume" role="group" aria-label="${tr('Unterbrochene Lektion')}">
      <button class="go press" aria-label="${esc(tr(`Weitermachen: %a, ${l.done} von ${l.slots} Aufgaben geschafft`, title(l)))}"><span class="o">${icon('arrow')}</span>
        <span class="t"><b>${tr('Weitermachen?')}</b><span>${esc(title(l))}</span><span class="part">${meter(l.progress, 'thin')}<small>${l.done} / ${l.slots}</small></span></span></button>
      <button class="xbtn" aria-label="${tr('Lektion verwerfen')}">${icon('x')}</button></div>`);
    $('.go', card).addEventListener('click', () => {
      haptic.tap();
      resumeLesson();
    });
    $('.xbtn', card).addEventListener('click', async () => {
      const yes = await ask({
        title: tr('Lektion verwerfen?'),
        text: tr('Die angefangene Lektion lässt sich dann nicht mehr fortsetzen.'),
        ok: tr('Verwerfen'),
        cancel: tr('Behalten'),
        destructive: true,
      });
      if (yes) dropLesson();
    });
    swap(() => page.prepend(card));
  };
}
