// Zustand der App und alle Aktionen – Gegenstück zu ios/Kopfkapital/Store.swift
import { NODES, UNITS } from './curriculum/index.js';
import * as St from './state.js';
import * as L from './lesson.js';
import * as Saved from './saved.js';
import { Sync } from './sync.js';
import { pushCloud } from './cloud.js';
import { NEWS, VERSION, newsSince } from './news.js';
import { setSound, setHaptics } from './sound.js';
import { shutSheets, toast, TEST } from './ui.js';
import { dayStr } from './util.js';
import { loadLang, saveLang, tr } from './i18n.js';

/** Auswahl fürs eigene Training: bleibt auf diesem Gerät, der Lernstand soll davon nicht wachsen */
const CUSTOM = 'kopfkapital.training';
function loadCustom() {
  try {
    return JSON.parse(localStorage.getItem(CUSTOM));
  } catch {
    return null;
  }
}

export const store = {
  S: St.loadLocal(),
  /** Zuletzt gestartetes eigenes Training (vor dem Benutzen mit readChoice prüfen) */
  custom: loadCustom(),
  tab: 'learn',
  /** null | {name:'onboarding'} | {name:'card', id, intro} | {name:'lesson'} | {name:'results'} | {name:'news', list} */
  screen: null,
  lesson: null,
  /** Unterbrochene Lektion aus dem Speicher, die sich fortsetzen lässt (siehe unfinished) */
  saved: Saved.load(),
  flow: [],
  /** Zählt mit jeder Änderung des Lernstands hoch: Ansichten rechnen nur neu, wenn sich etwas getan hat */
  rev: 0,
  today: dayStr(),
  localOK: true,
};

const listeners = new Set();
/** fn(art): 'state' | 'screen' | 'tab' | 'sync' | 'lang' */
export const listen = (fn) => listeners.add(fn);
const emit = (what) => listeners.forEach((fn) => fn(what));

let afterCard = null;

// ---------- Speichern ----------
export const sync = new Sync({
  get: () => store.S,
  apply: (s) => {
    store.S = s;
    keep();
    settleOnboarding();
  },
  onChange: () => emit('sync'),
  // Erst beim Benutzen zugreifen: Blockiert Safari alle Cookies, wirft schon das Wort localStorage, und die App startete nicht
  storage: { getItem: (k) => localStorage.getItem(k), setItem: (k, v) => localStorage.setItem(k, v), removeItem: (k) => localStorage.removeItem(k) },
});

function keep() {
  store.localOK = St.saveLocal(store.S);
  applySettings();
  store.rev++;
  emit('state');
}

export function commit(now = Date.now()) {
  store.S.updatedAt = now;
  save();
}

function save() {
  keep();
  pushCloud();
  sync.soon();
}

export function applySettings() {
  setSound(store.S.settings.sound);
  setHaptics(store.S.settings.haptics);
}

/** Stand aus einem anderen Fenster derselben App oder aus dem Claude-Konto einarbeiten */
export function absorb(remote) {
  store.S = St.merge(store.S, remote);
  keep();
  settleOnboarding();
}

/** Ein anderes Fenster hat gespeichert */
export function reload() {
  const s = St.loadLocal();
  // Dort fortgesetzt und beendet? Dann ist sie auch hier weg
  if (store.saved) store.saved = Saved.load();
  if (St.toJSON(s) === St.toJSON(store.S)) return;
  store.S = s;
  applySettings();
  store.rev++;
  emit('state');
  settleOnboarding();
}

/** Beim ersten Abgleich kommt ein fertiger Lernstand: Der Einstieg ist dann überflüssig. Woanders zurückgesetzt: Er beginnt neu. */
function settleOnboarding() {
  if (store.S.onboarded) at('onboarding') && show(null);
  else if (!store.screen) startOnboarding();
}

/** Mitternacht vorbei? Dann gelten Tagesziel und Serie neu. */
export function refreshDay() {
  const t = dayStr();
  if (t !== store.today) {
    store.today = t;
    store.rev++;
    emit('state');
  }
  // Das Angebot „Weitermachen?“ vom Vorabend läuft mitten am Tag ab
  if (store.saved && !unfinished()) dropLesson();
}

// ---------- Bildschirme ----------
function show(screen) {
  // Während der Lektion auf dem anderen Gerät zurückgesetzt: danach beginnt der Einstieg
  if (!screen && !store.S.onboarded) screen = { name: 'onboarding' };
  store.screen = screen;
  if (screen) shutSheets();
  emit('screen');
}
const at = (name) => store.screen?.name === name;

export function selectTab(tab) {
  store.tab = tab;
  emit('tab');
}

// ---------- Lektionen starten ----------
function open(l) {
  // Doppeltipp: eine laufende Lektion nicht durch eine neue ersetzen
  if (!l || !l.items.length || at('lesson')) return;
  store.lesson = l;
  show({ name: 'lesson' });
}

/** Knoten im Lernpfad starten (aktuelle Lektion oder Tresor) */
export function startNode(k) {
  const n = NODES[k];
  if (!n) return;
  if (n.type === 'review') open(L.reviewLesson(n.unit));
  else startSkill(n.skill);
}

export function startSkill(id) {
  const go = () => open(L.skillLesson(id, store.S));
  if (store.S.skills[id]?.seen) go();
  else showCard(id, { intro: true, then: go });
}
export const startReview = (u) => open(L.reviewLesson(u));
export const practice = (id) => open(L.practiceLesson(id, store.S));
export const startJump = (target, from = St.currentUnit(store.S)) => open(L.jumpLesson(target, from));
export const startDaily = () => open(L.dailyLesson(store.S));
const blitzMs = TEST ? Number(new URLSearchParams(location.search).get('blitz')) || L.BLITZ_MS : L.BLITZ_MS;
export const startBlitz = () => open(L.blitzLesson(store.S, { ms: blitzMs }));
export const startExam = () => open(L.examLesson(store.S));
export const startMistakes = () => open(L.mistakesLesson(store.S));

/** Eigenes Training starten und die Auswahl für „Nochmal starten“ merken */
export function startCustom(choice) {
  const l = L.customLesson(store.S, choice);
  if (!l || at('lesson')) return;
  store.custom = choice;
  store.rev++; // der Tab zeigt die Auswahl, auch wenn die Lektion abgebrochen wird
  try {
    localStorage.setItem(CUSTOM, JSON.stringify(choice));
  } catch {
    /* gilt dann bis zum Neuladen */
  }
  open(l);
}

/** Schnellstart über die Kurzbefehle am App-Symbol (?start=…) */
export function quickStart(what) {
  if (!store.S.onboarded || store.screen) return;
  if (what === 'next' && unfinished()) resumeLesson();
  else if (what === 'next') St.currentNode(store.S) < NODES.length ? startNode(St.currentNode(store.S)) : toast(tr('Du hast alle Lektionen geschafft'));
  else if (what === 'daily' || what === 'blitz') {
    if (!St.startedSkills(store.S).length) toast(tr('Schließe erst eine Lektion ab'));
    else what === 'daily' ? startDaily() : startBlitz();
  } else if (what === 'mistakes') St.openMistakes(store.S) ? startMistakes() : toast(tr('Keine Fehler offen'));
}

// ---------- Unterbrochene Lektion ----------
// Es gibt einen Platz im Speicher. Solange store.saved gesetzt ist, liegt dort die unterbrochene Lektion; mit der ersten
// Antwort gehört er der laufenden.

/** Angebot „Weitermachen?“ (null: keins oder nicht mehr gültig) */
export const unfinished = () => (store.saved && Saved.valid(store.saved, store.S) ? store.saved : null);

/** Laufende Lektion sichern: nach jeder Antwort, nach einem Tipp und wenn die App in den Hintergrund geht */
export function keepLesson() {
  if (!at('lesson') || !Saved.resumable(store.lesson)) return;
  store.saved = null;
  Saved.keep(store.lesson, store.S);
}

export function resumeLesson() {
  if (at('lesson')) return;
  store.saved = Saved.load(); // in einem anderen Fenster kann sie weitergegangen oder verworfen sein
  const s = unfinished();
  if (!s) return dropLesson();
  store.saved = null;
  store.rev++;
  open(Saved.resume(s));
}

/** Gesicherte Lektion verwerfen */
export function dropLesson() {
  store.saved = null;
  Saved.clear();
  store.rev++;
  emit('state');
}

// ---------- Lernkarte ----------
export function showCard(id, { intro = false, then = null } = {}) {
  afterCard = then;
  show({ name: 'card', id, intro });
}

/** „Los geht’s“ auf der Lernkarte: Karte gilt als gelesen, dann geht es weiter (meist in die Lektion). */
export function cardGo() {
  // Nur solange die Karte offen ist – ein zweiter Tipp darf die gerade gestartete Lektion nicht schließen
  if (!at('card')) return;
  const { id } = store.screen;
  const next = afterCard;
  afterCard = null;
  const k = (store.S.skills[id] ??= St.newSkill());
  if (!k.seen) {
    k.seen = true;
    commit();
  }
  if (next) next();
  else show(null);
}

export function closeCard() {
  if (!at('card')) return;
  afterCard = null;
  show(null);
}

// ---------- Lektion beenden ----------
export function quitLesson() {
  // Läuft die Blitzrunde ab, während noch gefragt wird, bleibt das Ergebnis stehen
  if (!at('lesson')) return;
  if (!store.saved) dropLesson();
  show(null);
}

export function finishLesson() {
  if (!at('lesson')) return;
  const r = store.lesson.finish(store.S, Date.now());
  store.today = r.today;
  if (!store.saved) Saved.clear();
  save();
  store.flow = [
    { type: 'result', r },
    ...(r.streakStarted ? [{ type: 'streak', r }] : []),
    ...(r.goalReached ? [{ type: 'goal', r }] : []),
    ...(r.questsDone ? [{ type: 'quests', r }] : []),
    ...r.achievements.map((a) => ({ type: 'achievement', a })),
  ];
  show({ name: 'results' });
}

/** Nächster Bildschirm nach der Lektion */
export function nextFlow() {
  if (!at('results')) return;
  if (store.flow.length > 1) {
    store.flow.shift();
    show({ name: 'results' });
  } else show(null);
}

// ---------- Was ist neu? ----------
const NEWS_KEY = 'kopfkapital-news'; // zuletzt gesehene Version, nur auf diesem Gerät: Jedes bekommt sein Update selbst

/** Beim Start: Nach einem Update einmal zeigen, was neu ist. Wer gerade erst anfängt, braucht das nicht. */
export function checkNews() {
  let seen;
  try {
    seen = localStorage.getItem(NEWS_KEY);
  } catch {
    return; // Ohne Speicher käme der Hinweis bei jedem Start
  }
  if (!store.S.onboarded) return newsSeen();
  if (TEST && !seen) return;
  const list = newsSince(seen);
  if (list.length && !store.screen) show({ name: 'news', list });
}
function newsSeen() {
  try {
    localStorage.setItem(NEWS_KEY, VERSION);
  } catch {
    /* kein Speicher */
  }
}
/** Aus dem Profil: alle Versionen */
export const showNews = () => show({ name: 'news', list: NEWS });
export function closeNews() {
  if (!at('news')) return;
  newsSeen();
  show(null);
}

// ---------- Einstellungen & Sicherung ----------
export function setSetting(name, value) {
  if (store.S.settings[name] === value) return;
  store.S.settings[name] = value;
  commit();
}

/** Sprache der Oberfläche wechseln (gilt für dieses Gerät) */
export async function changeLang(id) {
  try {
    await loadLang(id);
  } catch {
    return toast(tr('Die Sprache konnte nicht geladen werden – bist du online?'), { warn: true });
  }
  saveLang(id);
  emit('lang');
}

export function startOnboarding() {
  show({ name: 'onboarding' });
}

/** Einstieg abschließen und direkt mit der ersten Lektion (oder dem Einstufungstest) loslegen */
export function finishOnboarding(goal, target) {
  if (!at('onboarding')) return;
  store.S.settings.goal = goal;
  store.S.onboarded = true;
  commit();
  selectTab('learn');
  if (target) startJump(target, 0);
  else startNode(St.currentNode(store.S));
  if (at('onboarding')) show(null);
}

/** Sicherungscode einspielen (wird mit dem aktuellen Stand zusammengeführt). Ungültiger Code: Error mit Text. */
export function restore(code) {
  const imp = St.importCode(code);
  imp.resetAt = 0;
  imp.updatedAt = Math.max(imp.updatedAt, store.S.resetAt + 1);
  store.S = St.merge(store.S, imp);
  store.S.onboarded = true;
  dropLesson();
  commit();
  settleOnboarding();
}

export function resetAll() {
  const s = St.defaultState();
  s.resetAt = Date.now();
  s.settings = { ...store.S.settings, goal: 20 };
  store.S = s;
  dropLesson();
  commit();
  selectTab('learn');
  startOnboarding();
}

export const unitName = (u) => UNITS[u]?.title;
