// Einstieg: Begrüßung, Tagesziel, Startpunkt
import { UNITS } from '../curriculum/index.js';
import { finishOnboarding, restore, changeLang } from '../store.js';
import { $, $$, h, after, ask, sheet, reduced, setMeter, unitAttr, toast } from '../ui.js';
import { icon, taler } from '../icons.js';
import { haptic } from '../sound.js';
import { esc } from '../util.js';
import { syncSheet } from './sync.js';
import { tr, T, lang, LANGS } from '../i18n.js';

export const GOALS = [
  [10, T('Locker'), T('etwa 3 Minuten am Tag')],
  [20, T('Normal'), T('etwa 5 Minuten am Tag')],
  [30, T('Ernsthaft'), T('etwa 10 Minuten am Tag')],
  [50, T('Intensiv'), T('etwa 15 Minuten am Tag')],
];
const DECO = [['%', 8, 16, 34], ['€', 84, 12, 30], ['+', 14, 70, 26], ['÷', 86, 62, 30], ['×', 70, 84, 22], ['=', 24, 40, 20], ['‰', 76, 34, 20]];
const STEP = { goal: 0.33, level: 0.66, pick: 0.85 };
const BACK = { goal: 'hello', level: 'goal', pick: 'level' };
const feature = (ic, text) => `<li><span class="o">${icon(ic)}</span>${text}</li>`;
const say = (text, mood) => `<div class="talk">${taler(mood, 84)}<p tabindex="-1">${text}</p></div>`;

/** Sicherungscode einspielen; Fehler als Hinweisfenster. true: übernommen */
export async function useCode(code) {
  try {
    restore(code);
  } catch (e) {
    await ask({ title: tr('Das hat nicht geklappt'), text: tr(e.message), cancel: '' });
    return false;
  }
  haptic.success();
  toast(tr('Fortschritt übernommen'));
  return true;
}

export function codeSheet() {
  const dlg = sheet(
    `<div class="sheettitle"><h2>${tr('Sicherungscode')}</h2><button class="closex press" data-a="close" aria-label="${tr('Schließen')}">${icon('x')}</button></div>
     <p style="color:var(--ink2)">${tr('Füge deinen Code ein – er beginnt mit „KK1:“.')}</p>
     <textarea aria-label="${tr('Sicherungscode')}" placeholder="KK1:…" autocapitalize="off" autocorrect="off" spellcheck="false"></textarea>
     <button class="btn" data-a="use" disabled>${tr('Fortschritt übernehmen')}</button>`,
    {
      label: tr('Sicherungscode'),
      async onClick(a, d) {
        if (a === 'use' && (await useCode($('textarea', d).value))) d.shut();
      },
    },
  );
  $('textarea', dlg).addEventListener('input', (e) => ($('[data-a=use]', dlg).disabled = !e.target.value.trim()));
}

export function onboardingView() {
  let goal = 20;
  let step = 'hello';
  let turned = 0;
  const el = h(`<div class="screen" style="padding-bottom:var(--bottom)"><div class="ostage"></div></div>`);
  const stage = $('.ostage', el);
  const pages = {
    hello: () => `<div class="seg langs" role="radiogroup" aria-label="${tr('Sprache')}" style="--n:${LANGS.length};--k:${LANGS.findIndex((l) => l.id === lang)}">${LANGS.map((l) => `<button role="radio" data-lang="${l.id}" lang="${l.id}" aria-checked="${l.id === lang}">${l.name}</button>`).join('')}</div>
      <div class="hero">${DECO.map(([g, x, y, s]) => `<span class="deco" style="left:${x}%;top:${y}%;font-size:${s}px" aria-hidden="true">${g}</span>`).join('')}${taler('cheer', 190)}</div>
      <div class="hello"><h1 tabindex="-1">Kopfkapital</h1><h2>${tr('Kopfrechnen für Bankkaufleute – in fünf Minuten am Tag.')}</h2>
      <ul>${feature('map', tr('Vom Einmaleins bis zu Zinsen, Devisen und Krediten'))}${feature('flame', tr('Tagesziel und Lernserie halten dich am Ball'))}${feature('phone', tr('Dein Fortschritt wird automatisch gespeichert'))}</ul></div>
      <div><button class="btn" data-go="goal">${tr('Los geht’s')}</button><button class="link press" data-a="have">${tr('Ich habe schon einen Lernstand')}</button></div>`,
    goal: () => `<div class="scroll">${say(tr('Wie viel möchtest du täglich üben?'), 'happy')}<div role="radiogroup" class="stack" aria-label="${tr('Tagesziel')}">${GOALS.map(
      ([n, t, d]) => `<button class="choice press" role="radio" aria-checked="${n === goal}" data-goal="${n}"><span><b>${tr(t)}</b>${tr(d)}</span><em>${n} XP</em></button>`,
    ).join('')}</div></div><div class="dockbtn"><button class="btn" data-go="level">${tr('Weiter')}</button></div>`,
    level: () => `<div class="scroll">${say(tr('Wo möchtest du einsteigen?'), 'think')}
      <button class="choice press" data-start="0"><span class="o">${icon('flag')}</span><span><b>${tr('Ganz von vorne')}</b>${tr('Mit den Grundlagen: plus, minus, mal, geteilt')}</span></button>
      <button class="choice press" data-go="pick"><span class="o g">${icon('bolt')}</span><span><b>${tr('Ich habe Vorkenntnisse')}</b>${tr('Mit einem kurzen Einstufungstest weiter vorne einsteigen')}</span></button></div>`,
    pick: () => `<div class="scroll">${say(tr('Wohin möchtest du springen? Im Test prüfen wir alles davor.'), 'happy')}${UNITS.map((u, i) =>
      i ? `<button class="choice press" data-start="${i}"><span ${unitAttr(i, 'nr')}>${i + 1}</span><span><b>${esc(tr(u.title))}</b>${esc(tr(u.desc))}</span></button>` : '',
    ).join('')}</div>`,
  };
  const head = h(`<div class="ohead" hidden><button class="xbtn press" data-a="back" aria-label="${tr('Zurück')}">${icon('left')}</button><div class="meter thick"><i style="--w:0px"></i></div></div>`);
  el.prepend(head);

  function go(to, back = false) {
    const old = stage.lastElementChild;
    step = to;
    turned = performance.now();
    head.hidden = to === 'hello';
    if (STEP[to]) setMeter($('.meter', head), STEP[to]);
    const page = h(`<div class="ostep" data-step="${to}">${pages[to]()}</div>`);
    stage.append(page);
    if (!old) return;
    old.setAttribute('inert', '');
    if (reduced()) old.remove();
    else {
      old.classList.add(back ? 'qback' : 'qout');
      page.classList.add(back ? 'qfront' : 'qin');
      after(600, () => {
        old.remove();
        page.classList.remove('qin', 'qfront');
      });
    }
    $('[tabindex="-1"]', page)?.focus({ preventScroll: true });
  }

  el.addEventListener('click', (e) => {
    const b = e.target.closest('button');
    if (!b) return;
    const d = b.dataset;
    if (d.lang) {
      if (d.lang === lang) return;
      haptic.selection();
      changeLang(d.lang);
    } else if (d.goal) {
      goal = Number(d.goal);
      haptic.selection();
      $$('[data-goal]', el).forEach((x) => x.setAttribute('aria-checked', x === b));
    } else if (d.a === 'back') go(BACK[step], true);
    else if (d.a === 'have') {
      sheet(
        `<div class="sheettitle"><h2>${tr('Lernstand übernehmen')}</h2><button class="closex press" data-a="close" aria-label="${tr('Schließen')}">${icon('x')}</button></div>
         <button class="btn" data-a="sync">${icon('sync')}${tr('Mit der iPhone-App abgleichen')}</button>
         <button class="ghost" data-a="code">${icon('paste')}${tr('Sicherungscode einfügen')}</button>`,
        {
          label: tr('Lernstand übernehmen'),
          onClick(a, dlg) {
            dlg.shut();
            after(280, a === 'sync' ? syncSheet : codeSheet);
          },
        },
      );
    } else if (performance.now() - turned < (reduced() ? 0 : 350)) {
      // Doppeltipp: Der zweite trifft sonst schon die nächste Seite
    } else if (d.go) go(d.go);
    else if (d.start) finishOnboarding(goal, Number(d.start) || null);
  });
  go('hello');
  return { el, start() {}, stop() {} };
}
