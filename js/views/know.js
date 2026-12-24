// Wissen: Spickzettel und alle Lernkarten zum Nachschlagen
import { UNITS } from '../curriculum/index.js';
import { store, showCard, selectTab } from '../store.js';
import { unitDone } from '../state.js';
import { $, $$, after, reduced, section, unitAttr } from '../ui.js';
import { icon, badge } from '../icons.js';
import { esc } from '../util.js';

const CHEAT = [
  ['Prozentwert', 'Grundwert · Prozentsatz : 100'],
  ['Grundwert', 'Prozentwert · 100 : Prozentsatz'],
  ['Prozentsatz', 'Prozentwert : Grundwert · 100'],
  ['Jahreszinsen', 'K · p : 100'],
  ['Monatszinsen', 'K · p · Monate : 1.200'],
  ['Tageszinsen (30/360)', 'K · p · Tage : 36.000'],
  ['Zinsen über die Zinszahl', '(K · Tage : 100) : (360 : p)'],
  ['Brutto bei 19 % MwSt.', 'Netto · 1,19'],
  ['Regel 72', 'Verdopplung ≈ 72 : Zinssatz (Jahre)'],
  ['Annuität pro Jahr', 'Darlehen · (Zins + Tilgung) : 100'],
  ['Devisen (Mengennotierung)', 'Fremdwährung = Euro · Kurs'],
  ['Geld- oder Briefkurs?', 'Kunde kauft Devisen → Geldkurs, verkauft → Briefkurs'],
  ['Skonto als Jahreszins (Überschlag)', 'Skontosatz · 360 : (Zahlungsziel − Skontofrist)'],
  ['Ausgabepreis (Fonds)', 'Rücknahmepreis + Ausgabeaufschlag'],
  ['Abgeltungsteuer', '(Ertrag − Freistellungsauftrag) : 4, dazu 5,5 % Soli auf die Steuer'],
  ['Eigenkapitalquote', 'Eigenkapital : Bilanzsumme · 100'],
];
/** Formeln so vorlesen, wie man sie spricht */
const spoken = (s) => [[' · ', ' mal '], [' : ', ' geteilt durch '], [' − ', ' minus '], [' ≈ ', ' ungefähr '], [' → ', ', also ']].reduce((t, [a, b]) => t.replaceAll(a, b), s);

const open = new Set();
let wanted = null;
/** Vom Lernpfad aus: Lernkarten dieser Einheit aufschlagen */
export function openUnit(ui) {
  wanted = ui;
  selectTab('know');
}

export function knowView(page) {
  function toggle(ui, on) {
    on ? open.add(ui) : open.delete(ui);
    const el = $(`.ku[data-u="${ui}"]`, page);
    el.classList.toggle('open', on);
    $('.foldhead', el).setAttribute('aria-expanded', on);
    $('.fold', el).toggleAttribute('inert', !on);
  }
  page.addEventListener('click', (e) => {
    const b = e.target.closest('button');
    if (!b) return;
    if (b.dataset.card) return showCard(b.dataset.card);
    const ui = Number(b.closest('.ku').dataset.u);
    toggle(ui, !open.has(ui));
    // Unten am Rand aufgeklappt? Dann so weit schieben, dass man etwas sieht
    if (open.has(ui)) after(300, () => {
      const r = b.closest('.ku').getBoundingClientRect();
      const p = page.getBoundingClientRect();
      const over = Math.min(r.bottom - (p.bottom - 110), r.top - p.top - 8);
      if (over > 0) page.scrollBy({ top: over, behavior: reduced() ? 'instant' : 'smooth' });
    });
  });
  function render() {
    const S = store.S;
    page.innerHTML = `<h1 class="e">Wissen</h1><p class="lead e">Die wichtigsten Formeln und alle Lernkarten zum Nachschlagen.</p>
      ${section('Spickzettel')}
      <ul class="cheat e" style="--i:1">${CHEAT.map(([t, f]) => `<li aria-label="${esc(`${t}: ${spoken(f)}`)}"><small>${t}</small><b>${f}</b></li>`).join('')}</ul>
      ${section('Lernkarten')}
      ${UNITS.map((u, ui) => {
        const on = open.has(ui);
        return `<div ${unitAttr(ui, `ku e${on ? ' open' : ''}`, `--i:${ui + 2}`)} data-u="${ui}"><button class="foldhead" aria-expanded="${on}"><span class="nr">${ui + 1}</span><span>${esc(u.title)}</span>${unitDone(S, ui) ? icon('done', 'ok') + '<span class="vh">geschafft</span>' : ''}${icon('down', 'down')}</button>
          <div class="fold"${on ? '' : ' inert'}><ul>${u.skills.map((s) => `<li><button class="press" data-card="${s.id}">${badge(s, 40)}<span>${esc(s.title)}<small>${esc(s.desc)}</small></span>${icon('right', 'right')}</button></li>`).join('')}</ul></div></div>`;
      }).join('')}`;
  }
  return {
    render,
    /** Nach dem Öffnen: gewünschte Einheit aufklappen und an den Anfang holen */
    opened() {
      if (wanted === null) return;
      const ui = wanted;
      wanted = null;
      $$('.ku.open', page).forEach((el) => Number(el.dataset.u) !== ui && toggle(Number(el.dataset.u), false));
      toggle(ui, true);
      const jump = (behavior) => {
        const el = $(`.ku[data-u="${ui}"]`, page);
        page.scrollTo({ top: page.scrollTop + el.getBoundingClientRect().top - page.getBoundingClientRect().top - 12, behavior });
      };
      jump('instant');
      after(620, () => jump(reduced() ? 'instant' : 'smooth'));
    },
  };
}
