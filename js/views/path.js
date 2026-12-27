// Lernpfad: Einheiten mit Banner, Lektionen im Zickzack, Tresor am Ende jeder Einheit
import { UNITS, SKILLS, NODES, LEVELS } from '../curriculum/index.js';
import { store, startNode, startJump, practice, startReview, showCard, selectTab } from '../store.js';
import * as St from '../state.js';
import { $, $$, after, arc, play, reduced, sheet, unitAttr, UNIT_VARS, xpTag } from '../ui.js';
import { icon, symbol, taler } from '../icons.js';
import { haptic } from '../sound.js';
import { esc } from '../util.js';
import { openUnit } from './know.js';
import { resumeCard } from './resume.js';
import { pins } from './quests.js';
import { tr, longDate } from '../i18n.js';

const OFFS = [0, 1, 1.6, 1, 0, -1, -1.6, -1];
const GAP = 0.04;
const FIRST = UNITS.map((_, ui) => NODES.findIndex((n) => n.unit === ui));

const ring = () => {
  const p = 1 / LEVELS;
  const arcs = (cls, part) => Array.from({ length: LEVELS }, (_, i) => arc(47, 50, part, cls, i * p + GAP / 2)).join('');
  return `<svg class="ring" viewBox="0 0 100 100" aria-hidden="true">${arcs('', p - GAP)}${arcs('on', 0)}</svg>`;
};

/** Was der Pfad zeigt: aktueller Knoten und Stufe je Knoten */
function look(S) {
  const cur = St.currentNode(S);
  return { cur, nodes: NODES.map((n, k) => ({ st: St.nodeDone(S, n) ? 'done' : k === cur ? 'cur' : 'lock', lv: n.type === 'skill' ? St.skillLv(S, n.skill) : 0 })) };
}

export function pathView(page) {
  let shown = null;
  let scrolledTo = -1;

  function build() {
    page.innerHTML =
      UNITS.map((u, ui) => `<section ${unitAttr(ui, `unit${ui % 2 ? ' flip' : ''} e`, `--i:${ui}`)} data-u="${ui}">
        <div class="banner"><div><small></small><h2>${esc(tr(u.title))}</h2><p>${esc(tr(u.desc))}</p></div><button class="guide press" data-guide="${ui}" aria-label="${tr('Lernkarten zu %a', esc(tr(u.title)))}">${icon('book')}</button></div>
        ${ui ? `<button class="jump press" data-jump="${ui}">${icon('bolt')}${tr('Einstufungstest: direkt hierher springen')}</button>` : ''}
        <div class="nodes"><div class="mascot"></div>${NODES.map((n, k) => [n, k])
          .filter(([n]) => n.unit === ui)
          .map(([, k], i) => `<div class="node" data-k="${k}" style="--x:${(OFFS[i % 8] * 46 * (ui % 2 ? -1 : 1)).toFixed(1)}px"><div class="pop"><i class="halo" hidden></i>${ring()}<i class="spark"></i><button data-node="${k}"></button></div><span class="bubble" hidden></span></div>`)
          .join('')}</div></section>`).join('') +
      `<section class="finale e" hidden>${taler('cheer', 120)}<h2>${tr('Alles geschafft!')}</h2><p>${tr('Du hast alle Einheiten gemeistert. Halte dein Kopfkapital im Training frisch.')}</p><button class="btn" data-train>${tr('Zum Training')}</button></section>`;
  }

  /** Nur Geändertes anfassen: Farben, Ringe und Knopf wechseln weich */
  function apply(next) {
    for (const el of $$('.node', page)) {
      const k = Number(el.dataset.k);
      const n = NODES[k];
      const { st, lv } = next.nodes[k];
      const was = shown?.nodes[k];
      if (was && was.st === st && was.lv === lv) continue;
      el.classList.remove('done', 'cur', 'lock');
      el.classList.add(st);
      const review = n.type === 'review';
      const name = review ? tr('Tresor: %a', tr(UNITS[n.unit].title)) : tr(SKILLS[n.skill].title);
      const b = $('button', el);
      b.innerHTML = review ? `<span class="sym" style="font-size:30px">${icon(st === 'lock' ? 'lock' : 'vault')}</span>` : symbol(SKILLS[n.skill], 30);
      b.setAttribute('aria-label', `${name} – ${st === 'done' ? tr('geschafft') : st === 'lock' ? tr('gesperrt') : lv ? tr(`Stufe ${lv} von ${LEVELS}`) : tr('bereit')}`);
      $$('.on', el).forEach((c, i) => {
        const on = st === 'done' || i < lv;
        c.style.strokeDasharray = `${on ? 1 / LEVELS - GAP : 0} 1`;
        c.style.opacity = on ? 1 : 0;
      });
      $('.halo', el).hidden = st !== 'cur';
      const bubble = $('.bubble', el);
      bubble.hidden = st !== 'cur';
      bubble.textContent = lv > 0 ? tr('Weiter') : tr('Start');
    }
    const cu = next.cur < NODES.length ? NODES[next.cur].unit : UNITS.length;
    for (const el of $$('.unit', page)) {
      const ui = Number(el.dataset.u);
      const locked = ui > cu;
      const done = next.nodes.every((n, k) => NODES[k].unit !== ui || n.st === 'done');
      el.classList.toggle('locked', locked);
      $('small', el).textContent = done ? tr(`Einheit ${ui + 1} · geschafft`) : tr(`Einheit ${ui + 1}`);
      const jump = $('.jump', el);
      if (jump) jump.hidden = !locked;
      const mood = done ? 'cheer' : locked ? 'think' : 'happy';
      const m = $('.mascot', el);
      if (m.dataset.mood !== mood) {
        m.dataset.mood = mood;
        m.innerHTML = taler(mood, 104, { still: locked });
      }
    }
    $('.finale', page).hidden = next.cur < NODES.length;
    const old = shown;
    shown = next;
    return old;
  }

  function scrollTo(k, smooth) {
    scrolledTo = k;
    const el = k < NODES.length ? $(`.node[data-k="${k}"]`, page) : $('.finale', page);
    if (!el) return;
    const r = el.getBoundingClientRect();
    const p = page.getBoundingClientRect();
    page.scrollTo({ top: page.scrollTop + r.top - p.top - (p.height - r.height) / 2, behavior: smooth && !reduced() ? 'smooth' : 'instant' });
  }
  const pop = (k) => !reduced() && play($(`.node[data-k="${k}"]`, page), 'pops', 560);

  build();
  const resume = resumeCard(page);
  const updatePins = pins(page);
  page.addEventListener('click', (e) => {
    const b = e.target.closest('button');
    if (!b) return;
    const d = b.dataset;
    if (d.node) {
      haptic.tap();
      nodeSheet(Number(d.node));
    } else if (d.jump) {
      if (Number(d.jump) > St.currentUnit(store.S)) jumpSheet(Number(d.jump));
    } else if (d.guide) openUnit(Number(d.guide));
    else if ('train' in d) selectTab('train');
  });

  return {
    title() {
      const c = (shown ?? look(store.S)).cur;
      return c < NODES.length ? tr(UNITS[NODES[c].unit].title) : tr('Alles geschafft');
    },
    /** Tab geöffnet: beim ersten Mal ohne Bewegung zum aktuellen Knoten */
    open() {
      resume();
      updatePins();
      apply(look(store.S));
      if (scrolledTo !== shown.cur) scrollTo(shown.cur, false);
    },
    home: () => scrollTo(shown.cur, true),
    update() {
      resume();
      updatePins();
      const old = apply(look(store.S));
      if (!old) return;
      if (old.cur === shown.cur && old.nodes.every((n, k) => n.lv === shown.nodes[k].lv && n.st === shown.nodes[k].st)) return;
      const { cur } = shown;
      // Fertiger Knoten ploppt, dann gleitet der Pfad zum neuen, der danach ploppt
      if (cur !== old.cur && shown.nodes[old.cur]?.st === 'done') pop(old.cur);
      const rose = shown.nodes[cur] && (cur !== old.cur || shown.nodes[cur].lv > old.nodes[cur].lv);
      after(reduced() ? 0 : 350, () => scrollTo(cur, true));
      if (rose) after(reduced() ? 0 : 700, () => pop(cur));
    },
  };
}

// ---------- Blätter ----------
function nodeSheet(k) {
  const n = NODES[k];
  const S = store.S;
  const u = UNITS[n.unit];
  const st = look(S).nodes[k].st;
  const vars = UNIT_VARS[n.unit];
  const color = st === 'done' ? 'background:var(--gold);color:var(--onGold);--cut:var(--gold)' : st === 'lock' ? 'background:var(--lock);color:var(--lockInk);--cut:var(--lock)' : 'background:var(--u);color:#fff;--cut:var(--u)';
  const btn = (a, text, xp) => `<button class="btn unit" data-a="${a}">${text}${xpTag(xp)}</button>`;
  const ghost = (a, text) => `<button class="ghost soft" data-a="${a}">${icon('book')}${text}</button>`;
  const hint = (text) => `<div class="hint">${icon('lock')}<p>${text}</p></div>`;
  let body;
  if (n.type === 'review') {
    const day = S.reviews[u.id];
    body = `<div class="sheethead"><span class="o" style="${color}">${icon(st === 'lock' ? 'lock' : 'vault')}</span><div><small>${tr(`Einheit ${n.unit + 1} · %a`, esc(tr(u.title)))}</small><h2>${tr('Tresor: %a', esc(tr(u.title)))}</h2><p>${tr('Gemischte Wiederholung der ganzen Einheit – plus ein paar Aufgaben aus früheren Einheiten.')}</p></div></div>` +
      (st === 'cur'
        ? btn('review', tr('Tresor öffnen'), 15)
        : st === 'done'
          ? `${day ? `<p style="color:var(--ink2)">${tr('Geknackt am %a.', longDate(day))}</p>` : ''}${btn('review', tr('Nochmal wiederholen'), 15)}`
          : hint(tr('Der Tresor öffnet sich, wenn alle Lektionen dieser Einheit geschafft sind.')));
  } else {
    const s = SKILLS[n.skill];
    const lv = St.skillLv(S, n.skill);
    const seen = S.skills[n.skill]?.seen;
    body = `<div class="sheethead"><span class="o" style="${color}">${symbol(s, 27)}</span><div><small>${tr(`Einheit ${n.unit + 1} · %a`, esc(tr(u.title)))}</small><h2>${esc(tr(s.title))}</h2><p>${esc(tr(s.desc))}</p></div></div>
      <div class="pips" style="--c:${st === 'done' ? 'var(--gold)' : 'var(--ui)'}">${Array.from({ length: LEVELS }, (_, i) => `<i class="${i < lv ? 'on' : ''}"></i>`).join('')}<span>${lv >= LEVELS ? tr('Gemeistert') : tr(`Stufe ${lv} von ${LEVELS}`)}</span></div>` +
      (st === 'cur'
        ? seen
          ? btn('start', tr(`Lektion ${lv + 1} starten`), 10) + ghost('card', tr('Lernkarte ansehen'))
          : btn('start', tr('Mit der Lernkarte starten'), 10)
        : st === 'done'
          ? btn('practice', tr('Nochmal üben'), 10) + ghost('card', tr('Lernkarte ansehen'))
          : hint(tr('Schließe zuerst die vorherigen Lektionen ab – oder überspringe Einheiten mit dem Einstufungstest.')) + ghost('card', tr('Lernkarte vorab lesen')));
  }
  sheet(body, {
    vars,
    label: n.type === 'review' ? tr('Tresor: %a', tr(u.title)) : tr(SKILLS[n.skill].title),
    onClick(a, dlg) {
      dlg.shut();
      if (a === 'start') startNode(k);
      else if (a === 'review') startReview(n.unit);
      else if (a === 'practice') practice(n.skill);
      else if (a === 'card') showCard(n.skill);
    },
  });
}

function jumpSheet(target) {
  const from = Math.min(St.currentUnit(store.S), target - 1) + 1;
  const what = from === target ? tr(`Aufgaben aus Einheit ${target}. Mit höchstens 2 Fehlern wird alles davor freigeschaltet.`) : tr(`Aufgaben aus den Einheiten ${from} bis ${target}. Mit höchstens 2 Fehlern wird alles davor freigeschaltet.`);
  sheet(
    `<div class="sheethead"><span class="o" style="background:var(--u);color:#fff">${icon('bolt')}</span><div><small>${tr('Einstufungstest')}</small><h2>${tr('Direkt zu „%a“', esc(tr(UNITS[target].title)))}</h2><p>${what}</p></div></div>
     <button class="btn unit" data-a="go">${tr('Test starten')}${xpTag(20)}</button><button class="ghost soft" data-a="close">${tr('Abbrechen')}</button>`,
    {
      vars: UNIT_VARS[target],
      label: tr('Einstufungstest'),
      onClick(a, dlg) {
        dlg.shut();
        if (a === 'go') startJump(target);
      },
    },
  );
}
