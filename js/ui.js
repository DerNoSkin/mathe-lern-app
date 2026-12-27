// Bausteine der Oberfläche: Elemente, Farben der Einheiten, Balken, Blätter, Dialoge und Hinweise
import { UNITS } from './curriculum/index.js';
import { icon } from './icons.js';
import { esc } from './util.js';
import { tr } from './i18n.js';

export const $ = (s, el = document) => el.querySelector(s);
export const $$ = (s, el = document) => [...el.querySelectorAll(s)];

/** HTML-Text → Element */
export function h(html) {
  const t = document.createElement('template');
  t.innerHTML = html.trim();
  return t.content.firstElementChild;
}

const params = new URLSearchParams(location.search);
/** ?still: Bildschirmfotos und Klicktests ohne Bewegung */
export const STILL = params.has('still');
export const TEST = params.has('test');
const calm = matchMedia('(prefers-reduced-motion: reduce)');
export const reduced = () => STILL || calm.matches;

/** Nach einer Bewegung von ms Millisekunden weitermachen */
export const after = (ms, fn) => setTimeout(fn, STILL ? 0 : ms);

/** Animation über eine Klasse neu starten; die Klasse verschwindet danach wieder */
export function play(el, cls, ms = 700) {
  if (!el) return;
  clearTimeout(el['_' + cls]);
  el.classList.remove(cls);
  void el.getBoundingClientRect(); // Neustart erzwingen, auch bei SVG
  el.classList.add(cls);
  el['_' + cls] = setTimeout(() => el.classList.remove(cls), ms);
}

// ---------- Farben ----------
const rgb = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));
function shade(hex, f) {
  return '#' + rgb(hex).map((c) => Math.round(f < 0 ? c * (1 + f) : c + (255 - c) * f).toString(16).padStart(2, '0')).join('');
}
export const UNIT_VARS = UNITS.map((u) => `--u:${u.color};--ue:${shade(u.color, -0.32)};--ud:${shade(u.color, 0.4)}`);
/** Attribute für ein Element in den Farben einer Einheit */
export const unitAttr = (ui, cls = '', style = '') => `class="u${cls ? ' ' + cls : ''}" style="${UNIT_VARS[ui]}${style ? ';' + style : ''}"`;

/** Fortschrittsbalken; part 0…1 */
export const meter = (part, cls = '', style = '') =>
  `<span class="meter${cls ? ' ' + cls : ''}" aria-hidden="true" style="display:block;${style}"><i style="--w:${width(part)}"></i></span>`;
/** Breite: nie schmaler als hoch, damit die runden Enden rund bleiben */
export const width = (part) => (part > 0 ? `max(10px, ${(Math.min(1, part) * 100).toFixed(2)}%)` : '0px');
export function setMeter(el, part) {
  const old = el._part ?? 0;
  el._part = part;
  el.firstElementChild.style.setProperty('--w', width(part));
  if (part > old && !reduced()) play(el, 'up', 800);
}

export const xpTag = (n) => `<span class="xp">+${n} XP</span>`;
export const section = (title, trailing = '') => `<div class="sec e"><h2>${title}</h2>${trailing ? `<span>${trailing}</span>` : ''}</div>`;

/** Auf- oder zuklappen (.fold in el). Ragt der Inhalt danach unter den Rand (foot: was dort darüberliegt), rückt scroller nach. */
export function setFold(el, on, scroller, foot) {
  el.classList.toggle('open', on);
  $('[aria-expanded]', el).setAttribute('aria-expanded', on);
  $('.fold', el).toggleAttribute('inert', !on);
  if (on) after(300, () => {
    const r = el.getBoundingClientRect();
    const p = scroller.getBoundingClientRect();
    const over = Math.min(r.bottom - (p.bottom - foot), r.top - p.top - 8);
    if (over > 0) scroller.scrollBy({ top: over, behavior: reduced() ? 'instant' : 'smooth' });
  });
}

/** Kreisbogen als Teil des Umfangs (0…1), beginnt oben */
export const arc = (r, c, part, cls = '', from = 0) =>
  `<circle class="${cls}" cx="${c}" cy="${c}" r="${r}" pathLength="1" transform="rotate(${-90 + from * 360} ${c} ${c})" style="stroke-dasharray:${part} 1${part > 0 ? '' : ';opacity:0'}"/>`;

// ---------- Blätter und Dialoge ----------
function close(dlg, value, ms) {
  if (dlg._closing) return;
  dlg._closing = true;
  dlg.classList.add('out');
  after(ms, () => {
    dlg.close();
    dlg.remove();
  });
  dlg._done?.(value);
}

/** Der zweite Tipp eines Doppeltipps trifft schon den neuen Dialog: Er soll ihn weder schließen noch beantworten. Tasten zählen immer. */
const second = (e, opened) => e.detail > 0 && e.timeStamp - opened < 400;

/**
 * Blatt von unten. onClick(action, blatt, ereignis) bekommt data-a des getippten Knopfs.
 * Schließen: Tipp daneben, nach unten ziehen, Escape.
 */
export function sheet(html, { onClick, label = '', vars = '' } = {}) {
  const dlg = h(`<dialog class="sheet" aria-label="${esc(label)}"><div${vars ? ` class="u" style="${vars}"` : ''}>${html}</div></dialog>`);
  const box = dlg.firstElementChild;
  dlg.shut = () => close(dlg, null, 260);
  dlg.addEventListener('cancel', (e) => {
    e.preventDefault();
    dlg.shut();
  });
  dlg.addEventListener('click', (e) => {
    if (e.target === dlg) return second(e, opened) || dlg.shut();
    const b = e.target.closest('[data-a]');
    if (!b || dlg._closing) return;
    if (b.dataset.a === 'close') return dlg.shut();
    onClick?.(b.dataset.a, dlg, b);
  });
  // Nach unten ziehen schließt das Blatt
  let y0 = null;
  let dy = 0;
  let t0 = 0;
  box.addEventListener('touchstart', (e) => {
    y0 = box.scrollTop <= 0 && !e.target.closest('textarea') ? e.touches[0].clientY : null;
    dy = 0;
    t0 = e.timeStamp;
  }, { passive: true });
  box.addEventListener('touchmove', (e) => {
    if (y0 === null) return;
    dy = e.touches[0].clientY - y0;
    if (dy <= 0) {
      box.style.transform = '';
      return;
    }
    if (e.cancelable) e.preventDefault();
    box.style.transition = 'none';
    box.style.transform = `translateY(${dy}px)`;
  }, { passive: false });
  const end = (e) => {
    if (y0 === null || dy <= 0) return;
    y0 = null;
    const quick = dy / Math.max(1, e.timeStamp - t0) > 0.6;
    box.style.transition = '';
    if (e.type === 'touchend' && (dy > 110 || (quick && dy > 24))) dlg.shut();
    else {
      box.classList.add('back');
      box.style.transform = '';
      after(500, () => box.classList.remove('back'));
    }
  };
  box.addEventListener('touchend', end);
  box.addEventListener('touchcancel', end);
  document.body.append(dlg);
  dlg.showModal();
  const opened = performance.now();
  dlg.focus();
  return dlg;
}

/** Rückfrage wie in iOS. Ergebnis: true (ok) oder false. Der Dialog lässt sich über signal von außen schließen. */
export function ask({ title, text = '', ok = 'OK', cancel = tr('Abbrechen'), destructive = false, signal }) {
  return new Promise((resolve) => {
    const dlg = h(`<dialog class="alert" role="alertdialog" aria-labelledby="al-t" aria-describedby="al-x"><h2 id="al-t">${esc(title)}</h2>${text ? `<p id="al-x">${esc(text)}</p>` : ''}
      <div>${cancel ? `<button data-v="0">${esc(cancel)}</button>` : ''}<button data-v="1" class="${destructive ? 'destructive' : 'primary'}">${esc(ok)}</button></div></dialog>`);
    dlg._done = resolve;
    dlg.addEventListener('cancel', (e) => {
      e.preventDefault();
      close(dlg, false, 180);
    });
    dlg.addEventListener('click', (e) => {
      const b = e.target.closest('[data-v]');
      if (b && !second(e, opened)) close(dlg, b.dataset.v === '1', 180);
    });
    signal?.addEventListener('abort', () => close(dlg, false, 0));
    document.body.append(dlg);
    dlg.showModal();
    const opened = performance.now();
  });
}

/** Alle offenen Blätter schließen (z. B. beim Start einer Lektion) */
export const shutSheets = () => $$('dialog.sheet').forEach((d) => d.shut());

// ---------- Bildschirm anlassen ----------
let lock = null;
let lockTimer = 0;
let awake = false;
let asking = false;
/** Beim Nachdenken geht der Bildschirm nicht aus: höchstens zwei Minuten nach der letzten Aufgabe oder Eingabe. Nicht jeder Browser kann das. */
export async function stayAwake() {
  clearTimeout(lockTimer);
  lockTimer = setTimeout(letSleep, 120000);
  awake = true;
  if (lock || asking || !navigator.wakeLock || document.visibilityState !== 'visible') return;
  asking = true; // schnelle Eingaben: nur einmal anfragen, sonst bliebe eine zweite Sperre übrig
  try {
    const l = (lock = await navigator.wakeLock.request('screen'));
    // Im Hintergrund gibt der Browser ihn selbst frei
    l.addEventListener('release', () => lock === l && (lock = null));
    if (!awake) letSleep(); // inzwischen beendet
  } catch {
    lock = null; // Stromsparmodus oder nicht erlaubt
  } finally {
    asking = false;
  }
}
export function letSleep() {
  clearTimeout(lockTimer);
  awake = false;
  const l = lock;
  lock = null;
  l?.release().catch(() => {});
}

// ---------- Hinweis am unteren Rand ----------
let toastTimer = 0;
export function toast(text, { warn = false } = {}) {
  const box = $('#toast');
  clearTimeout(toastTimer);
  box.innerHTML = `<div class="${warn ? 'warn' : ''}">${icon(warn ? 'warn' : 'done')}<span>${esc(text)}</span></div>`;
  // Eine Warnung oder ein ganzer Satz bleibt etwas länger stehen
  toastTimer = setTimeout(() => {
    box.firstElementChild?.classList.add('out');
    toastTimer = setTimeout(() => (box.innerHTML = ''), 250);
  }, warn || text.length > 40 ? 4000 : 2400);
}

/** Zahl hochzählen; show(wert) schreibt sie hin. Gibt eine Funktion zum Abbrechen zurück. */
export function countUp(to, show, { delay = 0, ms = 840 } = {}) {
  if (reduced() || !to) {
    show(to);
    return;
  }
  show(0);
  const t0 = performance.now() + delay;
  const w = (2 * Math.PI) / 0.6;
  const tick = (now) => {
    const t = Math.min(ms, now - t0) / 1000;
    if (t <= 0) return requestAnimationFrame(tick);
    const v = t * 1000 >= ms ? 1 : 1 - (1 + w * t) * Math.exp(-w * t);
    show(to * v);
    if (v < 1) requestAnimationFrame(tick);
  };
  requestAnimationFrame(tick);
}

/** Text in die Zwischenablage; false, wenn der Browser es nicht erlaubt */
export async function copyText(text) {
  try {
    await navigator.clipboard.writeText(text);
    return true;
  } catch {
    const t = h('<textarea class="vh" readonly></textarea>');
    t.value = text;
    ($$('dialog[open]').pop() || document.body).append(t);
    t.select();
    let ok = false;
    try {
      ok = document.execCommand('copy');
    } catch {
      /* nicht erlaubt */
    }
    t.remove();
    return ok;
  }
}
