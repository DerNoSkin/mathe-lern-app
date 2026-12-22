// Training: Tagestraining, Blitzrunde, Probeprüfung, Fehler wiederholen, einzelne Themen üben
import { UNITS, SKILLS } from '../curriculum/index.js';
import { store, startDaily, startBlitz, startExam, startMistakes, practice, selectTab } from '../store.js';
import { EXAM_TOPICS } from '../lesson.js';
import * as St from '../state.js';
import { weaknesses } from '../stats.js';
import { meter, section, unitAttr, UNIT_VARS } from '../ui.js';
import { icon, badge, taler } from '../icons.js';
import { esc, wholePercent } from '../util.js';

const card = (a, ic, title, text, tag, style, i) =>
  `<button class="tcard e" data-a="${a}" style="${style};--i:${i}"><span class="o">${icon(ic)}</span><span><b>${title}</b><span>${text}</span></span><em>${tag}</em></button>`;

function row(id) {
  const s = SKILLS[id];
  const acc = St.currentAcc(store.S.skills[id]);
  const p = acc === null || acc === undefined ? null : wholePercent(acc);
  return `<button data-skill="${id}" ${unitAttr(s.unit, 'skillrow press')} aria-label="${esc(s.title)}, ${p === null ? 'noch keine Antworten' : `zuletzt ${p} Prozent richtig`}. Zum Üben antippen">${badge(s, 40)}<span>${esc(s.title)}${meter(acc ?? 0, 'thin', '--c:var(--ui)')}</span><b>${p === null ? '–' : `${p}\u00a0%`}</b></button>`;
}

export function trainView(page) {
  page.addEventListener('click', (e) => {
    const b = e.target.closest('button');
    if (!b) return;
    if (b.dataset.skill) return practice(b.dataset.skill);
    ({ daily: startDaily, blitz: startBlitz, exam: startExam, mistakes: startMistakes, learn: () => selectTab('learn') })[b.dataset.a]?.();
  });
  return {
    render() {
      const S = store.S;
      const ids = St.startedSkills(S);
      if (!ids.length) {
        page.innerHTML = `<h1 class="e">Training</h1><div class="empty e" style="--i:1">${taler('think', 120)}<h2>Noch nichts zu trainieren</h2><p>Schließe deine erste Lektion ab – dann kannst du hier gemischt wiederholen und dich in der Blitzrunde messen.</p><button class="btn" data-a="learn">Zur ersten Lektion</button></div>`;
        return;
      }
      const open = St.openMistakes(S);
      const weak = weaknesses(S, 3);
      page.innerHTML = `<h1 class="e">Training</h1><p class="lead e">Wiederhole, was du gelernt hast – so bleibt dein Kopfkapital frisch.</p>
        ${card('daily', 'target', 'Tagestraining', '10 gemischte Aufgaben. Was dir schwerfällt, kommt öfter dran.', '+10 XP', '--c:var(--pri);--e:var(--pri2)', 1)}
        ${card('blitz', 'bolt', 'Blitzrunde', '60 Sekunden – so viele Aufgaben wie möglich.', S.blitzBest > 0 ? `Rekord ${S.blitzBest}` : 'Neu', '--c:var(--gold);--e:var(--gold2);color:#3d2a00', 2)}
        ${ids.length >= EXAM_TOPICS ? card('exam', 'grad', 'Probeprüfung', '20 Aufgaben aus allem, was du gelernt hast. Die Note kommt am Ende.', S.examBest > 0 ? `Rekord ${S.examBest}` : 'Neu', `${UNIT_VARS[1]};--c:var(--u);--e:var(--ue)`, 3) : ''}
        ${open ? card('mistakes', 'undo', 'Fehler wiederholen', 'Neue Aufgaben genau von der Art, die zuletzt falsch war.', `${open} offen`, `${UNIT_VARS[3]};--c:var(--u);--e:var(--ue)`, 4) : ''}
        ${weak.length ? `<div class="weak e" style="--i:5"><h2>${icon('warn')}Hier lohnt sich Übung</h2>${weak.map((w) => row(w.id)).join('')}</div>` : ''}
        ${section('Gezielt üben', 'zuletzt richtig')}
        ${UNITS.map((u, ui) => {
          const list = u.skills.filter((s) => ids.includes(s.id));
          return list.length ? `<p class="uh e" style="--i:6">Einheit ${ui + 1} · ${esc(u.title)}</p>${list.map((s) => row(s.id).replace('class="u skillrow', 'class="u e skillrow')).join('')}` : '';
        }).join('')}`;
    },
  };
}
