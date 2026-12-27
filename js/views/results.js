// Nach der Lektion: Ergebnis, Serie, Tagesziel, Erfolge
import { UNITS, SKILLS, LEVELS } from '../curriculum/index.js';
import { store, nextFlow } from '../store.js';
import * as St from '../state.js';
import { grade } from '../lesson.js';
import { $, h, arc, countUp, reduced, sheet } from '../ui.js';
import { icon, named, coin, taler } from '../icons.js';
import { sfx, haptic } from '../sound.js';
import { quests, questDays } from '../quests.js';
import { questLabel } from './quests.js';
import { esc, plural, mmss, monday, addDays } from '../util.js';
import { tr, dayName } from '../i18n.js';

const NB = '\u00a0';

export function headline(r, S) {
  const name = tr(SKILLS[r.skill]?.title ?? '');
  const open = St.openMistakes(S);
  switch (r.kind) {
    case 'skill':
      return [tr('Lektion geschafft!'), r.lv >= LEVELS ? tr('„%a“ ist gemeistert – die nächste Lektion ist frei.', name) : tr(`„%a“: Stufe ${r.lv} von ${LEVELS} geschafft.`, name), 'cheer'];
    case 'review':
      return [tr('Tresor geknackt!'), UNITS[r.unit + 1] ? tr(`Einheit ${r.unit + 1} ist abgeschlossen. Weiter geht’s mit „%a“.`, tr(UNITS[r.unit + 1].title)) : tr('Du hast den letzten Tresor geknackt!'), 'cheer'];
    case 'train':
      return [tr('Training beendet!'), tr('Regelmäßiges Wiederholen hält dein Kopfkapital frisch.'), 'cheer'];
    case 'custom': {
      const what = r.topics === 1 ? tr(`${plural(r.slots, 'Aufgabe', 'Aufgaben')} aus einem Thema`) : tr(`${plural(r.slots, 'Aufgabe', 'Aufgaben')} aus ${r.topics} Themen`);
      return [tr('Eigenes Training geschafft!'), r.fixed ? tr(`%a, dabei ${plural(r.fixed, 'offenen Fehler', 'offene Fehler')} erledigt.`, what) : tr('%a. Im Tab „Training“ startest du es mit einem Tipp noch einmal.', what), 'cheer'];
    }
    case 'practice':
      return [tr('Gut geübt!'), tr('„%a“ sitzt immer besser.', name), 'cheer'];
    case 'blitz':
      return [tr('Zeit um!'), r.record ? tr(`Neuer Rekord: ${plural(r.score, 'Punkt', 'Punkte')}!`) : tr(`${plural(r.score, 'Punkt', 'Punkte')} – dein Rekord liegt bei ${r.blitzBest}.`), r.score > 0 ? 'cheer' : 'happy'];
    case 'exam': {
      const g = grade(r.accuracy);
      const best = r.record ? tr('Das ist dein bestes Ergebnis!') : tr(`Dein bestes Ergebnis: ${r.examBest} Punkte.`);
      return g.passed
        ? [tr(`Note ${g.n}: %a!`, tr(g.text)), tr(`${r.accuracy} von 100 Punkten nach dem IHK‑Schlüssel – bestanden. %a`, best), 'cheer']
        : [tr(`Note ${g.n}: %a`, tr(g.text)), tr(`${r.accuracy} von 100 Punkten nach dem IHK‑Schlüssel. Ab 50 ist bestanden – schau dir deine Fehler an und versuch es noch einmal.`), 'think'];
    }
    case 'jump':
      return r.failed
        ? [tr('Knapp daneben'), tr('Mehr als 2 Fehler – kein Problem. Arbeite dich Schritt für Schritt vor oder versuch den Test später noch einmal.'), 'think']
        : [tr('Test bestanden!'), tr('Alles vor „%a“ ist jetzt freigeschaltet.', tr(UNITS[r.target].title)), 'cheer'];
    default:
      if (!open) return [tr('Alle Fehler erledigt!'), r.fixed ? tr(`${plural(r.fixed, 'Aufgabe sitzt', 'Aufgaben sitzen')} jetzt, nichts ist mehr offen.`) : tr('Nichts ist mehr offen.'), 'cheer'];
      if (!r.fixed) return [tr('Fehler wiederholt!'), tr(`${plural(open, 'Aufgabe ist', 'Aufgaben sind')} noch offen. Mit jeder Wiederholung wird es leichter.`), 'happy'];
      return [tr('Fehler wiederholt!'), tr(`${plural(r.fixed, 'Aufgabe sitzt', 'Aufgaben sitzen')} jetzt, ${plural(open, 'ist', 'sind')} noch offen.`), 'cheer'];
  }
}

/** Rahmen: Inhalt oben, Knopf unten. Der Knopf zählt nur einmal und nicht sofort (Doppeltipp auf „Weiter“). */
function frame(content, { button = tr('Weiter'), gold = false, wait = 300, missed = [], start = () => {} } = {}) {
  const el = h(`<div class="screen result first"><div class="scroll">${content}</div><div class="dockbtn">${missed.length ? `<button class="ghost look">${icon('undo')}${tr(`${missed.length} Fehler ansehen`)}</button>` : ''}<button class="btn${gold ? ' gold' : ''}">${button}</button></div></div>`);
  let from = Infinity;
  let used = false;
  $('.btn', el).addEventListener('click', () => {
    if (used || performance.now() < from) return;
    used = true;
    nextFlow();
  });
  $('.look', el)?.addEventListener('click', () => missedSheet(missed));
  return {
    el,
    start() {
      from = performance.now() + (reduced() ? 0 : wait);
      $('h1', el)?.focus({ preventScroll: true });
      start(el);
    },
    stop() {},
  };
}

/** Alle falsch gelösten Aufgaben mit Lösungsweg – in der Blitzrunde und der Probeprüfung sieht man sie sonst nie */
function missedSheet(list) {
  sheet(
    `<div class="sheettitle"><h2>${tr(`${list.length} Fehler zum Nachlesen`)}</h2><button class="closex press" data-a="close" aria-label="${tr('Schließen')}">${icon('x')}</button></div>
     ${list
       .map(
         ({ q, given }) => `<article class="miss"><small>${esc(tr(SKILLS[q.skill].title))} · ${esc(tr(q.label))}</small>
      ${q.story ? `<p>${esc(tr(q.story))}</p>` : ''}<h3>${esc(tr(q.prompt))}</h3>${q.claim ? `<p>${esc(tr(q.claim))}</p>` : ''}
      <p class="no">${icon('x')}<span>${tr('Deine Antwort:')} <b>${esc(tr(given))}</b></span></p>
      <p class="ok">${icon('check')}<span>${tr('Richtig:')} <b>${esc(tr(q.answerText))}</b></span></p>
      ${q.steps?.length ? `<ol>${q.steps.map((s, i) => `<li><b>${i + 1}.</b><span>${esc(tr(s))}</span></li>`).join('')}</ol>` : ''}</article>`,
       )
       .join('')}`,
    { label: tr('Fehler zum Nachlesen') },
  );
}

function result(r) {
  const [title, sub, mood] = headline(r, store.S);
  const second = r.kind === 'blitz' || r.kind === 'exam' ? [tr('Punkte'), r.kind === 'exam' ? r.accuracy : r.score, (n) => `${Math.round(n)}`] : [tr('Treffer'), r.accuracy, (n) => tr(`${Math.round(n)}${NB}%`)];
  const tiles = [
    ['XP', r.xp, (n) => `+${Math.round(n)}`, coin()],
    [...second, ''],
    [tr('Zeit'), r.ms, (n) => mmss(n), ''],
  ];
  return frame(
    `<div class="bounce"><div class="jumping">${taler(mood, 150)}</div></div>
     <h1 class="e" tabindex="-1">${esc(title)}</h1><p class="e">${esc(sub)}</p>
     ${r.perfect ? `<span class="bonus">${icon('star')}${tr('Fehlerfrei: +5 Bonus-XP')}</span>` : ''}
     ${r.tips ? `<p class="e">${tr(`Alles richtig, davon ${plural(r.tips, 'Aufgabe', 'Aufgaben')} mit Tipp. Ohne Tipp gibt es 5 XP mehr.`)}</p>` : ''}
     ${r.quests.length ? `<span class="bonus quest">${icon('done')}${r.quests.length > 1 ? tr(`${r.quests.length} Tagesaufgaben geschafft`) : tr('Tagesaufgabe geschafft: %a', questLabel(r.quests[0]))}</span>` : ''}
     <div class="three">${tiles.map(([l, v, f, ic], i) => `<div class="e${i ? '' : ' g'}" style="--i:${i + 3}" role="img" aria-label="${l}: ${f(v)}"><small aria-hidden="true">${l}</small><b aria-hidden="true">${ic}<span>${f(v)}</span></b></div>`).join('')}</div>
     ${r.perfect ? '<canvas id="confetti" aria-hidden="true"></canvas>' : ''}`,
    {
      wait: r.kind === 'blitz' || r.kind === 'exam' ? 1000 : 300,
      missed: r.missed,
      start(el) {
        const fail = (r.kind === 'jump' && r.failed) || (r.kind === 'exam' && !grade(r.accuracy).passed);
        sfx(fail ? 'tap' : 'done');
        if (!fail) haptic.success();
        el.querySelectorAll('.three b span').forEach((s, i) => countUp(tiles[i][1], (n) => (s.textContent = tiles[i][2](n)), { delay: 350 + 100 * i }));
        if (r.perfect && !reduced()) confetti($('#confetti', el));
      },
    },
  );
}

const COLORS = ['#f5b400', '#1f5cff', '#0e9f6e', '#e5484d', '#ff7a1a', '#8b5cf6', '#38bdf8'];
function confetti(cv) {
  const w = cv.clientWidth;
  const H = cv.clientHeight;
  const dpr = Math.min(2, devicePixelRatio || 1);
  cv.width = w * dpr;
  cv.height = H * dpr;
  const c = cv.getContext('2d');
  const R = (a, b) => a + Math.random() * (b - a);
  const bits = Array.from({ length: 40 }, (_, i) => ({ vx: R(80, 600) * (Math.random() < 0.5 ? -1 : 1), vy: R(-940, -380), s: R(7, 12), a: R(0, 6.3), va: R(-8, 8), c: COLORS[i % COLORS.length], round: i % 3 === 0 }));
  const t0 = performance.now() + 350;
  const tick = (now) => {
    const t = (now - t0) / 1000;
    if (t > 2 || !cv.isConnected) return cv.remove();
    requestAnimationFrame(tick);
    if (t < 0) return;
    c.setTransform(dpr, 0, 0, dpr, 0, 0);
    c.clearRect(0, 0, w, H);
    c.globalAlpha = Math.min(1, (2 - t) / 0.5);
    const drag = (1 - Math.exp(-2 * t)) / 2;
    for (const b of bits) {
      c.save();
      c.translate(w / 2 + b.vx * drag, H * 0.2 + b.vy * drag + 260 * t * t);
      c.rotate(b.a + b.va * t);
      c.fillStyle = b.c;
      if (b.round) {
        c.beginPath();
        c.arc(0, 0, b.s / 2, 0, 7);
        c.fill();
      } else c.fillRect(-b.s / 2, -b.s * 0.3, b.s, b.s * 0.6);
      c.restore();
    }
  };
  requestAnimationFrame(tick);
}

function streak(r) {
  const S = store.S;
  const info = St.streakInfo(S, r.today);
  const st = info.run;
  const kept = info.saved.includes(addDays(r.today, -1));
  const text = info.earned
    ? tr('Du hast dir einen Serienschutz verdient: Verpasst du einmal einen Tag, bleibt deine Serie trotzdem bestehen.')
    : kept
      ? tr('Schön, dass du wieder da bist! Dein Serienschutz hat deine Serie gerettet.')
      : st === 1
        ? tr('Lerne morgen wieder, damit deine Serie wächst.')
        : tr('Stark! Komm morgen wieder, um deine Serie zu verlängern.');
  const mo = monday(r.today);
  const days = Array.from({ length: 7 }, (_, i) => addDays(mo, i));
  const flame = icon('flame').replace('<svg', '<svg style="color:url(#fg)"');
  return frame(
    `<div class="fire"><svg viewBox="0 0 24 24" aria-hidden="true"><defs><linearGradient id="fg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffb340"/><stop offset="1" stop-color="#ff7a1a"/></linearGradient></defs><g class="fl">${flame.replace(/^<svg[^>]*>|<\/svg>$/g, '').replace('currentColor', 'url(#fg)')}</g></svg><b class="num"><span>${st}</span></b></div>
     <h1 class="e" tabindex="-1">${st === 1 ? tr('Serie gestartet!') : tr(`${st} Tage in Folge!`)}</h1>
     <p class="e">${text}</p>
     <ol class="week e" style="--i:3">${days
       .map((d) => {
         const on = !!S.days[d] && St.dayActive(S.days[d]);
         const safe = !on && info.saved.includes(d);
         return `<li class="${on ? 'on' : safe ? 'safe' : ''}${d === r.today ? ' td' : ''}" aria-label="${dayName(d)}: ${on ? tr('gelernt') : safe ? tr('Serienschutz') : tr('nicht gelernt')}">${dayName(d)}<i>${on ? icon('check') : safe ? icon('shield') : ''}</i></li>`;
       })
       .join('')}</ol>`,
    {
      start(el) {
        sfx('combo');
        haptic.success();
        const b = $('.fire b', el);
        if (reduced() || st < 2) return;
        // Die Zahl rollt vom gestrigen auf den heutigen Stand
        b.innerHTML = `<span class="roll"><span>${st - 1}</span><span>${st}</span></span>`;
      },
    },
  );
}

const burst = (r, delay) => `<div class="burst" style="--rr:${r}px;--bd:${delay}s" aria-hidden="true">${Array.from({ length: 10 }, (_, i) => `<i style="--a:${i * 36}deg"></i>`).join('')}</div>`;

function goal(r) {
  const x = St.todayXP(store.S, r.today);
  const g = store.S.settings.goal;
  return frame(
    `<div class="goalbig"><svg class="rg" viewBox="0 0 190 190" aria-hidden="true"><circle cx="95" cy="95" r="88"/>${arc(88, 95, 1, 'v')}</svg><div class="jumping">${taler('cheer', 112)}</div>${burst(88, 0.95)}</div>
     <h1 class="e" tabindex="-1">${tr('Tagesziel erreicht!')}</h1>
     <p class="e">${tr(`Du hast heute ${x} XP gesammelt. So wächst dein Kopfkapital Tag für Tag.`)}</p>
     <span class="coins e" style="--i:3">${coin()}${x} / ${g} XP</span>`,
    {
      gold: true,
      start() {
        sfx('goal');
        haptic.success();
      },
    },
  );
}

/** Alle drei Tagesaufgaben geschafft: Der Ring schließt sich in drei Teilen, einer je Aufgabe */
function questsDone(r) {
  const n = questDays(store.S);
  const part = 1 / 3 - 0.05;
  return frame(
    `<div class="goalbig trio"><svg class="rg" viewBox="0 0 190 190" aria-hidden="true">${[0, 1, 2].map((i) => arc(88, 95, part, '', i / 3 + 0.025) + arc(88, 95, part, 'v', i / 3 + 0.025)).join('')}</svg><div class="jumping">${taler('cheer', 112)}</div>${burst(88, 1.1)}</div>
     <h1 class="e" tabindex="-1">${tr('Alles erledigt!')}</h1>
     <p class="e">${n > 1 ? tr(`Alle drei Tagesaufgaben an einem Tag, schon zum ${n}. Mal!`) : tr('Alle drei Tagesaufgaben an einem Tag!')}</p>
     <ul class="ticks e" style="--i:3">${quests(store.S, r.today).map((q) => `<li>${icon('done')}${questLabel(q)}</li>`).join('')}</ul>`,
    {
      gold: true,
      start() {
        sfx('goal');
        haptic.success();
      },
    },
  );
}

function achievement(a) {
  return frame(
    `<div class="medal"><div class="m">${named(a.icon)}<span class="shine"></span></div>${burst(75, 0.45)}</div>
     <h1 class="e" tabindex="-1">${tr('Neuer Erfolg!')}</h1>
     <p class="e"><b>${esc(tr(a.title))}</b> – ${esc(tr(a.desc))}</p>`,
    {
      button: tr('Super'),
      gold: true,
      start() {
        sfx('combo');
        haptic.success();
      },
    },
  );
}

export function resultsView() {
  const f = store.flow[0];
  return f.type === 'result' ? result(f.r) : f.type === 'streak' ? streak(f.r) : f.type === 'goal' ? goal(f.r) : f.type === 'quests' ? questsDone(f.r) : achievement(f.a);
}
