// Kopfkapital – App-Oberfläche: Lernpfad, Lektionen, Training, Wissen, Profil.
import { UNITS, SKILLS, NODES, LEVELS } from './curriculum/index.js';
import { skillLesson, reviewLesson, mixedLesson, jumpLesson, check, makeQuestion } from './engine.js';
import * as St from './state.js';
import { esc, rich, fmt, fmtTyping, addDays, parseDay, WEEKDAYS, longDate, mmss, pick } from './util.js';
import { icon, coin, taler } from './icons.js';
import { sfx, setSound, unlockAudio } from './sound.js';

const $ = (s, el = document) => el.querySelector(s);
const $$ = (s, el = document) => [...el.querySelectorAll(s)];
const TEST = /[?&]test\b/.test(location.search);

const PRAISE = ['Richtig!', 'Stark!', 'Genau!', 'Sauber gerechnet!', 'Perfekt!', 'Klasse!', 'Treffer!'];
const GOALS = [
  [10, 'Locker', 'etwa 3 Minuten am Tag'],
  [20, 'Normal', 'etwa 5 Minuten am Tag'],
  [30, 'Ernsthaft', 'etwa 10 Minuten am Tag'],
  [50, 'Intensiv', 'etwa 15 Minuten am Tag'],
];
const TABS = [
  ['learn', 'Lernen', 'path'],
  ['train', 'Training', 'dumbbell'],
  ['know', 'Wissen', 'book'],
  ['profile', 'Profil', 'user'],
];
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
];
const DECO = [
  ['%', 8, 16, 34],
  ['€', 84, 12, 30],
  ['+', 14, 70, 26],
  ['÷', 86, 62, 30],
  ['×', 70, 84, 22],
  ['=', 24, 40, 20],
  ['‰', 76, 34, 20],
]
  .map(([g, x, y, s]) => `<span class="deco" style="left:${x}%;top:${y}%;font-size:${s}px">${g}</span>`)
  .join('');
const OFFS = [0, 1, 1.6, 1, 0, -1, -1.6, -1];

let S = St.loadLocal();
let localOK = (() => {
  try {
    localStorage.setItem('kopfkapital.t', '1');
    localStorage.removeItem('kopfkapital.t');
    return true;
  } catch {
    return false;
  }
})();
let cloudSt = 'local';
const ui = { tab: 'learn', scrollCur: true, knowOpen: -1, onbGoal: 20 };
let L = null; // laufende Lektion (reines JSON, überlebt ein Neuladen)
let flow = []; // Bildschirme nach einer Lektion
let blitzTimer = 0;
let cardThen = null;
let cardSkill = null;

// ---------- kleine Helfer ----------
function shade(hex, f) {
  const n = parseInt(hex.slice(1), 16);
  const ch = [n >> 16, (n >> 8) & 255, n & 255].map((c) => Math.round(f < 0 ? c * (1 + f) : c + (255 - c) * f));
  return '#' + ch.map((c) => c.toString(16).padStart(2, '0')).join('');
}
const ucol = (i) => `--u:${UNITS[i].color};--u2:${shade(UNITS[i].color, -0.32)}`;
const plural = (n, one, many) => `${fmt(n)} ${n === 1 ? one : many}`;
const parseV = (v) => (v === 'true' ? true : v === 'false' ? false : Number(v));

function symHTML(sk) {
  if (sk.icon) return icon(sk.icon);
  const n = [...sk.sym].length;
  return `<span class="sym${n >= 3 ? ' s3' : n === 2 ? ' s2' : ''}">${esc(sk.sym)}</span>`;
}

function ringSVG(lv) {
  const C = 2 * Math.PI * 46;
  const gap = 12;
  const seg = C / LEVELS - gap;
  let h = '<svg class="ring" viewBox="0 0 100 100" aria-hidden="true">';
  for (let k = 0; k < LEVELS; k++) {
    const rot = -90 + (k * 360) / LEVELS + (gap / C) * 180;
    h += `<circle cx="50" cy="50" r="46" class="${k < lv ? 'on' : ''}" stroke-dasharray="${seg.toFixed(1)} ${(C - seg).toFixed(1)}" transform="rotate(${rot.toFixed(1)} 50 50)"/>`;
  }
  return h + '</svg>';
}

const pips = (lv) => Array.from({ length: LEVELS }, (_, k) => `<i class="${k < lv ? 'on' : ''}"></i>`).join('');

function goalRing(p) {
  const C = 2 * Math.PI * 10;
  return `<svg class="gring" viewBox="0 0 24 24" aria-hidden="true"><circle class="trk" cx="12" cy="12" r="10"/><circle class="fil" cx="12" cy="12" r="10" stroke-dasharray="${(Math.min(1, p) * C).toFixed(1)} ${C.toFixed(1)}" transform="rotate(-90 12 12)"/><circle cx="12" cy="12" r="5" fill="#f5b400"/></svg>`;
}

function niceMax(m) {
  const c = [10, 20, 30, 40, 60, 80, 100, 120, 160, 200, 300, 400, 600, 800, 1000];
  return c.find((x) => x >= m) || Math.ceil(m / 500) * 500;
}

// ---------- Speichern ----------
function commit() {
  S.updatedAt = Date.now();
  localOK = St.saveLocal(S);
  St.pushCloud();
}

function onRemote(remote) {
  const was = JSON.stringify(S);
  S = St.merge(S, remote);
  if (JSON.stringify(S) === was) return;
  localOK = St.saveLocal(S);
  setSound(S.settings.sound);
  if (L || flow.length) return; // nie mitten in einer Lektion umbauen
  if (S.onboarded && $('#layer .screen.onb')) closeLayer();
  if (layerOpen() || $('#sheet').firstElementChild) return;
  if (document.activeElement?.matches('textarea, input')) return;
  render();
}

// ---------- Ebenen ----------
function layerHTML(html) {
  $('#layer').innerHTML = html;
  document.body.classList.add('locked');
}
function closeLayer() {
  $('#layer').innerHTML = '';
  document.body.classList.remove('locked');
}
const layerOpen = () => !!$('#layer').firstElementChild;

function openSheet(html) {
  $('#sheet').innerHTML = `<div class="sheet-bg" data-act="sheet-bg"><div class="sheet" role="dialog" aria-modal="true">${html}</div></div>`;
  $('#sheet .btn')?.focus({ preventScroll: true });
}
function closeSheet() {
  $('#sheet').innerHTML = '';
}

function toast(html) {
  const el = document.createElement('div');
  el.className = 'toast';
  el.innerHTML = html;
  $('#toast').append(el);
  setTimeout(() => el.remove(), 2600);
}

/** Eigener Dialog (alert/confirm/prompt sind im eingebetteten Fenster gesperrt). */
function dialog({ title, text = '', html = '', ok = 'OK', cancel = null, danger = false }) {
  return new Promise((resolve) => {
    const el = document.createElement('div');
    el.className = 'dlg-bg';
    el.innerHTML = `<div class="dlg" role="dialog" aria-modal="true" aria-labelledby="dlg-t"><h3 id="dlg-t">${esc(title)}</h3>${text ? `<p>${esc(text)}</p>` : ''}${html}<div class="dlg-b">${cancel ? `<button class="btn ghost" data-r="0">${esc(cancel)}</button>` : ''}<button class="btn${danger ? ' bad' : ''}" data-r="1">${esc(ok)}</button></div></div>`;
    document.body.append(el);
    const prev = document.activeElement;
    const done = (r) => {
      el.remove();
      document.removeEventListener('keydown', onKey, true);
      prev?.focus?.({ preventScroll: true });
      resolve(r);
    };
    const onKey = (e) => {
      if (e.key === 'Escape') {
        e.stopPropagation();
        e.preventDefault();
        done(false);
      } else if (e.key === 'Enter' && !e.target.matches('textarea')) {
        e.stopPropagation();
        e.preventDefault();
        el.querySelector('[data-r="1"]').click();
      } else e.stopPropagation();
    };
    el.addEventListener('click', (e) => {
      const b = e.target.closest('[data-r]');
      if (b) done(b.dataset.r === '1' ? el.querySelector('textarea:not([readonly])')?.value ?? true : false);
      else if (e.target === el && cancel) done(false);
    });
    document.addEventListener('keydown', onKey, true);
    const ta = el.querySelector('textarea');
    if (ta?.readOnly) ta.select();
    (ta && !ta.readOnly ? ta : el.querySelector('[data-r="1"]')).focus();
  });
}

// ---------- Kopfzeile & Tabs ----------
function renderTop() {
  const st = St.streak(S);
  const tx = St.todayXP(S);
  const goal = S.settings.goal;
  const cur = St.currentNode(S);
  const title = ui.tab === 'learn' ? (cur >= NODES.length ? 'Alles geschafft' : UNITS[NODES[cur].unit].title) : 'Kopfkapital';
  $('#top').innerHTML = `<div class="brand">${taler('happy', 'mini')}<span>${esc(title)}</span></div>
    <button class="chip${tx > 0 ? ' hot' : ''}" data-act="tab" data-tab="profile" aria-label="Lernserie: ${plural(st, 'Tag', 'Tage')}">${icon('flame')}<b>${st}</b></button>
    <button class="chip" data-act="tab" data-tab="profile" aria-label="Heute ${tx} von ${goal} XP">${goalRing(tx / goal)}<b>${tx}</b><small>/${goal} XP</small></button>`;
}

function renderTabs() {
  $('#tabs').innerHTML = TABS.map(
    ([id, label, ic]) => `<button data-act="tab" data-tab="${id}"${ui.tab === id ? ' aria-current="page"' : ''}>${icon(ic)}<span>${label}</span></button>`,
  ).join('');
}

function render() {
  renderTop();
  renderTabs();
  const v = $('#view');
  v.innerHTML = ui.tab === 'train' ? trainHTML() : ui.tab === 'know' ? knowHTML() : ui.tab === 'profile' ? profileHTML() : learnHTML();
  if (ui.tab === 'learn' && ui.scrollCur) {
    ui.scrollCur = false;
    requestAnimationFrame(() => {
      const n = $('.node.cur');
      if (n) n.scrollIntoView({ block: 'center' });
      else window.scrollTo(0, document.body.scrollHeight);
    });
  }
  if (ui.tab === 'know' && ui.knowOpen >= 0) {
    const d = $(`#ku-${ui.knowOpen}`);
    ui.knowOpen = -1;
    if (d) requestAnimationFrame(() => d.scrollIntoView({ block: 'start' }));
  }
}

// ---------- Lernpfad ----------
function learnHTML() {
  const cur = St.currentNode(S);
  const curUnit = cur < NODES.length ? NODES[cur].unit : UNITS.length;
  let h = '';
  UNITS.forEach((u, i) => {
    const locked = i > curUnit;
    const done = St.unitDone(S, i);
    const side = i % 2 ? -1 : 1;
    const ks = [];
    NODES.forEach((n, k) => n.unit === i && ks.push(k));
    h += `<section class="unit" style="${ucol(i)}" aria-label="Einheit ${i + 1}: ${esc(u.title)}">
      <div class="ubanner${locked ? ' locked' : ''}">
        <div class="ut"><small>Einheit ${i + 1}${done ? ' · geschafft' : ''}</small><h2>${esc(u.title)}</h2><p>${esc(u.desc)}</p></div>
        <button class="gbtn" data-act="guide" data-u="${i}" aria-label="Lernkarten: ${esc(u.title)}">${icon('book')}</button>
      </div>
      ${locked ? `<button class="jump" data-act="jump" data-u="${i}">${icon('bolt')} Einstufungstest: direkt hierher springen</button>` : ''}
      <div class="path">
        ${ks.map((k, j) => nodeHTML(k, cur, OFFS[j % OFFS.length] * side)).join('')}
        <div class="pmascot ${side > 0 ? 'l' : 'r'}${locked ? ' dim' : ''}">${taler(done ? 'cheer' : locked ? 'think' : 'happy', 'md')}</div>
      </div>
    </section>`;
  });
  if (cur >= NODES.length) {
    h += `<div class="finale">${taler('cheer', 'md')}<h2>Alles geschafft!</h2><p>Du hast alle Einheiten gemeistert. Halte dein Kopfkapital im Training frisch.</p><button class="btn" data-act="tab" data-tab="train">Zum Training</button></div>`;
  }
  return h;
}

function nodeHTML(k, cur, x) {
  const n = NODES[k];
  const done = St.nodeDone(S, n);
  const st = done ? 'done' : k === cur ? 'cur' : 'lock';
  const sk = n.type === 'skill' ? SKILLS[n.skill] : null;
  const lv = sk ? Math.min(St.skillLv(S, sk.id), LEVELS) : 0;
  const name = sk ? sk.title : `Tresor: ${UNITS[n.unit].title}`;
  const status = st === 'done' ? 'geschafft' : st === 'lock' ? 'gesperrt' : sk ? `Stufe ${lv} von ${LEVELS}` : 'bereit';
  const inner = sk ? symHTML(sk) : st === 'lock' ? icon('lock') : icon('vault');
  return `<div class="nw" style="--x:${x}">
    ${st === 'cur' ? `<div class="bub">${lv > 0 ? 'Weiter' : 'Start'}</div>` : ''}
    <button class="node ${st}" data-act="node" data-i="${k}" aria-label="${esc(name)} – ${status}">${sk ? ringSVG(done ? LEVELS : lv) : ''}${inner}</button>
  </div>`;
}

function openNode(k) {
  const n = NODES[k];
  const st = St.nodeDone(S, n) ? 'done' : k === St.currentNode(S) ? 'cur' : 'lock';
  const u = UNITS[n.unit];
  const head = (inner, title, desc) =>
    `<div class="nshead"><div class="coin ${st === 'cur' ? '' : st}">${inner}</div><div><small>Einheit ${n.unit + 1} · ${esc(u.title)}</small><h3>${esc(title)}</h3><p>${esc(desc)}</p></div></div>`;
  let h;
  if (n.type === 'skill') {
    const sk = SKILLS[n.skill];
    const lv = Math.min(St.skillLv(S, sk.id), LEVELS);
    const seen = !!S.skills[sk.id]?.seen;
    h =
      head(symHTML(sk), sk.title, sk.desc) +
      `<div class="lvl"><span class="pips${st === 'done' ? ' gold' : ''}">${pips(st === 'done' ? LEVELS : lv)}</span><span>${st === 'done' ? 'Gemeistert' : `Stufe ${lv} von ${LEVELS}`}</span></div>`;
    if (st === 'cur') {
      h += `<button class="btn" data-act="start" data-i="${k}">${seen ? `Lektion ${lv + 1} starten` : 'Mit der Lernkarte starten'} <span class="xp">+10 XP</span></button>`;
      if (seen) h += `<button class="btn ghost" data-act="card" data-s="${sk.id}">${icon('book')} Lernkarte ansehen</button>`;
    } else if (st === 'done') {
      h += `<button class="btn" data-act="practice" data-s="${sk.id}">${icon('refresh')} Nochmal üben <span class="xp">+10 XP</span></button><button class="btn ghost" data-act="card" data-s="${sk.id}">${icon('book')} Lernkarte ansehen</button>`;
    } else {
      h += `<p class="note">${icon('lock')}<span>Schließe zuerst die vorherigen Lektionen ab – oder überspringe Einheiten mit dem Einstufungstest.</span></p><button class="btn ghost" data-act="card" data-s="${sk.id}">${icon('book')} Lernkarte vorab lesen</button>`;
    }
  } else {
    h = head(st === 'lock' ? icon('lock') : icon('vault'), `Tresor: ${u.title}`, 'Gemischte Wiederholung der ganzen Einheit – plus ein paar Aufgaben aus früheren Einheiten.');
    h += '<div class="lvl"></div>';
    if (st === 'cur') h += `<button class="btn" data-act="start" data-i="${k}">Tresor öffnen <span class="xp">+15 XP</span></button>`;
    else if (st === 'done') {
      const d = S.reviews[u.id];
      h += `${d && /^\d{4}-\d\d-\d\d$/.test(d) ? `<p class="note">${icon('check')}<span>Geknackt am ${longDate(d)}.</span></p>` : ''}<button class="btn" data-act="review" data-u="${n.unit}">${icon('refresh')} Nochmal wiederholen <span class="xp">+15 XP</span></button>`;
    } else h += `<p class="note">${icon('lock')}<span>Der Tresor öffnet sich, wenn alle Lektionen dieser Einheit geschafft sind.</span></p>`;
  }
  openSheet(`<div style="${ucol(n.unit)}">${h}</div>`);
}

function startNode(k) {
  closeSheet();
  const n = NODES[k];
  if (!n) return;
  if (n.type === 'review') return startReview(n.unit);
  const sk = SKILLS[n.skill];
  const lv = Math.min(St.skillLv(S, sk.id) + 1, LEVELS);
  const go = () => startLesson({ kind: 'skill', skill: sk.id, lv, unit: sk.unit, qs: skillLesson(sk.id, lv, 8) });
  if (!S.skills[sk.id]?.seen) showCard(sk.id, { intro: true, then: go });
  else go();
}

function startReview(u) {
  closeSheet();
  const earlier = UNITS.slice(0, u).flatMap((x) => x.skills.map((s) => s.id));
  startLesson({ kind: 'review', unit: u, qs: reviewLesson(u, 10, earlier) });
}

function practice(id) {
  closeSheet();
  closeLayer();
  const sk = SKILLS[id];
  const lv = Math.max(1, Math.min(St.skillLv(S, id), LEVELS));
  startLesson({ kind: 'practice', skill: id, unit: sk.unit, qs: skillLesson(id, lv, 8) });
}

function openJump(target) {
  const from = St.currentUnit(S);
  const u = UNITS[target];
  const range = from + 1 === target ? `Einheit ${from + 1}` : `den Einheiten ${from + 1} bis ${target}`;
  openSheet(`<div style="${ucol(target)}"><div class="nshead"><div class="coin">${icon('bolt')}</div><div><small>Einstufungstest</small><h3>Direkt zu „${esc(u.title)}“</h3><p>Aufgaben aus ${range}. Mit höchstens 2 Fehlern wird alles davor freigeschaltet.</p></div></div><div class="lvl"></div>
    <button class="btn" data-act="jump-go" data-u="${target}">Test starten <span class="xp">+20 XP</span></button><button class="btn ghost" data-act="sheet-close">Abbrechen</button></div>`);
}

function startJump(target, from = St.currentUnit(S)) {
  closeSheet();
  startLesson({ kind: 'jump', target, qs: jumpLesson(Math.min(from, target - 1), target, 12) });
}

// ---------- Lektion ----------
function startLesson(cfg) {
  if (!cfg.qs?.length) return;
  L = {
    kind: cfg.kind,
    skill: cfg.skill || null,
    lv: cfg.lv || 0,
    unit: cfg.unit ?? null,
    target: cfg.target ?? null,
    qs: cfg.qs.map((q, k) => ({ q, slot: k })),
    slots: cfg.qs.length,
    i: 0,
    done: 0,
    right: 0,
    wrong: 0,
    retries: 0,
    combo: 0,
    best: 0,
    log: [],
    phase: 'ask',
    input: '',
    pick: null,
    ok: null,
    praise: '',
    start: Date.now(),
    maxErr: cfg.kind === 'jump' ? 2 : 0,
    failed: false,
    pool: cfg.pool || null,
    blitzEnd: cfg.kind === 'blitz' ? Date.now() + 60000 : 0,
    score: 0,
  };
  closeSheet();
  renderLesson();
  if (L.kind === 'blitz') startBlitzTimer();
}

const timeLeftPct = () => Math.max(0, (L.blitzEnd - Date.now()) / 600);

function renderLesson() {
  const it = L.qs[L.i];
  const q = it.q;
  const blitz = L.kind === 'blitz';
  const head = blitz
    ? `<div class="timer" id="tbar" role="timer" aria-label="Restzeit"><i style="width:${timeLeftPct().toFixed(1)}%"></i></div><b class="score" aria-label="Punkte">${icon('bolt')}<span>${L.score}</span></b>`
    : `<div class="prog" role="progressbar" aria-label="Fortschritt" aria-valuemin="0" aria-valuemax="100"><i></i></div><span class="combo" hidden></span>`;
  layerHTML(`<div class="screen lesson">
    <div class="lhead"><button class="iconbtn" data-act="quit" aria-label="Lektion beenden">${icon('x')}</button>${head}</div>
    <div class="lbody">${questionHTML(q, !blitz && L.i >= L.slots)}</div>
    <div class="lfoot">${footHTML(q)}</div>
  </div>`);
  updateHead();
  if (L.phase === 'feedback') showFeedback(q, true);
}

function updateHead() {
  if (!L || L.kind === 'blitz') return;
  const pct = Math.round((100 * L.done) / L.slots);
  const bar = $('#layer .prog');
  if (bar) {
    bar.setAttribute('aria-valuenow', String(pct));
    bar.firstElementChild.style.width = pct + '%';
  }
  const c = $('#layer .combo');
  if (c) {
    c.hidden = L.combo < 3;
    c.innerHTML = `${icon('bolt')}${L.combo}`;
    c.setAttribute('aria-label', `${L.combo} richtig in Folge`);
  }
}

function questionHTML(q, again) {
  const big = q.expr || (!q.story && q.prompt.length <= 30);
  let h = again ? `<p class="again">${icon('refresh')} Fehler von vorhin – neue Aufgabe</p>` : '';
  h += `<p class="qlabel">${esc(q.label)}</p>`;
  if (q.story || !big) {
    h += `<div class="say">${taler('think', 'sm')}<div class="bubble">${q.story ? `<p>${esc(q.story)}</p>` : ''}${big ? '' : `<p class="qtext">${esc(q.prompt)}</p>`}</div></div>`;
  }
  if (big) h += `<div class="expr">${esc(q.prompt)}</div>`;
  if (q.claim) h += `<div class="claim">${esc(q.claim)}</div>`;
  if (q.type === 'input') {
    h += `<div class="answer" aria-live="polite" aria-label="Deine Antwort">${q.expr ? '<span class="eqs">=</span>' : ''}<span class="val">${esc(fmtTyping(L.input))}</span>${q.unit ? `<span class="u">${esc(q.unit)}</span>` : ''}</div>`;
  } else if (q.type === 'choice') {
    const one = q.options.some((o) => o.length > 12);
    h += `<div class="opts${one ? ' one' : ''}" role="group" aria-label="Antworten">${q.options
      .map((o, i) => `<button class="opt" data-act="opt" data-v="${i}" aria-pressed="${L.pick === i}">${esc(o)}</button>`)
      .join('')}</div>`;
  } else {
    h += `<div class="opts tf" role="group" aria-label="Stimmt das?">${[
      [true, 'Stimmt', 'check'],
      [false, 'Stimmt nicht', 'x'],
    ]
      .map(([v, t, ic]) => `<button class="opt" data-act="opt" data-v="${v}" aria-pressed="${L.pick === v}">${icon(ic)} ${t}</button>`)
      .join('')}</div>`;
  }
  return h;
}

function footHTML(q) {
  const blitz = L.kind === 'blitz';
  let h = '';
  if (q.type === 'input') {
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', ',', '0', 'del'];
    h += `<div class="keypad" role="group" aria-label="Zifferntastatur">${keys
      .map((k) => `<button data-act="key" data-k="${k}" aria-label="${k === 'del' ? 'Löschen' : k === ',' ? 'Komma' : k}">${k === 'del' ? icon('del') : k}</button>`)
      .join('')}</div>`;
  }
  if (q.type === 'input' || !blitz) {
    const ready = q.type === 'input' ? !!L.input : L.pick !== null;
    h += `<button class="btn" data-act="check"${ready ? '' : ' disabled'}>${blitz ? 'OK' : 'Prüfen'}</button>`;
  }
  return h;
}

function key(k) {
  if (!L || L.phase !== 'ask') return;
  const q = L.qs[L.i].q;
  if (q.type !== 'input') return;
  let s = L.input;
  if (k === 'del') s = s.slice(0, -1);
  else if (k === ',') {
    if (!s.includes(',')) s = (s || '0') + ',';
  } else {
    if (s.replace(',', '').length >= 10) return;
    const f = s.split(',')[1];
    if (f !== undefined && f.length >= 4) return;
    s = s === '0' ? k : s + k;
  }
  L.input = s;
  const v = $('#layer .answer .val');
  if (v) v.textContent = fmtTyping(s);
  const c = $('#layer [data-act="check"]');
  if (c) c.disabled = !s;
}

function choose(v) {
  if (!L || L.phase !== 'ask') return;
  L.pick = v;
  $$('#layer .opt').forEach((b) => b.setAttribute('aria-pressed', String(parseV(b.dataset.v) === v)));
  const c = $('#layer [data-act="check"]');
  if (c) c.disabled = false;
  if (L.kind === 'blitz') submit();
  else sfx('tap');
}

function submit() {
  if (!L || L.phase !== 'ask') return;
  const it = L.qs[L.i];
  const q = it.q;
  const resp = q.type === 'input' ? L.input : L.pick;
  if (resp === null || resp === '') return;
  const ok = check(q, resp);
  L.log.push([q.skill, ok]);
  if (L.kind === 'blitz') return blitzAnswer(q, ok);
  L.ok = ok;
  L.phase = 'feedback';
  if (ok) {
    L.right++;
    L.done++;
    L.combo++;
    L.best = Math.max(L.best, L.combo);
    L.praise = pick(PRAISE);
    sfx(L.combo >= 3 && L.combo % 3 === 0 ? 'combo' : 'ok');
  } else {
    L.wrong++;
    L.combo = 0;
    sfx('bad');
    if (L.kind === 'jump') {
      L.done++;
      if (L.wrong > L.maxErr) L.failed = true;
    } else if (L.retries < L.slots) {
      L.retries++;
      L.qs.push({ q: makeQuestion(q.skill, q.level), slot: it.slot });
    } else L.done++;
  }
  showFeedback(q);
}

function showFeedback(q, restoring = false) {
  const scr = $('#layer .screen.lesson');
  if (!scr) return;
  if (q.type === 'input') $('.answer', scr)?.classList.add(L.ok ? 'right' : 'wrong');
  else {
    $$('.opt', scr).forEach((b) => {
      const v = parseV(b.dataset.v);
      b.disabled = true;
      if (v === q.correct) b.classList.add('right');
      else if (v === L.pick) b.classList.add('wrong');
    });
  }
  $$('.keypad button, [data-act="check"]', scr).forEach((b) => (b.disabled = true));
  const m = $('.say .taler', scr);
  if (m) m.outerHTML = taler(L.ok ? 'cheer' : 'sad', 'sm');
  updateHead();
  scr.insertAdjacentHTML('beforeend', feedbackHTML(q));
  if (!restoring) $('.fb .btn', scr)?.focus({ preventScroll: true });
}

function feedbackHTML(q) {
  const ok = L.ok;
  let sub = '';
  if (q.type === 'tf') sub = ok && q.correct ? '' : q.answerText;
  else if (!ok) sub = `Richtig ist: ${q.answerText}`;
  if (ok && L.combo >= 3) sub = `${L.combo} richtig in Folge!${sub ? ' ' + sub : ''}`;
  const way = q.steps?.length
    ? `<details class="way"${ok ? '' : ' open'}><summary>Lösungsweg</summary><ol>${q.steps.map((s) => `<li>${esc(s)}</li>`).join('')}</ol></details>`
    : '';
  return `<div class="fb ${ok ? 'good' : 'bad'}" role="status">
    <div class="fbh">${icon(ok ? 'check' : 'x')}<div><h3>${ok ? esc(L.praise || 'Richtig!') : 'Nicht ganz'}</h3>${sub ? `<p>${esc(sub)}</p>` : ''}</div></div>
    ${way}
    <button class="btn ${ok ? 'ok' : 'bad'}" data-act="next">${ok ? 'Weiter' : 'Verstanden'}</button>
  </div>`;
}

function next() {
  if (!L || L.phase !== 'feedback') return;
  L.i++;
  L.phase = 'ask';
  L.input = '';
  L.pick = null;
  L.ok = null;
  if (L.failed || L.i >= L.qs.length) return finish();
  renderLesson();
}

// Blitzrunde
function startBlitzTimer() {
  clearInterval(blitzTimer);
  blitzTimer = setInterval(() => {
    if (!L || L.kind !== 'blitz') return clearInterval(blitzTimer);
    const left = L.blitzEnd - Date.now();
    const bar = $('#tbar');
    if (bar) {
      bar.firstElementChild.style.width = Math.max(0, left / 600).toFixed(1) + '%';
      bar.classList.toggle('low', left < 10000);
    }
    if (left <= 0 && !$('.dlg-bg')) {
      clearInterval(blitzTimer);
      finish();
    }
  }, 200);
}

function blitzAnswer(q, ok) {
  if (ok) {
    L.score++;
    L.right++;
    sfx('ok');
  } else {
    L.wrong++;
    sfx('bad');
  }
  L.i++;
  L.input = '';
  L.pick = null;
  if (L.i >= L.qs.length - 2) L.qs.push(...mixedLesson(L.pool, 20, { forceInput: true }).map((x) => ({ q: x, slot: 0 })));
  renderLesson();
  flash(ok ? '+1' : q.type === 'tf' ? q.answerText : `= ${q.answerText}`, ok);
}

function flash(text, good) {
  const scr = $('#layer .screen');
  if (!scr) return;
  const el = document.createElement('div');
  el.className = 'flash' + (good ? ' good' : '');
  el.textContent = text;
  scr.append(el);
  setTimeout(() => el.remove(), 950);
}

async function quitLesson() {
  if (!L) return closeLayer();
  const ok = await dialog({
    title: 'Lektion beenden?',
    text: 'Wenn du jetzt aufhörst, geht der Fortschritt dieser Lektion verloren.',
    ok: 'Beenden',
    cancel: 'Weiterlernen',
    danger: true,
  });
  if (!ok || !L) return;
  clearInterval(blitzTimer);
  L = null;
  closeLayer();
  render();
}

function finish() {
  clearInterval(blitzTimer);
  const l = L;
  const kind = l.kind;
  const ms = Date.now() - l.start;
  const answered = l.log.length;
  const right = l.log.filter(([, ok]) => ok).length;
  const perfect = l.wrong === 0 && kind !== 'blitz' && kind !== 'jump';
  for (const [sid, ok] of l.log) St.recordAnswer(S, sid, ok);
  const before = St.todayXP(S);
  const goal = S.settings.goal;
  let xp = 0;
  let record = false;
  if (kind === 'skill') {
    St.setSkillLevel(S, l.skill, l.lv);
    S.skills[l.skill].seen = true;
    xp = 10;
  } else if (kind === 'review') {
    S.reviews[UNITS[l.unit].id] = St.today();
    xp = 15;
  } else if (kind === 'train' || kind === 'practice') xp = 10;
  else if (kind === 'blitz') {
    xp = Math.min(20, l.score);
    record = l.score > (S.blitzBest || 0);
    S.blitzBest = Math.max(S.blitzBest || 0, l.score);
  } else if (kind === 'jump') {
    if (!l.failed) {
      St.completeUnitsBefore(S, l.target);
      xp = 20;
    } else xp = 5;
  }
  if (perfect) {
    xp += 5;
    S.perfect = (S.perfect || 0) + 1;
  }
  St.addDay(S, { xp, n: 1, c: right, t: answered, ms });
  const after = St.todayXP(S);
  const ach = St.newAchievements(S);
  commit();
  L = null;
  const res = { kind, xp, perfect, right, answered, ms, lv: l.lv, skill: l.skill, unit: l.unit, target: l.target, failed: l.failed, score: l.score, record };
  flow = [() => resultScreen(res)];
  if (before === 0 && after > 0) flow.push(streakScreen);
  if (before < goal && after >= goal) flow.push(goalScreen);
  ach.forEach((a) => flow.push(() => achScreen(a)));
  ui.scrollCur = true;
  nextFlow();
}

function nextFlow() {
  const f = flow.shift();
  if (f) {
    f();
    $('#layer .rfoot .btn')?.focus({ preventScroll: true });
  } else {
    closeLayer();
    render();
  }
}

function resultScreen(r) {
  let title = 'Lektion geschafft!';
  let sub = '';
  let mood = 'cheer';
  const sk = r.skill ? SKILLS[r.skill] : null;
  if (r.kind === 'skill') {
    sub = r.lv >= LEVELS ? `„${sk.title}“ ist gemeistert – die nächste Lektion ist frei.` : `„${sk.title}“: Stufe ${r.lv} von ${LEVELS} geschafft.`;
  } else if (r.kind === 'review') {
    title = 'Tresor geknackt!';
    sub = r.unit < UNITS.length - 1 ? `Einheit ${r.unit + 1} ist abgeschlossen. Weiter geht’s mit „${UNITS[r.unit + 1].title}“.` : 'Du hast den letzten Tresor geknackt!';
  } else if (r.kind === 'train') {
    title = 'Training beendet!';
    sub = 'Regelmäßiges Wiederholen hält dein Kopfkapital frisch.';
  } else if (r.kind === 'practice') {
    title = 'Gut geübt!';
    sub = `„${sk.title}“ sitzt immer besser.`;
  } else if (r.kind === 'blitz') {
    title = 'Zeit um!';
    sub = r.record ? `Neuer Rekord: ${plural(r.score, 'Punkt', 'Punkte')}!` : `${plural(r.score, 'Punkt', 'Punkte')} – dein Rekord liegt bei ${S.blitzBest}.`;
    mood = r.score > 0 ? 'cheer' : 'happy';
  } else if (r.kind === 'jump') {
    if (r.failed) {
      title = 'Knapp daneben';
      mood = 'think';
      sub = 'Mehr als 2 Fehler – kein Problem. Arbeite dich Schritt für Schritt vor oder versuch den Test später noch einmal.';
    } else {
      title = 'Test bestanden!';
      sub = `Alles vor „${UNITS[r.target].title}“ ist jetzt freigeschaltet.`;
    }
  }
  const acc = r.answered ? Math.round((100 * r.right) / r.answered) : 0;
  const tiles = [
    ['XP', `${coin()}+${r.xp}`, 'gold'],
    r.kind === 'blitz' ? ['Punkte', String(r.score), ''] : ['Treffer', `${acc} %`, ''],
    ['Zeit', mmss(r.ms), ''],
  ];
  layerHTML(`<div class="screen result"><div class="rs">${taler(mood, 'lg')}<h1>${esc(title)}</h1><p>${esc(sub)}</p>
    ${r.perfect ? `<span class="badge">${icon('star')} Fehlerfrei: +5 Bonus-XP</span>` : ''}
    <div class="rtiles">${tiles.map(([l, v, c]) => `<div class="rtile ${c}"><small>${l}</small><b>${v}</b></div>`).join('')}</div></div>
    <div class="rfoot"><button class="btn" data-act="flow">Weiter</button></div></div>`);
  sfx(r.kind === 'jump' && r.failed ? 'tap' : 'done');
}

function streakScreen() {
  const st = St.streak(S);
  const t = St.today();
  const wd = (parseDay(t).getDay() + 6) % 7; // Montag = 0
  const days = Array.from({ length: 7 }, (_, k) => addDays(t, k - wd));
  layerHTML(`<div class="screen result"><div class="rs"><div class="bigflame" aria-hidden="true">${icon('flame')}<b>${st}</b></div>
    <h1>${st === 1 ? 'Serie gestartet!' : `${st} Tage in Folge!`}</h1>
    <p>${st === 1 ? 'Lerne morgen wieder, damit deine Serie wächst.' : 'Stark! Komm morgen wieder, um deine Serie zu verlängern.'}</p>
    <div class="week">${days
      .map((d) => {
        const on = (S.days[d]?.xp || 0) > 0;
        return `<span class="${d === t ? 't' : ''}">${WEEKDAYS[parseDay(d).getDay()]}<i class="${on ? 'on' : ''}">${on ? icon('check') : ''}</i></span>`;
      })
      .join('')}</div></div>
    <div class="rfoot"><button class="btn" data-act="flow">Weiter</button></div></div>`);
  sfx('combo');
}

function goalScreen() {
  const g = S.settings.goal;
  const x = St.todayXP(S);
  layerHTML(`<div class="screen result"><div class="rs">${taler('cheer', 'lg')}<h1>Tagesziel erreicht!</h1><p>Du hast heute ${x} XP gesammelt. So wächst dein Kopfkapital Tag für Tag.</p>
    <div class="goalm"><div class="meter gold"><i style="width:100%"></i></div><p>${coin()} ${x} / ${g} XP</p></div></div>
    <div class="rfoot"><button class="btn gold" data-act="flow">Weiter</button></div></div>`);
  sfx('goal');
}

function achScreen(a) {
  layerHTML(`<div class="screen result"><div class="rs"><div class="achbig" aria-hidden="true">${icon(a.icon)}</div><h1>Neuer Erfolg!</h1><p><b>${esc(a.title)}</b> – ${esc(a.desc)}</p></div>
    <div class="rfoot"><button class="btn gold" data-act="flow">Super</button></div></div>`);
  sfx('combo');
}

// ---------- Lernkarte ----------
function blockHTML(b) {
  if (b.p) return `<p>${rich(b.p)}</p>`;
  if (b.f) return `<div class="formula">${rich(b.f)}</div>`;
  if (b.ex) return `<div class="example"><p class="exq"><small>Beispiel</small>${esc(b.ex)}</p><ol>${(b.steps || []).map((s) => `<li>${esc(s)}</li>`).join('')}</ol></div>`;
  if (b.tip) return `<div class="tip">${icon('bulb')}<div>${rich(b.tip)}</div></div>`;
  if (b.table) return `<table class="ktable"><tbody>${b.table.map((r) => `<tr>${r.map((c) => `<td>${esc(c)}</td>`).join('')}</tr>`).join('')}</tbody></table>`;
  return '';
}

function showCard(id, opt = {}) {
  closeSheet();
  const sk = SKILLS[id];
  const u = UNITS[sk.unit];
  const started = St.skillLv(S, id) >= 1;
  cardThen = opt.then || null;
  cardSkill = id;
  const foot = opt.intro
    ? `<button class="btn" data-act="card-go">Los geht’s</button>`
    : started
      ? `<button class="btn" data-act="practice" data-s="${id}">${icon('dumbbell')} Jetzt üben <span class="xp">+10 XP</span></button>`
      : `<button class="btn ghost" data-act="card-close">Schließen</button>`;
  layerHTML(`<div class="screen card" style="${ucol(sk.unit)}">
    <div class="chead"><button class="iconbtn" data-act="card-close" aria-label="Schließen">${icon(opt.intro ? 'x' : 'back')}</button><span>${opt.intro ? 'Neue Fertigkeit' : 'Lernkarte'}</span></div>
    <div class="cbody"><div class="chero"><div class="coin big">${symHTML(sk)}</div><div><small>Einheit ${sk.unit + 1} · ${esc(u.title)}</small><h1>${esc(sk.title)}</h1><p>${esc(sk.desc)}</p></div></div>${sk.card.map(blockHTML).join('')}</div>
    <div class="cfoot">${foot}</div></div>`);
}

// ---------- Training ----------
function trainPool(cap = LEVELS) {
  const t = St.today();
  return St.startedSkills(S).map((id) => {
    const k = S.skills[id];
    const acc = k.t ? k.c / k.t : 0.6;
    const days = k.last ? Math.min(14, Math.max(0, Math.round((parseDay(t) - parseDay(k.last)) / 864e5))) : 7;
    return { id, lv: Math.max(1, Math.min(cap, k.lv)), w: 1 + 3 * (1 - acc) + days / 7 };
  });
}

function startDaily() {
  const pool = trainPool();
  if (pool.length) startLesson({ kind: 'train', qs: mixedLesson(pool, 10) });
}

function startBlitz() {
  const pool = trainPool(2);
  if (pool.length) startLesson({ kind: 'blitz', pool, qs: mixedLesson(pool, 30, { forceInput: true }) });
}

function skillRows(ids) {
  return ids
    .map((id) => {
      const sk = SKILLS[id];
      const k = S.skills[id] || {};
      const acc = k.t ? Math.round((100 * k.c) / k.t) : null;
      return `<button class="srow" data-act="practice" data-s="${id}" style="${ucol(sk.unit)}"><span class="coin sm">${symHTML(sk)}</span><span><b>${esc(sk.title)}</b><span class="meter" aria-hidden="true"><i style="width:${acc ?? 0}%"></i></span></span><span class="pct" aria-label="Trefferquote">${acc === null ? '–' : acc + ' %'}</span></button>`;
    })
    .join('');
}

function trainHTML() {
  const started = St.startedSkills(S);
  if (!started.length) {
    return `<h1 class="ttl">Training</h1><div class="empty">${taler('think', 'md')}<h2>Noch nichts zu trainieren</h2><p>Schließe deine erste Lektion ab – dann kannst du hier gemischt wiederholen und dich in der Blitzrunde messen.</p><button class="btn" data-act="tab" data-tab="learn">Zur ersten Lektion</button></div>`;
  }
  const best = S.blitzBest || 0;
  const rate = (id) => S.skills[id].c / S.skills[id].t;
  const weak = started
    .filter((id) => S.skills[id].t >= 5 && rate(id) < 0.8)
    .sort((a, b) => rate(a) - rate(b))
    .slice(0, 3);
  let h = `<h1 class="ttl">Training</h1><p class="lead">Wiederhole, was du gelernt hast – so bleibt dein Kopfkapital frisch.</p>
    <button class="tcard" data-act="daily">${icon('target')}<div><h3>Tagestraining</h3><p>10 gemischte Aufgaben. Was dir schwerfällt, kommt öfter dran.</p></div><span class="tag">+10 XP</span></button>
    <button class="tcard blitz" data-act="blitz">${icon('bolt')}<div><h3>Blitzrunde</h3><p>60 Sekunden – so viele Aufgaben wie möglich.</p></div><span class="tag">${best ? `Rekord ${best}` : 'Neu'}</span></button>`;
  if (weak.length) h += `<div class="weak"><h3>Hier lohnt sich Übung</h3>${skillRows(weak)}</div>`;
  h += '<h2 class="sec">Gezielt üben <small>Trefferquote</small></h2>';
  UNITS.forEach((u, i) => {
    const ids = u.skills.map((s) => s.id).filter((id) => started.includes(id));
    if (ids.length) h += `<h3 class="uh">Einheit ${i + 1} · ${esc(u.title)}</h3>${skillRows(ids)}`;
  });
  return h;
}

// ---------- Wissen ----------
function knowHTML() {
  let h = `<h1 class="ttl">Wissen</h1><p class="lead">Die wichtigsten Formeln und alle Lernkarten zum Nachschlagen.</p>
    <h2 class="sec">Spickzettel</h2><div class="cheat">${CHEAT.map(([t, f]) => `<div class="cc"><small>${esc(t)}</small><b>${esc(f)}</b></div>`).join('')}</div>
    <h2 class="sec">Lernkarten</h2>`;
  UNITS.forEach((u, i) => {
    h += `<details class="kunit" id="ku-${i}" style="${ucol(i)}"${ui.knowOpen === i ? ' open' : ''}><summary><span class="kn">${i + 1}</span><span class="kt">${esc(u.title)}</span>${St.unitDone(S, i) ? icon('check') : ''}</summary>
      <div>${u.skills.map((sk) => `<button class="krow" data-act="card" data-s="${sk.id}"><span class="coin sm">${symHTML(sk)}</span><span><b>${esc(sk.title)}</b><small>${esc(sk.desc)}</small></span>${icon('right')}</button>`).join('')}</div></details>`;
  });
  return h;
}

// ---------- Profil ----------
function tile(label, value, sub, ic = '') {
  return `<div class="tile"><small>${ic}${label}</small><b>${value}</b>${sub ? `<span>${sub}</span>` : ''}</div>`;
}

function chart7HTML() {
  const t = St.today();
  const days = Array.from({ length: 7 }, (_, k) => addDays(t, k - 6));
  const vals = days.map((d) => S.days[d]?.xp || 0);
  const goal = S.settings.goal;
  const max = niceMax(Math.max(goal, ...vals));
  const y = (v) => ((100 * v) / max).toFixed(1);
  const lab = (d) => {
    const x = parseDay(d);
    return `${WEEKDAYS[x.getDay()]}, ${x.getDate()}.${x.getMonth() + 1}.`;
  };
  const sum = vals.reduce((a, b) => a + b, 0);
  return `<figure class="c7"><figcaption><b>XP der letzten 7 Tage</b><span>zusammen ${fmt(sum)} XP</span></figcaption>
    <div class="c7p">
      ${[0, max / 2, max].map((v) => `<div class="gl" style="bottom:${y(v)}%"><span>${fmt(v)}</span></div>`).join('')}
      <div class="goal" style="bottom:${y(goal)}%"><span>Tagesziel ${goal}</span></div>
      <div class="cols">${days
        .map(
          (d, k) =>
            `<button class="col${d === t ? ' today' : ''}" aria-label="${lab(d)}: ${vals[k]} XP"><i style="height:${y(vals[k])}%"></i>${d === t && vals[k] ? `<span class="cap" style="bottom:calc(${y(vals[k])}% + 3px)">${vals[k]}</span>` : ''}<span class="tip"><b>${vals[k]} XP</b> · ${lab(d)}</span></button>`,
        )
        .join('')}</div>
    </div>
    <div class="c7x" aria-hidden="true">${days.map((d) => `<span${d === t ? ' class="t"' : ''}>${d === t ? 'Heute' : WEEKDAYS[parseDay(d).getDay()]}</span>`).join('')}</div>
    <details class="tv"><summary>Als Tabelle anzeigen</summary><table><thead><tr><th>Tag</th><th>XP</th></tr></thead><tbody>${days
      .map((d, k) => `<tr><td>${lab(d)}</td><td>${vals[k]}</td></tr>`)
      .join('')}</tbody></table></details>
  </figure>`;
}

function storeText() {
  if (cloudSt === 'synced') return ['cloud', 'Dein Fortschritt wird in deinem Claude-Konto gespeichert und zwischen deinen Geräten abgeglichen.'];
  if (cloudSt === 'connecting') return ['cloud', 'Verbinde mit deinem Konto …'];
  if (cloudSt === 'offline' || cloudSt === 'error') {
    return ['cloud', localOK ? 'Dein Konto ist gerade nicht erreichbar. Der Fortschritt ist auf diesem Gerät gesichert und wird später abgeglichen.' : 'Dein Konto ist gerade nicht erreichbar. Sichere deinen Fortschritt zur Not mit dem Sicherungscode.'];
  }
  return localOK
    ? ['phone', 'Dein Fortschritt wird auf diesem Gerät gespeichert. Mit dem Sicherungscode nimmst du ihn auf ein anderes Gerät mit.']
    : ['info', 'Dieser Browser erlaubt kein dauerhaftes Speichern. Kopiere vor dem Schließen deinen Sicherungscode.'];
}

function profileHTML() {
  const st = St.streak(S);
  const best = St.bestStreak(S);
  const n = St.lessonsDone(S);
  const got = St.ACHIEVEMENTS.filter((a) => S.ach[a.id]).length;
  const [sic, stxt] = storeText();
  return `<div class="phead">${taler(st > 0 ? 'cheer' : 'happy', 'md')}<div><h1 class="ttl">Dein Fortschritt</h1><p class="muted">Dabei seit ${longDate(S.createdAt)}</p></div></div>
  <div class="tiles">
    ${tile('Lernserie', plural(st, 'Tag', 'Tage'), `Rekord: ${plural(best, 'Tag', 'Tage')}`, icon('flame', 'fl'))}
    ${tile('Gesamt-XP', fmt(St.totalXP(S)), `heute ${St.todayXP(S)} XP`, coin())}
    ${tile('Lektionen', fmt(n), `${fmt(S.perfect || 0)} davon fehlerfrei`, icon('check'))}
    ${tile('Trefferquote', n ? `${Math.round(St.accuracy(S) * 100)} %` : '–', 'aller Antworten', icon('target'))}
  </div>
  ${chart7HTML()}
  <h2 class="sec">Einheiten</h2>
  ${UNITS.map((u, i) => {
    const p = Math.round(St.unitProgress(S, i) * 100);
    return `<div class="urow" style="${ucol(i)}"><span class="n">${i + 1}</span><div><b>${esc(u.title)}</b><div class="meter" role="img" aria-label="${p} Prozent geschafft"><i style="width:${p}%"></i></div></div><span class="pct">${p} %</span></div>`;
  }).join('')}
  <h2 class="sec">Erfolge <small>${got} von ${St.ACHIEVEMENTS.length}</small></h2>
  <div class="ach">${St.ACHIEVEMENTS.map((a) => `<div class="acard${S.ach[a.id] ? ' got' : ''}"><i>${icon(S.ach[a.id] ? a.icon : 'lock')}</i><div><b>${esc(a.title)}</b><small>${esc(a.desc)}</small></div></div>`).join('')}</div>
  <h2 class="sec">Einstellungen</h2>
  <div class="setrow"><span>Tagesziel (XP)</span><div class="seg" role="group" aria-label="Tagesziel in XP">${GOALS.map(([g]) => `<button data-act="goal" data-g="${g}" aria-pressed="${S.settings.goal === g}">${g}</button>`).join('')}</div></div>
  <div class="setrow"><span>Töne</span><button class="switch" role="switch" aria-checked="${!!S.settings.sound}" aria-label="Töne" data-act="sound"><i></i></button></div>
  ${window.claude?.use ? '<div class="setrow"><span>App teilen</span><claude-share></claude-share></div>' : ''}
  <div class="store">${icon(sic)}<p>${stxt}</p></div>
  <h3 class="setsub">Sicherung</h3>
  <p class="muted">Der Sicherungscode enthält deinen kompletten Fortschritt – bewahre ihn zum Beispiel in deinen Notizen auf.</p>
  <button class="btn ghost" data-act="copy">${icon('copy')} Sicherungscode kopieren</button>
  <details class="restore"><summary>Sicherungscode einfügen</summary><textarea id="restore-code" rows="3" placeholder="KK1:…" aria-label="Sicherungscode"></textarea><button class="btn ghost" data-act="restore">Fortschritt übernehmen</button></details>
  <button class="btn danger" data-act="reset">${icon('trash')} Fortschritt zurücksetzen</button>
  <p class="about">Kopfkapital 1.0 · Schrift: Space Grotesk (SIL Open Font License)</p>`;
}

async function copyCode() {
  const code = St.exportCode(S);
  try {
    await navigator.clipboard.writeText(code);
    toast(`${icon('check')} Sicherungscode kopiert`);
  } catch {
    await dialog({ title: 'Sicherungscode', text: 'Kopieren ging nicht automatisch. Markiere den Code und kopiere ihn von Hand:', html: `<textarea readonly rows="5">${esc(code)}</textarea>`, ok: 'Fertig' });
  }
}

async function restoreCode(text) {
  let imp;
  try {
    imp = St.importCode(text);
  } catch (e) {
    const msg = /^(Kein|Unbekannt)/.test(e?.message || '') ? e.message : 'Der Code ist unvollständig oder beschädigt.';
    await dialog({ title: 'Das hat nicht geklappt', text: msg, ok: 'OK' });
    return;
  }
  const ok = await dialog({
    title: 'Fortschritt übernehmen?',
    text: 'Der Stand aus dem Code wird mit deinem aktuellen Fortschritt zusammengeführt. Dabei geht nichts verloren.',
    ok: 'Übernehmen',
    cancel: 'Abbrechen',
  });
  if (!ok) return;
  imp.resetAt = 0;
  imp.updatedAt = Math.max(imp.updatedAt || 0, (S.resetAt || 0) + 1);
  S = St.merge(S, imp);
  S.onboarded = true;
  commit();
  setSound(S.settings.sound);
  closeLayer();
  ui.scrollCur = true;
  render();
  toast(`${icon('check')} Fortschritt übernommen`);
}

async function resetAll() {
  const ok = await dialog({
    title: 'Fortschritt zurücksetzen?',
    text: 'Alle Lektionen, XP, Serien und Erfolge werden gelöscht – auch im Konto. Das lässt sich nicht rückgängig machen.',
    ok: 'Zurücksetzen',
    cancel: 'Abbrechen',
    danger: true,
  });
  if (!ok) return;
  S = St.defaultState();
  S.resetAt = Date.now();
  commit();
  ui.tab = 'learn';
  ui.scrollCur = true;
  render();
  onboarding();
}

// ---------- Onboarding ----------
function onboarding(step = 'hello') {
  if (step === 'hello') {
    layerHTML(`<div class="screen onb"><div class="hello">
      <div class="hfield">${DECO}${taler('cheer', 'xl')}</div>
      <div class="htext"><h1>Kopfkapital</h1><p class="lead">Kopfrechnen für Bankkaufleute – in fünf Minuten am Tag.</p>
        <ul class="feat"><li>${icon('path')}<span>Vom Einmaleins bis zu Zinsen, Devisen und Krediten</span></li><li>${icon('flame')}<span>Tagesziel und Lernserie halten dich am Ball</span></li><li>${icon('cloud')}<span>Dein Fortschritt wird automatisch gespeichert</span></li></ul></div>
      <div class="hfoot"><button class="btn" data-act="onb" data-step="goal">Los geht’s</button><button class="btn link" data-act="onb-restore">Ich habe schon einen Sicherungscode</button></div>
    </div></div>`);
    return;
  }
  const bar = (p, back) =>
    `<div class="lhead"><button class="iconbtn" data-act="onb" data-step="${back}" aria-label="Zurück">${icon('back')}</button><div class="prog"><i style="width:${p}%"></i></div></div>`;
  if (step === 'goal') {
    layerHTML(`<div class="screen onb">${bar(33, 'hello')}
      <div class="ostep"><div class="say">${taler('happy', 'sm')}<div class="bubble">Wie viel möchtest du täglich üben?</div></div>
      <div class="choices" role="group" aria-label="Tagesziel">${GOALS.map(([g, t, d]) => `<button class="choice" data-act="onb-goal" data-g="${g}" aria-pressed="${ui.onbGoal === g}"><span><b>${t}</b><small>${d}</small></span><span class="tag">${g} XP</span></button>`).join('')}</div></div>
      <div class="hfoot"><button class="btn" data-act="onb" data-step="level">Weiter</button></div></div>`);
  } else if (step === 'level') {
    layerHTML(`<div class="screen onb">${bar(66, 'goal')}
      <div class="ostep"><div class="say">${taler('think', 'sm')}<div class="bubble">Wo möchtest du einsteigen?</div></div>
      <div class="choices">
        <button class="choice" data-act="onb-start">${icon('flag')}<span><b>Ganz von vorne</b><small>Mit den Grundlagen: plus, minus, mal, geteilt</small></span></button>
        <button class="choice" data-act="onb" data-step="pick">${icon('bolt')}<span><b>Ich habe Vorkenntnisse</b><small>Mit einem kurzen Einstufungstest weiter vorne einsteigen</small></span></button>
      </div></div></div>`);
  } else if (step === 'pick') {
    layerHTML(`<div class="screen onb">${bar(85, 'level')}
      <div class="ostep"><div class="say">${taler('happy', 'sm')}<div class="bubble">Wohin möchtest du springen? Im Test prüfen wir alles davor.</div></div>
      <div class="choices">${UNITS.slice(1)
        .map((u, k) => `<button class="choice" data-act="onb-jump" data-u="${k + 1}"><span class="coin sm" style="${ucol(k + 1)}">${k + 2}</span><span><b>${esc(u.title)}</b><small>${esc(u.desc)}</small></span></button>`)
        .join('')}</div></div></div>`);
  }
}

function finishOnboarding(target) {
  S.settings.goal = ui.onbGoal || 20;
  S.onboarded = true;
  commit();
  closeLayer();
  ui.tab = 'learn';
  ui.scrollCur = true;
  render();
  if (target) startJump(target, 0);
  else startNode(St.currentNode(S));
}

// ---------- Ereignisse ----------
const ACT = {
  tab(b) {
    ui.tab = b.dataset.tab;
    if (ui.tab === 'learn') ui.scrollCur = true;
    closeSheet();
    render();
    if (ui.tab !== 'learn') window.scrollTo(0, 0);
  },
  node: (b) => openNode(+b.dataset.i),
  start: (b) => startNode(+b.dataset.i),
  practice: (b) => practice(b.dataset.s),
  review: (b) => startReview(+b.dataset.u),
  card: (b) => showCard(b.dataset.s),
  'card-close'() {
    cardThen = null;
    closeLayer();
  },
  'card-go'() {
    const f = cardThen;
    cardThen = null;
    if (cardSkill) {
      S.skills[cardSkill] = S.skills[cardSkill] || { lv: 0, c: 0, t: 0, last: '', seen: false };
      S.skills[cardSkill].seen = true;
      commit();
    }
    if (f) f();
    else closeLayer();
  },
  guide(b) {
    ui.tab = 'know';
    ui.knowOpen = +b.dataset.u;
    render();
  },
  jump: (b) => openJump(+b.dataset.u),
  'jump-go': (b) => startJump(+b.dataset.u),
  'sheet-bg'(b, e) {
    if (e.target === b) closeSheet();
  },
  'sheet-close': () => closeSheet(),
  daily: () => startDaily(),
  blitz: () => startBlitz(),
  key: (b) => key(b.dataset.k),
  opt: (b) => choose(parseV(b.dataset.v)),
  check: () => submit(),
  next: () => next(),
  quit: () => quitLesson(),
  flow: () => nextFlow(),
  goal(b) {
    S.settings.goal = +b.dataset.g;
    commit();
    render();
  },
  sound() {
    S.settings.sound = !S.settings.sound;
    setSound(S.settings.sound);
    commit();
    render();
    sfx('ok');
  },
  copy: () => copyCode(),
  restore: () => restoreCode($('#restore-code')?.value || ''),
  reset: () => resetAll(),
  onb: (b) => onboarding(b.dataset.step),
  'onb-goal'(b) {
    ui.onbGoal = +b.dataset.g;
    $$('#layer .choice').forEach((c) => c.setAttribute('aria-pressed', String(c === b)));
  },
  'onb-start': () => finishOnboarding(0),
  'onb-jump': (b) => finishOnboarding(+b.dataset.u),
  async 'onb-restore'() {
    const code = await dialog({
      title: 'Sicherungscode einfügen',
      text: 'Füge deinen Code ein – er beginnt mit „KK1:“.',
      html: '<textarea rows="4" placeholder="KK1:…" aria-label="Sicherungscode"></textarea>',
      ok: 'Übernehmen',
      cancel: 'Abbrechen',
    });
    if (code) restoreCode(code);
  },
};

document.addEventListener('click', (e) => {
  const b = e.target.closest('[data-act]');
  if (!b || b.disabled) return;
  const f = ACT[b.dataset.act];
  if (f) f(b, e);
});

document.addEventListener('keydown', (e) => {
  if (e.defaultPrevented || e.metaKey || e.ctrlKey || e.altKey) return;
  if (e.target.matches?.('textarea, input')) return;
  if (L && $('#layer .screen.lesson')) {
    const q = L.qs[L.i]?.q;
    if (!q) return;
    if (e.key === 'Escape') {
      e.preventDefault();
      quitLesson();
      return;
    }
    if (L.phase === 'feedback') {
      if (e.key === 'Enter') {
        e.preventDefault();
        next();
      }
      return;
    }
    if (q.type === 'input') {
      if (/^[0-9]$/.test(e.key)) key(e.key);
      else if (e.key === ',' || e.key === '.') key(',');
      else if (e.key === 'Backspace') key('del');
      else if (e.key === 'Enter') submit();
      else return;
      e.preventDefault();
    } else if (q.type === 'choice') {
      const n = Number(e.key);
      if (n >= 1 && n <= q.options.length) choose(n - 1);
      else if (e.key === 'Enter') submit();
      else return;
      e.preventDefault();
    } else {
      const k = e.key.toLowerCase();
      if (k === '1' || k === 'j') choose(true);
      else if (k === '2' || k === 'n') choose(false);
      else if (e.key === 'Enter') submit();
      else return;
      e.preventDefault();
    }
    return;
  }
  if (e.key === 'Enter') {
    const b = $('#layer [data-act="flow"]') || $('#layer [data-act="card-go"]');
    if (b && document.activeElement !== b) {
      e.preventDefault();
      b.click();
    }
  } else if (e.key === 'Escape') {
    if ($('#sheet').firstElementChild) closeSheet();
    else if ($('#layer .screen.card')) ACT['card-close']();
  }
});

document.addEventListener('pointerdown', () => unlockAudio(), { once: true });

// ---------- Start ----------
function registerSW() {
  try {
    if (TEST || !('serviceWorker' in navigator) || window.top !== window.self) return;
    if (!/^https:|^http:\/\/(localhost|127\.0\.0\.1)/.test(location.href)) return;
    navigator.serviceWorker.register('sw.js').catch(() => {});
  } catch {
    /* kein Offline-Modus – egal */
  }
}

/** Eingebettet (z. B. als Claude-Artefakt) kommt die Schrift von Google Fonts statt aus dem App-Ordner. */
function loadWebFont() {
  let framed = true;
  try {
    framed = window.top !== window.self;
  } catch {
    /* fremder Rahmen */
  }
  if (!framed) return;
  const l = document.createElement('link');
  l.rel = 'stylesheet';
  l.href = 'https://fonts.googleapis.com/css2?family=Space+Grotesk:wght@500;600;700&display=swap';
  document.head.append(l);
}

function start(data) {
  loadWebFont();
  setSound(S.settings.sound);
  if (data && typeof data.tab === 'string' && TABS.some(([id]) => id === data.tab)) ui.tab = data.tab;
  render();
  if (!S.onboarded) onboarding();
  else if (data?.L && data.L.kind !== 'blitz' && Array.isArray(data.L.qs) && data.L.qs[data.L.i]) {
    L = data.L;
    renderLesson();
  }
  window.claude?.hot?.snapshot?.(() => ({ tab: ui.tab, L: L && L.kind !== 'blitz' ? L : null }));
  St.initCloud({
    get: () => S,
    apply: onRemote,
    onStatus(s) {
      cloudSt = s;
      const el = $('#view .store');
      if (el && ui.tab === 'profile') {
        const [ic, txt] = storeText();
        el.innerHTML = `${icon(ic)}<p>${txt}</p>`;
      }
    },
  });
  registerSW();
}

if (TEST) {
  window.__kk = {
    get S() {
      return S;
    },
    get L() {
      return L;
    },
    /** Richtige Antwort der aktuellen Aufgabe (für automatische Tests). */
    answer() {
      const q = L?.qs[L.i]?.q;
      if (!q) return null;
      return q.type === 'input' ? { type: 'input', text: String(q.answer).replace('.', ',') } : { type: q.type, value: q.correct };
    },
  };
}

const hot = window.claude?.hot;
if (hot?.ready) hot.ready(start);
else start(hot?.data ?? {});
