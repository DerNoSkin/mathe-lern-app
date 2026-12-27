// Kopfkapital – Start der Web-App: Kopfzeile, Tab-Leiste, Vollbilder und Abgleich.
// Aufbau und Verhalten wie in der iPhone-App (ios/Kopfkapital); beide laufen getrennt und gleichen nur den Lernstand ab.
import { store, listen, applySettings, selectTab, startOnboarding, quickStart, sync, absorb, reload, refreshDay, checkNews } from './store.js';
import * as St from './state.js';
import { initCloud, pushCloud } from './cloud.js';
import { $, $$, h, after, arc, play, reduced, STILL, TEST, toast } from './ui.js';
import { icon, taler } from './icons.js';
import { unlockAudio, sleepAudio, haptic } from './sound.js';
import { pathView } from './views/path.js';
import { trainView } from './views/train.js';
import { knowView } from './views/know.js';
import { statsView } from './views/stats.js';
import { profileView } from './views/profile.js';
import { lessonView } from './views/lesson.js';
import { cardView } from './views/card.js';
import { resultsView } from './views/results.js';
import { onboardingView } from './views/onboarding.js';
import { newsView } from './views/news.js';
import { tr, T, count, lang, firstLang, loadLang, missing } from './i18n.js';

const TABS = [
  ['learn', T('Lernen'), 'map', pathView],
  ['train', T('Training'), 'dumbbell', trainView],
  ['know', T('Wissen'), 'book', knowView],
  ['stats', T('Statistik'), 'bars', statsView],
  ['profile', T('Profil'), 'user', profileView],
];
const cover = $('#cover');
document.documentElement.classList.toggle('still', STILL);

// ---------- Kopfzeile ----------
$('#top').innerHTML = `${taler('happy', 32, { mini: true })}<b role="heading" aria-level="1"></b>
  <button id="streak" class="chip press" data-top><span>${icon('flame')}<span class="num"></span></span></button>
  <button id="goal" class="chip press" data-top><span><svg class="goalring" viewBox="0 0 22 22" aria-hidden="true"><circle cx="11" cy="11" r="9.25"/>${arc(9.25, 11, 0, 'v')}<circle class="dot" cx="11" cy="11" r="4.600"/></svg><span class="num"></span><small></small></span></button>`;
let shownStreak = null;
function topBar() {
  const S = store.S;
  const st = St.streak(S, store.today);
  const x = St.todayXP(S, store.today);
  const g = S.settings.goal;
  const s = $('#streak');
  const lit = x > 0;
  s.classList.toggle('lit', lit);
  s.setAttribute('aria-label', tr('Lernserie: %a', count(st, 'Tag', 'Tage')));
  $('.num', s).textContent = st;
  if (shownStreak !== null && st > shownStreak && !reduced()) play(s, 'hop', 520);
  shownStreak = st;
  const c = $('#goal');
  const done = Math.min(1, x / g);
  c.setAttribute('aria-label', tr(`Heute ${x} von ${g} XP`));
  $('.num', c).textContent = x;
  $('small', c).textContent = `/${g} XP`;
  const v = $('.v', c);
  v.style.strokeDasharray = `${done} 1`;
  v.style.opacity = done > 0 ? 1 : 0;
  const title = $('#top b');
  title.textContent = store.tab === 'learn' ? views.learn.title() : 'Kopfkapital';
  // Passt der Titel nicht ganz neben Serie und Tagesziel, wird er kleiner statt abgeschnitten
  const goal = $('small', c);
  goal.hidden = false;
  const text = document.createRange();
  text.selectNodeContents(title);
  for (let px = 19; px >= 11; px--) {
    title.style.fontSize = `${px}px`;
    // Genau messen: scrollWidth ist gerundet, und schon ein Bruchteil zu viel kürzt den Titel
    if (text.getBoundingClientRect().width <= title.getBoundingClientRect().width) break;
    if (px === 15) goal.hidden = true; // notfalls ohne „/20 XP“
  }
}

// ---------- Tabs ----------
const main = $('#view');
let pages = {};
let views = {};
const tabs = $('#tabs');
let seen = {}; // Tab → Stand (rev), den er zeigt
const scrolled = {};
let current = null;

/** Leiste und Tabs in der aktuellen Sprache aufbauen */
function build() {
  document.documentElement.lang = lang;
  document.title = tr('Kopfkapital Rechentrainer');
  tabs.setAttribute('aria-label', tr('Hauptmenü'));
  tabs.innerHTML = `<i id="lens"></i>${TABS.map(([id, name, ic]) => `<button role="tab" id="t-${id}" aria-controls="p-${id}" aria-selected="false" data-tab="${id}">${icon(ic)}${tr(name)}</button>`).join('')}`;
  pages = {};
  views = {};
  seen = {};
  current = null;
  main.replaceChildren();
  for (const [id, name, , make] of TABS) {
    pages[id] = h(`<section class="page" id="p-${id}" role="tabpanel" aria-label="${tr(name)}" hidden></section>`);
    main.append(pages[id]);
    views[id] = make(pages[id]);
  }
}

/** Sprache gewechselt: alles neu aufbauen, man bleibt, wo man ist */
function rebuild() {
  if (current) scrolled[current] = pages[current].scrollTop;
  delete scrolled.learn; // der Lernpfad sucht seine Stelle selbst
  build();
  openTab(false);
  if (store.screen) showScreen(true);
}

/** Sichtbaren Tab auffrischen. Er rechnet nur, wenn sich seit dem letzten Mal etwas geändert hat. */
function refresh() {
  const id = store.tab;
  if (seen[id] === store.rev) return;
  const first = seen[id] === undefined;
  seen[id] = store.rev;
  if (id === 'learn') first ? 0 : views.learn.update();
  else {
    const top = pages[id].scrollTop;
    views[id].render();
    pages[id].scrollTop = top;
  }
}

function openTab(fresh = true) {
  const id = store.tab;
  if (current === id) return;
  if (current) {
    scrolled[current] = pages[current].scrollTop;
    pages[current].hidden = true;
  }
  current = id;
  main.dataset.tab = id; // die Leiste der Tagesaufgaben gehört nur zum Lernpfad
  const page = pages[id];
  const first = seen[id] === undefined;
  page.hidden = false;
  if (first && fresh && !STILL) {
    page.classList.add('first');
    after(1300, () => page.classList.remove('first'));
  }
  refresh();
  page.scrollTop = scrolled[id] || 0;
  if (id === 'learn') views.learn.open();
  views[id].opened?.();
  for (const b of $$('button', tabs)) b.setAttribute('aria-selected', b.dataset.tab === id);
  tabs.style.setProperty('--k', TABS.findIndex(([t]) => t === id));
  topBar();
}

tabs.addEventListener('click', (e) => {
  const b = e.target.closest('[data-tab]');
  if (!b) return;
  if (b.dataset.tab === store.tab) {
    // Nochmal auf denselben Tab: nach oben (im Lernpfad zur aktuellen Lektion)
    if (store.tab === 'learn') views.learn.home();
    else pages[store.tab].scrollTo({ top: 0, behavior: reduced() ? 'instant' : 'smooth' });
    return;
  }
  haptic.selection();
  selectTab(b.dataset.tab);
});
$('#top').addEventListener('click', (e) => e.target.closest('[data-top]') && selectTab('profile'));

// ---------- Vollbilder ----------
const MAKE = { lesson: lessonView, card: cardView, results: resultsView, onboarding: onboardingView, news: newsView };
let screen = null; // { el, start, stop }
let opener = null; // hatte vor dem Vollbild den Fokus und bekommt ihn danach zurück
let returning = 0;
/** swap: dasselbe Vollbild in einer anderen Sprache, ohne Bewegung */
function showScreen(swap = false) {
  const want = store.screen;
  const old = screen;
  clearTimeout(returning);
  if (!want) {
    if (!old) return;
    screen = null;
    old.stop();
    old.el.setAttribute('inert', '');
    $('#app').removeAttribute('inert');
    if (!opener?.matches('input, textarea')) opener?.focus({ preventScroll: true }); // ein Suchfeld klappte die Tastatur wieder auf
    cover.classList.add('leaving');
    const el = old.el;
    after(reduced() ? 0 : 200, () => {
      el.remove();
      if (screen) return;
      cover.hidden = true;
      cover.classList.remove('leaving');
    });
    // Kurz warten, bis das Vollbild weg ist: Dann füllen sich Ring und Pfad sichtbar
    returning = after(reduced() ? 0 : 450, () => {
      refresh();
      topBar();
    });
    return;
  }
  if (!old) opener = document.activeElement;
  const next = MAKE[want.name](want);
  screen = next;
  cover.hidden = false;
  cover.classList.remove('leaving');
  cover.append(next.el);
  $('#app').setAttribute('inert', '');
  if (old) {
    old.stop();
    old.el.setAttribute('inert', '');
    if (swap || reduced()) old.el.remove();
    else {
      old.el.classList.add('pull');
      next.el.classList.add('push');
      after(620, () => {
        old.el.remove();
        next.el.classList.remove('push');
      });
    }
  } else if (!reduced()) {
    next.el.classList.add('in');
    after(300, () => next.el.classList.remove('in'));
  }
  next.start(next.el);
}

listen((what) => {
  if (what === 'screen') showScreen();
  else if (what === 'tab') openTab();
  else if (what === 'lang') rebuild();
  else if (what === 'state') {
    // Unter dem Vollbild bleibt alles stehen, damit der Fortschritt beim Zurückkehren sichtbar wächst
    if (!store.screen) {
      refresh();
      topBar();
    }
    if (!store.localOK) toast(tr('Der Fortschritt konnte nicht gespeichert werden – ist der Speicher voll?'), { warn: true });
  } else if (what === 'sync' && store.tab === 'profile' && !store.screen) views.profile.syncChanged();
});

// ---------- Start ----------
async function start() {
  try {
    await loadLang(firstLang(store.S.onboarded));
  } catch {
    /* Wörterbuch nicht erreichbar: dann eben auf Deutsch */
  }
  applySettings();
  build();
  openTab();
  if (!store.S.onboarded) startOnboarding();

  const query = new URLSearchParams(location.search);
  if (query.has('start')) {
    // Kurzbefehl am App-Symbol: einmal ausführen, nicht bei jedem Neuladen
    quickStart(query.get('start'));
    query.delete('start');
    history.replaceState(null, '', location.pathname + (String(query) && '?' + query));
  } else checkNews();

  for (const e of ['pointerdown', 'keydown']) addEventListener(e, unlockAudio, { once: true, capture: true });
  document.addEventListener('visibilitychange', () => {
    if (document.visibilityState === 'hidden') {
      sleepAudio();
      pushCloud();
      sync.flush();
      return;
    }
    refreshDay();
    sync.run();
  });
  addEventListener('online', () => sync.run());
  addEventListener('storage', (e) => e.key === St.KEY && reload());
  let sizeTimer = 0;
  let lastWidth = innerWidth;
  addEventListener('resize', () => {
    if (innerWidth === lastWidth) return;
    lastWidth = innerWidth;
    clearTimeout(sizeTimer);
    sizeTimer = setTimeout(() => {
      views.stats.resize();
      views.profile.resize();
    }, 150);
  });
  // Über Mitternacht offen: Tagesziel und Serie gelten für den neuen Tag
  function midnight() {
    const n = new Date();
    setTimeout(() => {
      refreshDay();
      midnight();
    }, new Date(n.getFullYear(), n.getMonth(), n.getDate() + 1, 0, 0, 1) - n);
  }
  midnight();

  sync.run();
  initCloud({ get: () => store.S, apply: absorb, onStatus() {} });
  // Safari löscht sonst nach längerer Pause gespeicherte Daten
  navigator.storage?.persist?.().catch(() => {});

  // Offline-Betrieb. Eine neue Version gilt ab dem nächsten Start; liegt die App im Hintergrund, lädt sie sich dort neu.
  if ('serviceWorker' in navigator && location.protocol !== 'file:' && window.top === window && !TEST) {
    const had = !!navigator.serviceWorker.controller;
    let fresh = false;
    navigator.serviceWorker.addEventListener('controllerchange', () => (fresh = had));
    navigator.serviceWorker
      .register('sw.js', { updateViaCache: 'none' })
      .then((reg) =>
        document.addEventListener('visibilitychange', () => {
          if (document.visibilityState === 'visible') reg.update().catch(() => {});
          else if (fresh && !store.screen && !sync.running && !$('dialog[open]')) location.reload();
        }),
      )
      .catch(() => {});
  }
  if (TEST) window.kk = { store, St, sync, selectTab, quickStart, missing };
}
start();
