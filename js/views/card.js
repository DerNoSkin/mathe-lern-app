// Lernkarte einer Fertigkeit: Erklärung, Formeln, Beispiele, Tipps, Tabellen
import { UNITS, SKILLS } from '../curriculum/index.js';
import { store, cardGo, closeCard, practice } from '../store.js';
import { $, h, unitAttr, xpTag } from '../ui.js';
import { icon, badge } from '../icons.js';
import { skillLv } from '../state.js';
import { esc, rich } from '../util.js';
import { tr, spoken } from '../i18n.js';

/** Formel an =, ≈ oder → teilen, falls sie nicht in eine Zeile passt */
function formula(t) {
  const m = t.match(/^(.*?)\s*([=≈→])\s*(.*)$/);
  return `<div class="formula" role="img" aria-label="${esc(tr('Formel: %a', spoken(t)))}"${m ? ` data-l="${esc(m[1])} ${m[2]}" data-r="${esc(m[3])}"` : ''}><span>${rich(t)}</span></div>`;
}

const block = (b) => {
  if (b.p) return `<p>${rich(tr(b.p))}</p>`;
  if (b.f) return formula(tr(b.f));
  if (b.ex) return `<div class="example"><small>${tr('BEISPIEL')}</small><h2>${rich(tr(b.ex))}</h2><ol>${b.steps.map((s, i) => `<li><b>${i + 1}</b><span>${rich(tr(s))}</span></li>`).join('')}</ol></div>`;
  if (b.tip) return `<div class="tip">${icon('bulb')}<p>${rich(tr(b.tip))}</p></div>`;
  if (b.table) return `<div class="table"><table>${b.table.map((r) => `<tr>${r.map((c) => `<td>${rich(tr(c))}</td>`).join('')}</tr>`).join('')}</table></div>`;
  return '';
};

export function cardView({ id, intro }) {
  const s = SKILLS[id];
  const started = skillLv(store.S, id) >= 1;
  const el = h(`<div ${unitAttr(s.unit, 'screen first')}>
    <div class="cardhead"><button class="xbtn press" data-a="close" aria-label="${tr('Schließen')}">${icon(intro ? 'x' : 'left')}</button>${intro ? tr('Neue Fertigkeit') : tr('Lernkarte')}</div>
    <div class="scroll"><div class="lcard">
      <header class="e">${badge(s, 72)}<div><small>${tr(`Einheit ${s.unit + 1} · %a`, esc(tr(UNITS[s.unit].title)))}</small><h1 tabindex="-1">${esc(tr(s.title))}</h1><p>${esc(tr(s.desc))}</p></div></header>
      ${s.card.map((b, i) => block(b).replace(/^<(\w+)/, `<$1 style="--i:${i + 1}"`).replace(/^(<\w+ style="[^"]*")( class="([^"]*)")?/, (_, a, __, c) => `${a} class="e${c ? ' ' + c : ''}"`)).join('')}
    </div></div>
    <div class="cardfoot">${intro
      ? '<button class="btn unit" data-a="go">' + tr('Los geht’s') + '</button>'
      : started
        ? `<button class="btn unit" data-a="practice">${icon('dumbbell')}${tr('Jetzt üben')}${xpTag(10)}</button>`
        : '<button class="ghost soft" data-a="close">' + tr('Schließen') + '</button>'}</div>
  </div>`);
  let acted = false;
  const act = (a) => {
    if (acted) return;
    acted = true;
    if (a === 'go') cardGo();
    else if (a === 'practice') practice(id);
    else closeCard();
    if (store.screen?.name === 'card') acted = false;
  };
  el.addEventListener('click', (e) => {
    const b = e.target.closest('[data-a]');
    if (b) act(b.dataset.a);
  });
  const onKey = (e) => e.key === 'Escape' && act('close');
  document.addEventListener('keydown', onKey);
  return {
    el,
    start() {
      $('h1', el).focus({ preventScroll: true });
      for (const f of el.querySelectorAll('.formula')) {
        const span = $('span', f);
        if (f.dataset.l && span.offsetWidth > f.clientWidth - 24) {
          f.classList.add('two');
          f.innerHTML = `<span>${rich(f.dataset.l)}</span><span>${rich(f.dataset.r)}</span>`;
        } else if (span.offsetWidth > f.clientWidth - 24) span.style.whiteSpace = 'normal';
      }
    },
    stop: () => document.removeEventListener('keydown', onKey),
  };
}
