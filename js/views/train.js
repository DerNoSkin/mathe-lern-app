// Training: oben, was sich heute lohnt (Tagestraining, offene Fehler, Schwächen), klein daneben Blitzrunde und Probeprüfung,
// darunter selbst gewählt: eigenes Training und einzelne Themen
import { UNITS, SKILLS } from '../curriculum/index.js';
import { store, startDaily, startBlitz, startExam, startMistakes, startCustom, practice, selectTab } from '../store.js';
import { EXAM_TOPICS } from '../lesson.js';
import { MODES, readChoice, choiceName, choiceXP } from '../custom.js';
import * as St from '../state.js';
import { weaknesses } from '../stats.js';
import { meter, section, unitAttr, setFold, UNIT_VARS } from '../ui.js';
import { icon, badge, taler } from '../icons.js';
import { esc, wholePercent } from '../util.js';
import { customSheet } from './custom.js';
import { tr } from '../i18n.js';

const card = (a, ic, title, text, tag, style, i, cls = '') =>
  `<button class="tcard e ${cls}" data-a="${a}" style="${style};--i:${i}"><span class="o">${icon(ic)}</span><span><b>${title}</b><span>${text}</span></span><em>${tag}</em></button>`;
const percent = (p) => (p === null ? '–' : tr(`${p}\u00a0%`));

/** Zeile eines Themens: Antippen übt es. slim: ohne Balken */
function row(id, slim = false) {
  const s = SKILLS[id];
  const acc = St.currentAcc(store.S.skills[id]);
  const p = acc === null ? null : wholePercent(acc);
  return `<button data-skill="${id}" ${unitAttr(s.unit, slim ? 'skillrow press' : 'press')} aria-label="${esc(p === null ? tr('%a, noch keine Antworten. Zum Üben antippen', tr(s.title)) : tr(`%a, zuletzt ${p} Prozent richtig. Zum Üben antippen`, tr(s.title)))}">${badge(s, slim ? 32 : 40)}<span>${esc(tr(s.title))}${slim ? '' : meter(acc ?? 0, 'thin', '--c:var(--ui)')}</span><b>${percent(p)}</b></button>`;
}

/** Eigenes Training: mit gemerkter Auswahl genügt ein Tipp */
function own(S) {
  const c = readChoice(store.custom, S);
  const text = c
    ? `<span class="what">${esc(choiceName(S, c))}</span><small>${tr(`${c.count} Aufgaben`)} · ${tr(MODES.find((m) => m.id === c.mode).title).toLowerCase()}</small>`
    : '<span>' + tr('Themen, Länge und Schwierigkeit bestimmst du.') + '</span>';
  return `<div class="card own e" style="--i:5"><button class="press" data-a="choose"><span class="o">${icon('sliders')}</span><span><b>${tr('Eigenes Training')}</b>${text}</span>${c ? '<em>' + tr('Ändern') + '</em>' : icon('right')}</button>
    ${c ? `<button class="ghost" data-a="again">${tr('Nochmal starten')}<span class="xp">+${choiceXP(S, c)} XP</span></button>` : ''}</div>`;
}

export function trainView(page) {
  /** Aufgeklappte Einheiten unter „Gezielt üben“; bis zum ersten Antippen (picked) entscheidet, wie viele es sind */
  let open = new Set();
  let picked = false;
  page.addEventListener('click', (e) => {
    const b = e.target.closest('button');
    if (!b) return;
    if (b.dataset.skill) return practice(b.dataset.skill);
    if (b.dataset.fold) {
      const ui = Number(b.dataset.fold);
      picked = true;
      open.has(ui) ? open.delete(ui) : open.add(ui);
      return setFold(b.parentNode, open.has(ui), page, 110);
    }
    ({
      daily: startDaily, blitz: startBlitz, exam: startExam, mistakes: startMistakes, learn: () => selectTab('learn'),
      choose: customSheet, again: () => startCustom(readChoice(store.custom, store.S)),
    })[b.dataset.a]?.();
  });
  return {
    render() {
      const S = store.S;
      const ids = St.startedSkills(S);
      if (!ids.length) {
        picked = false;
        page.innerHTML = `<h1 class="e">${tr('Training')}</h1><div class="empty e" style="--i:1">${taler('think', 120)}<h2>${tr('Noch nichts zu trainieren')}</h2><p>${tr('Schließe deine erste Lektion ab – dann kannst du hier gemischt wiederholen und dich in der Blitzrunde messen.')}</p><button class="btn" data-a="learn">${tr('Zur ersten Lektion')}</button></div>`;
        return;
      }
      const wrong = St.openMistakes(S);
      const weak = weaknesses(S, 3);
      const exam = ids.length >= EXAM_TOPICS;
      const units = UNITS.map((u, ui) => ({ u, ui, list: u.skills.filter((s) => ids.includes(s.id)) })).filter((x) => x.list.length);
      // Bei ein, zwei Einheiten lohnt sich das Zuklappen nicht
      if (!picked) open = new Set(units.length <= 2 ? units.map((x) => x.ui) : []);
      page.innerHTML = `<h1 class="e">${tr('Training')}</h1>
        ${card('daily', 'target', tr('Tagestraining'), tr('10 gemischte Aufgaben. Was dir schwerfällt, kommt öfter dran.'), '+10 XP', '--c:var(--pri);--e:var(--pri2)', 1, 'main')}
        ${wrong ? card('mistakes', 'undo', tr('Fehler wiederholen'), tr('Neue Aufgaben derselben Art'), tr(`${wrong} offen`), `${UNIT_VARS[3]};--c:var(--u);--e:var(--ue)`, 2, 'slim') : ''}
        <div class="duo">
          ${card('blitz', 'bolt', tr('Blitzrunde'), tr('60 Sekunden Tempo'), S.blitzBest > 0 ? tr(`Rekord ${S.blitzBest}`) : tr('Neu'), '--c:var(--gold);--e:var(--gold2);color:#3d2a00', 3, exam ? 'half' : 'slim')}
          ${exam ? card('exam', 'grad', tr('Probeprüfung'), tr('20 Aufgaben mit Note'), S.examBest > 0 ? tr(`Rekord ${S.examBest}`) : tr('Neu'), `${UNIT_VARS[1]};--c:var(--u);--e:var(--ue)`, 3, 'half') : ''}
        </div>
        ${weak.length ? `<div class="weak e" style="--i:4"><h2>${icon('warn')}${tr('Hier lohnt sich Übung')}</h2>${weak.map((w) => row(w.id, true)).join('')}</div>` : ''}
        ${own(S)}
        ${section(tr('Gezielt üben'), tr('zuletzt richtig'))}
        ${units
          .map(({ u, ui, list }) => {
            const on = open.has(ui);
            const accs = list.map((s) => St.currentAcc(S.skills[s.id])).filter((x) => x !== null);
            const p = accs.length ? wholePercent(accs.reduce((a, b) => a + b) / accs.length) : null;
            return `<div ${unitAttr(ui, `ku topics e${on ? ' open' : ''}`, '--i:6')}><button class="foldhead" data-fold="${ui}" aria-expanded="${on}"><span class="nr">${ui + 1}</span><span>${esc(tr(u.title))}</span><b>${percent(p)}</b>${icon('down', 'down')}</button>
              <div class="fold"${on ? '' : ' inert'}><ul>${list.map((s) => `<li>${row(s.id)}</li>`).join('')}</ul></div></div>`;
          })
          .join('')}`;
    },
  };
}
