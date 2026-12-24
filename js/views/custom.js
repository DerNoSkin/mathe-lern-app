// Blatt „Eigenes Training“: Länge, Schwierigkeit und Themen wählen
import { UNITS, SKILLS } from '../curriculum/index.js';
import { store, startCustom } from '../store.js';
import { COUNTS, MODES, readChoice, firstChoice, makeChoice, presets, choiceXP } from '../custom.js';
import * as St from '../state.js';
import { $, $$, sheet, setFold, unitAttr } from '../ui.js';
import { icon } from '../icons.js';
import { haptic } from '../sound.js';
import { esc } from '../util.js';

/** Angefangene Auswahl: bleibt erhalten, wenn das Blatt ohne Start zugeht */
let draft = null;

const seg = (a, label, list) =>
  `<div class="seg" role="radiogroup" aria-label="${label}" data-seg="${a}" style="--n:${list.length}">${list.map(([v, t]) => `<button role="radio" data-a="${a}" data-v="${v}">${t}</button>`).join('')}</div>`;
const box = (a, v, text) => `<button class="pickrow" role="checkbox" data-a="${a}" data-v="${v}"><i class="tick">${icon('check')}${icon('minus')}</i><span>${text}</span></button>`;

export function customSheet() {
  const S = store.S;
  const started = St.startedSkills(S);
  const quick = presets(S);
  const units = UNITS.map((u, ui) => ({ ui, title: u.title, ids: u.skills.map((s) => s.id).filter((id) => started.includes(id)) })).filter((u) => u.ids.length);
  let { skills, count, mode } = readChoice(draft, S) ?? readChoice(store.custom, S) ?? firstChoice(S);
  const on = new Set(skills);
  const has = (ids) => ids.filter((id) => on.has(id)).length;
  const same = (ids) => ids.length === on.size && has(ids) === ids.length;

  const dlg = sheet(
    `<div class="sheettitle"><h2>Eigenes Training</h2><button class="closex press" data-a="close" aria-label="Schließen">${icon('x')}</button></div>
     <div class="pickline"><b>Aufgaben</b>${seg('count', 'Aufgaben', COUNTS.map((n) => [n, n]))}</div>
     <div class="pickmode"><b>Schwierigkeit</b>${seg('mode', 'Schwierigkeit', MODES.map((m) => [m.id, m.title]))}<p class="small"></p></div>
     <div class="sec"><h2>Themen</h2><span aria-live="polite"></span></div>
     ${started.length > 1 ? `<div class="chips">${quick.map((p) => `<button class="press" data-a="quick" data-v="${p.id}">${p.title}</button>`).join('')}</div>` : ''}
     ${units
       .map(
         ({ ui, title, ids }) => `<div ${unitAttr(ui, 'ku picks')}><div>${box('unit', ui, `${esc(title)}<small></small>`)}<button class="more" data-a="fold" aria-expanded="false" aria-label="${esc(title)}: einzelne Themen">${icon('down', 'down')}</button></div>
       <div class="fold" inert><ul>${ids.map((id) => `<li>${box('skill', id, esc(SKILLS[id].title))}</li>`).join('')}</ul></div></div>`,
       )
       .join('')}
     ${started.length < Object.keys(SKILLS).length ? '<p class="small">Weitere Themen kommen dazu, sobald du sie im Lernpfad begonnen hast.</p>' : ''}
     <div class="pickfoot"><button class="btn" data-a="start"></button></div>`,
    {
      label: 'Eigenes Training',
      onClick(a, dlg, b) {
        const { v } = b.dataset;
        if (a === 'start') {
          draft = null;
          dlg.shut();
          return startCustom(makeChoice(S, on, count, mode));
        }
        if (a === 'fold') return setFold(b.closest('.ku'), b.getAttribute('aria-expanded') === 'false', dlg.firstElementChild, 100);
        haptic.selection();
        if (a === 'count') count = Number(v);
        else if (a === 'mode') mode = v;
        else {
          const ids = a === 'skill' ? [v] : a === 'unit' ? units.find((u) => u.ui === Number(v)).ids : quick.find((p) => p.id === v).skills;
          // Ist alles davon gewählt, nimmt der Tipp es wieder heraus; eine Schnellauswahl ersetzt, was vorher gewählt war
          const off = a === 'quick' ? same(ids) : has(ids) === ids.length;
          if (a === 'quick') on.clear();
          for (const id of ids) off ? on.delete(id) : on.add(id);
        }
        draft = makeChoice(S, on, count, mode);
        paint();
      },
    },
  );

  function paint() {
    const check = (b, n, all) => b.setAttribute('aria-checked', n === 0 ? 'false' : n === all ? 'true' : 'mixed');
    for (const [name, value, list] of [['count', count, COUNTS], ['mode', mode, MODES.map((m) => m.id)]]) {
      const el = $(`[data-seg="${name}"]`, dlg);
      el.style.setProperty('--k', list.indexOf(value));
      $$('button', el).forEach((b, i) => b.setAttribute('aria-checked', list[i] === value));
    }
    const xp = choiceXP(S, { skills: [...on], count, mode });
    $('.pickmode p', dlg).textContent = MODES.find((m) => m.id === mode).hint + (xp < count ? ' Dafür gibt es die halben XP.' : '');
    $('.sec span', dlg).textContent = `${on.size} gewählt`;
    $$('.chips button', dlg).forEach((b, i) => b.setAttribute('aria-pressed', same(quick[i].skills)));
    $$('.picks', dlg).forEach((el, i) => {
      const { ids } = units[i];
      const n = has(ids);
      check($('[data-a=unit]', el), n, ids.length);
      $('small', el).textContent = n && n < ids.length ? `${n} von ${ids.length} Themen` : ids.length === 1 ? '1 Thema' : `${ids.length} Themen`;
      $$('[data-a=skill]', el).forEach((b) => check(b, on.has(b.dataset.v) ? 1 : 0, 1));
    });
    const go = $('[data-a=start]', dlg);
    go.disabled = !on.size;
    go.innerHTML = on.size ? `${count} Aufgaben starten<span class="xp">+${xp} XP</span>` : 'Wähle mindestens ein Thema';
  }
  paint();
}
