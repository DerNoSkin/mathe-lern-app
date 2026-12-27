// Wissen: Suche, alle Lernkarten und die Formelsammlung zum Nachschlagen
import { UNITS, SKILLS } from '../curriculum/index.js';
import { store, showCard, selectTab } from '../store.js';
import { unitDone } from '../state.js';
import { weaknesses } from '../stats.js';
import { search, formulas } from '../search.js';
import { $, $$, after, play, reduced, section, unitAttr } from '../ui.js';
import { icon, badge, taler } from '../icons.js';
import { esc, wholePercent } from '../util.js';
import { tr, T, count, spoken } from '../i18n.js';

const PARTS = [['cards', T('Lernkarten')], ['formulas', T('Formeln')]];
const open = new Set();
let wanted = null;
/** Vom Lernpfad aus: Lernkarten dieser Einheit aufschlagen */
export function openUnit(ui) {
  wanted = ui;
  selectTab('know');
}

/** Zeile, die eine Lernkarte öffnet. title und text sind fertiges HTML. */
const row = (id, title, text, cls = '') =>
  `<li ${unitAttr(SKILLS[id].unit)}><button class="press" data-card="${id}">${badge(SKILLS[id], 40)}<span>${title}<small${cls && ` class="${cls}"`}>${text}</small></span>${icon('right', 'right')}</button></li>`;
/** Formel: Passt sie nicht in eine Zeile, bricht sie nach dem ersten =, ≈ oder → um */
const equation = (html) => {
  const k = html.search(/ [=≈→] /);
  const left = html.slice(0, k + 3);
  return k < 0 || left.split('<mark>').length > left.split('</mark>').length ? html : `${left}<i>${html.slice(k + 3)}</i>`;
};
const marked = (pieces) => pieces.map(([t, hit]) => (hit ? `<mark>${esc(t)}</mark>` : esc(t))).join('');

/** Alle Formeln auf einen Blick; antippen öffnet die Lernkarte */
const collection = () =>
  formulas().map(({ unit, topics }) => `<div ${unitAttr(unit, 'ku formulas')}><h2 class="foldhead"><span class="nr">${unit + 1}</span><span>${esc(tr(UNITS[unit].title))}</span></h2>
    <ul>${topics.map(({ id, formulas: list }) => {
      const title = esc(tr(SKILLS[id].title));
      return `<li><button class="press" data-card="${id}" aria-label="${title}${list[0][0] === '=' ? '' : ':'} ${esc(list.map(spoken).join('; '))}"><span><small>${title}</small>${list.map((f) => `<b>${equation(esc(f))}</b>`).join('')}</span>${icon('right', 'right')}</button></li>`;
    }).join('')}</ul></div>`).join('');

export function knowView(page) {
  let input = null;
  let part = 'cards';
  /** Zuletzt gezeigte Treffer: Nur was sich ändert, wird neu gezeichnet */
  let shown = '';

  function build() {
    page.innerHTML = `<h1 class="e">${tr('Wissen')}</h1>
      <form class="find e" role="search">${icon('search')}<input type="search" placeholder="${tr('Thema, Formel oder Begriff')}" aria-label="${tr('Lernkarten durchsuchen')}" enterkeyhint="search" autocomplete="off" autocorrect="off" autocapitalize="off" spellcheck="false"><button type="button" class="wipe" aria-label="${tr('Suche löschen')}" hidden>${icon('x')}</button></form>
      <p class="vh" role="status"></p>
      <div class="hits" hidden></div>
      <div class="browse stack"><div class="seg e" role="radiogroup" aria-label="${tr('Ansicht')}" style="--n:${PARTS.length};--i:1">${PARTS.map(([id, name]) => `<button role="radio" data-v="${id}">${tr(name)}</button>`).join('')}</div>
      ${PARTS.map(([id]) => `<div class="stack" data-part="${id}"></div>`).join('')}</div>`;
    input = $('.find input', page);
    input.addEventListener('input', find);
    input.addEventListener('keydown', (e) => e.key === 'Escape' && clear());
    $('.find', page).addEventListener('submit', (e) => {
      e.preventDefault();
      input.blur(); // „Suchen“ auf der Tastatur: Sie macht Platz für die Treffer
    });
    choose('cards');
  }

  function choose(id) {
    part = id;
    $('.browse .seg', page).style.setProperty('--k', PARTS.findIndex(([p]) => p === id));
    $$('[data-v]', page).forEach((b) => b.setAttribute('aria-checked', b.dataset.v === id));
    $$('[data-part]', page).forEach((el) => (el.hidden = el.dataset.part !== id));
    const el = $('[data-part="formulas"]', page);
    if (id === 'formulas' && !el.innerHTML) el.innerHTML = collection();
  }

  /** Treffer zum Suchtext zeigen; ohne Suchtext steht wieder alles da */
  function find() {
    const on = input.value.trim() !== '';
    const box = $('.hits', page);
    $('.wipe', page).hidden = !input.value;
    if (box.hidden === on) page.scrollTop = 0;
    box.hidden = !on;
    $('.browse', page).hidden = on;
    const list = on ? search(input.value) : [];
    const html = list.length
      ? `<h2 class="vh">${tr('Suchergebnisse')}</h2><div class="ku"><ul>${list.map((h) => row(h.id, marked(h.title), h.kind === 'f' ? equation(marked(h.text)) : marked(h.text), h.kind === 'f' ? 'fx' : '')).join('')}</ul></div>`
      : on ? `<div class="empty">${taler('think', 88, { still: true })}<h2>${tr('Nichts gefunden')}</h2><p>${tr('Versuch es mit einem kürzeren Wort, zum Beispiel „Zins“ oder „Rabatt“.')}</p></div>` : '';
    if (html !== shown) box.innerHTML = shown = html;
    $('[role="status"]', page).textContent = !on ? '' : list.length ? count(list.length, 'Treffer', 'Treffer') : tr('Nichts gefunden');
  }
  function clear() {
    input.value = '';
    find();
  }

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
    if (b.matches('.wipe')) {
      clear();
      return input.focus();
    }
    input.blur();
    if (b.dataset.card) {
      // Zweiter Tipp, während die Karte schon aufgeht: nichts tun
      if (!store.screen) showCard(b.dataset.card);
      return;
    }
    if (b.dataset.v) {
      if (b.dataset.v === part) return;
      choose(b.dataset.v);
      return play($(`[data-part="${part}"]`, page), 'fadein', 250);
    }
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
  // Beim Scrollen verschwindet die Tastatur und gibt die Treffer frei
  page.addEventListener('touchmove', (e) => e.target !== input && input.blur(), { passive: true });

  /** Der Lernstand hat sich geändert: Nur die Lernkarten hängen davon ab, Suchfeld und Treffer bleiben stehen */
  function render() {
    if (!input) build();
    const S = store.S;
    const weak = weaknesses(S, 2);
    $('[data-part="cards"]', page).innerHTML = `${weak.length ? `${section(tr('Nochmal ansehen'))}
      <div class="ku e" style="--i:2"><ul>${weak.map((w) => row(w.id, esc(tr(w.title)), tr(`zuletzt ${wholePercent(w.acc)}\u00a0% richtig`))).join('')}</ul></div>${section(tr('Alle Einheiten'))}` : ''}
      ${UNITS.map((u, ui) => {
        const on = open.has(ui);
        return `<div ${unitAttr(ui, `ku e${on ? ' open' : ''}`, `--i:${ui + 2}`)} data-u="${ui}"><h2><button class="foldhead" aria-expanded="${on}"><span class="nr">${ui + 1}</span><span>${esc(tr(u.title))}</span>${unitDone(S, ui) ? icon('done', 'ok') + '<span class="vh">' + tr('geschafft') + '</span>' : ''}${icon('down', 'down')}</button></h2>
          <div class="fold"${on ? '' : ' inert'}><ul>${u.skills.map((s) => row(s.id, esc(tr(s.title)), esc(tr(s.desc)))).join('')}</ul></div></div>`;
      }).join('')}`;
  }
  return {
    render,
    /** Nach dem Öffnen: gewünschte Einheit aufklappen und an den Anfang holen */
    opened() {
      if (wanted === null) return;
      const ui = wanted;
      wanted = null;
      clear();
      choose('cards');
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
