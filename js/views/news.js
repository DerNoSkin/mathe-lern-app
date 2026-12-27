// Was ist neu? Vollbild nach einem Update und aus dem Profil
import { closeNews } from '../store.js';
import { $, h } from '../ui.js';
import { icon, taler } from '../icons.js';
import { esc } from '../util.js';
import { tr, longDate } from '../i18n.js';

const about = (r) => tr('Version %a · %b', r.version, longDate(r.date));

export function newsView({ list }) {
  let i = 0;
  const item = (n) => `<li class="e" style="--i:${++i};--c:var(--${n.tint})"><span class="o">${icon(n.icon)}</span><div><h3>${esc(tr(n.title))}</h3><p>${esc(tr(n.text))}</p></div></li>`;
  const el = h(`<div class="screen first news">
    <div class="scroll">
      <header class="e">${taler('cheer', 116)}<h1 tabindex="-1">${tr('Das ist neu')}</h1><p>${about(list[0])}</p></header>
      ${list.map((r, k) => `${k ? `<h2>${about(r)}</h2>` : ''}<ul>${r.items.map(item).join('')}</ul>`).join('')}
    </div>
    <div class="dockbtn"><button class="btn" data-a="close">${tr('Alles klar')}</button></div>
  </div>`);
  $('[data-a=close]', el).addEventListener('click', closeNews);
  const onKey = (e) => e.key === 'Escape' && closeNews();
  document.addEventListener('keydown', onKey);
  return {
    el,
    start: () => $('h1', el).focus({ preventScroll: true }),
    stop: () => document.removeEventListener('keydown', onKey),
  };
}
