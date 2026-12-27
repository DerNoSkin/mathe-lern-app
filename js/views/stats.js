// Statistik: Kennzahlen, Verläufe, Fortschritt mit Prognose, Verbesserung, Stärken und Schwächen, Kalender, Rekorde
import { store, practice, selectTab } from '../store.js';
import * as T from '../stats.js';
import { HISTORY } from '../state.js';
import { grade } from '../lesson.js';
import { $, $$, arc, meter, section, UNIT_VARS } from '../ui.js';
import { icon, taler } from '../icons.js';
import { haptic } from '../sound.js';
import { lastWeek } from '../week.js';
import { openWeek, weekSpan } from './week.js';
import { chartCard, niceTop, plot, selection } from './charts.js';
import { esc, fmt, wholePercent, plural } from '../util.js';
import { tr, T as mark, num, count, duration, seconds, shortDate, shortDateYear, longDate, dayName, dayShort, monthName } from '../i18n.js';

const NB = '\u00a0';
export const pct = (v) => tr(`${wholePercent(v)}${NB}%`);
/** Höchstens eine Nachkommastelle: 2.0 → "2", 2.46 → "2,5" */
const one = (v) => fmt(Math.round(v * 10) / 10);
/** "18.12." – mit Jahr, wenn es nicht das laufende ist */
const shortDay = (d, today) => (d.slice(0, 4) === today.slice(0, 4) ? shortDate(d) : shortDateYear(d));
const span = (a, b, today) => (a === b ? shortDay(a, today) : `${shortDay(a, today)}–${shortDay(b, today)}`);

function inTime(days) {
  if (days <= 1) return tr('in 1 Tag');
  if (days < 14) return tr(`in ${days} Tagen`);
  if (days < 60) return tr(`in ${Math.round(days / 7)} Wochen`);
  if (days < 730) return tr(`in ${Math.round(days / 30.4)} Monaten`);
  return tr(`in ${one(days / 365)} Jahren`);
}

// ---------- Veränderung gegenüber davor ----------
const same = () => ({ text: tr('wie davor'), spoken: tr('gleich wie davor'), dir: 0, good: null });
export const delta = {
  /** Menge: mehr ist gut, weniger nur neutral */
  amount(now, before, show) {
    if (before === null || before === undefined) return null;
    const d = now - before;
    if (!d) return same();
    const t = show(Math.abs(d));
    return { text: (d > 0 ? '+' : '−') + t, spoken: d > 0 ? tr('%a mehr als davor', t) : tr('%a weniger als davor', t), dir: Math.sign(d), good: d > 0 ? true : null };
  },
  /** Aus den gerundeten Prozentwerten, damit „65 % → 87 %“ auch „+22 Pkt.“ ergibt */
  accuracy(now, before) {
    if (now == null || before == null) return null;
    const d = wholePercent(now) - wholePercent(before);
    if (!d) return same();
    return { text: (d > 0 ? '+' : '−') + tr(`${Math.abs(d)} Pkt.`), spoken: d > 0 ? tr(`${Math.abs(d)} Prozentpunkte besser als davor`) : tr(`${Math.abs(d)} Prozentpunkte schlechter als davor`), dir: Math.sign(d), good: d > 0 };
  },
  /** Antwortzeit in Zehntelsekunden, wie angezeigt: weniger ist besser */
  speed(now, before) {
    if (now == null || before == null) return null;
    const d = (Math.round(now / 100) - Math.round(before / 100)) * 100;
    if (!d) return same();
    const t = seconds(Math.abs(d));
    return { text: (d > 0 ? '+' : '−') + t, spoken: d < 0 ? tr('%a schneller als davor', t) : tr('%a langsamer als davor', t), dir: Math.sign(d), good: d < 0 };
  },
};
const chip = (d) => (d ? `<span class="delta${d.good === true ? ' good' : d.good === false ? ' bad' : ''}">${icon(d.dir > 0 ? 'up' : d.dir < 0 ? 'fall' : 'equal')}${esc(d.text)}</span>` : '');

export const tile = (label, ic, value, { d = null, sub = '', tint = '--pri', small = false } = {}) =>
  `<div class="tile${small ? ' small' : ''}" role="img" aria-label="${esc(`${label}: ${value}, ${d?.spoken ?? sub}`)}"><div class="l"><span style="color:var(${tint})">${ic}</span>${label}</div><div class="v">${esc(value)}</div><div class="s">${d ? chip(d) : esc(sub)}</div></div>`;

/** Zu lange Werte schrumpfen, statt abgeschnitten zu werden */
export function fitTiles(root) {
  for (const v of $$('.tile .v', root)) {
    const size = v.closest('.small') ? 20 : 24;
    v.style.fontSize = '';
    if (v.scrollWidth > v.clientWidth) v.style.fontSize = `${Math.max(13, Math.floor((size * v.clientWidth) / v.scrollWidth))}px`;
  }
}

function kpis(sum, range, today) {
  const { now: n, before: b } = sum;
  const hint = range === 'all' ? tr('Alles seit deinem Start am %a.', longDate(sum.from)) : b ? tr(`Pfeile: Vergleich mit den ${range === 'month' ? 30 : 7} Tagen davor.`) : tr('Vergleich mit davor: sobald du länger dabei bist.');
  const sec = (ms) => Math.floor(ms / 1000);
  return `<div class="tiles">
      ${tile(tr('Lernzeit'), icon('clock'), duration(n.ms), { d: delta.amount(sec(n.ms), b && sec(b.ms), (s) => duration(s * 1000)), sub: n.activeDays ? tr('Ø %a pro Lerntag', duration(Math.floor(n.ms / n.activeDays))) : tr('nicht gelernt') })}
      ${tile(tr('Aufgaben'), icon('tasks'), num(n.answers), { d: delta.amount(n.answers, b?.answers, num), sub: tr(`${fmt(n.correct)} richtig`) })}
      ${tile(tr('Trefferquote'), icon('target'), n.accuracy == null ? '–' : pct(n.accuracy), { d: delta.accuracy(n.accuracy, b?.accuracy), sub: tr('aller Antworten') })}
      ${tile(tr('Ø Antwortzeit'), icon('timer'), n.avgMs == null ? '–' : seconds(n.avgMs), { d: delta.speed(n.avgMs, b?.avgMs), sub: tr('pro Aufgabe') })}
      ${tile(tr('Lektionen'), icon('lessons'), num(n.lessons), { d: delta.amount(n.lessons, b?.lessons, num), sub: tr(`${fmt(n.path)} im Lernpfad`) })}
      ${tile(tr('Lerntage'), icon('calendar'), tr(`${n.activeDays} von ${n.days}`), { d: delta.amount(n.activeDays, b?.activeDays, String), sub: tr('seit %a', shortDay(sum.from, today)) })}
    </div><p class="small" style="margin-top:8px">${hint}</p>`;
}

// ---------- Fortschritt ----------
const LEVEL = [mark('Noch offen'), mark('Stufe 1'), mark('Stufe 2'), mark('Gemeistert')];
function progress(S, today) {
  const p = T.pathStats(S);
  const f = T.forecast(S, today);
  let text = '';
  if (f) {
    const when = tr('%a (etwa am %b)', inTime(f.calendarDays), longDate(f.finish));
    const lessons = one(f.perDay);
    const days = one(f.daysPerWeek);
    text = f.measured
      ? tr('Bei deinem Tempo – Ø %a %b pro Woche – bist du %c durch.', lessons === '1' ? tr('1 Lektion') : tr(`${lessons} Lektionen`), days === '1' ? tr('an 1 Tag') : tr(`an ${days} Tagen`), when)
      : tr(`Mit deinem Tagesziel von ${S.settings.goal} XP (etwa ${plural(f.perDay, 'Lektion', 'Lektionen')} am Tag) bist du %a durch.`, when);
  }
  return `<div class="card roomy e" style="--i:4">
    <div class="progress"><span class="donut"><svg viewBox="0 0 94 94" aria-hidden="true"><circle cx="47" cy="47" r="42"/>${arc(42, 47, p.fraction, 'v')}</svg>${pct(p.fraction)}</span>
      <div><h3>${tr('Lernpfad')}</h3><p>${tr(`${p.lessonsDone} von ${p.lessonsTotal} Lektionen`)}</p><span class="small">${tr(`${p.unitsDone} von ${p.unitsTotal} Einheiten`)} · ${tr(`${p.mastered} von ${p.skillsTotal} Themen gemeistert`)}</span></div></div>
    <p class="sub" style="margin-top:14px">${tr('Themen nach Stufe')}</p>
    <div class="levels" aria-hidden="true">${p.levels.map((n, i) => (n ? `<i class="lv${i}" style="flex:${n}"></i>` : '')).join('')}</div>
    <div class="legend">${p.levels.map((n, i) => `<span><i class="lv${i}"></i>${tr(LEVEL[i])}: ${n}</span>`).join('')}</div>
    <div class="divider" style="margin:14px 0"></div>
    <div class="fc">${icon(f ? 'finish' : 'trophy', f ? '' : 'trophy')}<div><h3>${f ? tr(`Noch ${plural(f.remaining, 'Lektion', 'Lektionen')}`) : tr('Lernpfad geschafft!')}</h3><p>${f ? text : tr('Du hast alle Einheiten abgeschlossen. Im Training bleibt dein Kopfkapital frisch.')}</p></div></div>
  </div>`;
}

const note = (ic, text) => `<div class="card roomy e"><div class="note">${icon(ic)}<p>${text}</p></div></div>`;

function improvement(S, today, all) {
  const o = T.improvement(S);
  const trends = T.skillTrends(S);
  if (!o && !trends.length) return note('chart', tr('Sobald du mehr gerechnet hast, siehst du hier, wie du dich verbesserst: Anfang gegen jetzt, insgesamt und pro Thema.'));
  const cmp = (title, a, b, d, show) => `<div role="img" aria-label="${tr('%a: anfangs %b, jetzt %c', title, a == null ? tr('unbekannt') : show(a), b == null ? tr('unbekannt') : show(b))}${d ? `, ${d.spoken}` : ''}"><small>${title}</small><p>${a == null ? '–' : show(a)}${icon('arrow')}<b>${b == null ? '–' : show(b)}</b></p>${chip(d)}</div>`;
  const verdict = (t) => (t.score > 2 ? { text: tr('besser'), dir: 1, good: true } : t.score < -2 ? { text: tr('schwächer'), dir: -1, good: false } : { text: tr('stabil'), dir: 0, good: null });
  return `<div class="card roomy e">
    ${o ? `<h3 class="h">${tr('Anfang gegen jetzt')}</h3><div class="compare">${cmp(tr('Trefferquote'), o.early.accuracy, o.recent.accuracy, delta.accuracy(o.recent.accuracy, o.early.accuracy), pct)}${cmp(tr('Ø Antwortzeit'), o.early.avgMs, o.recent.avgMs, delta.speed(o.recent.avgMs, o.early.avgMs), seconds)}</div>
      <p class="small" style="font-size:12px">${tr('Anfang: %a · jetzt: %b', span(o.earlyFrom, o.earlyTo, today), span(o.recentFrom, o.recentTo, today))}</p>` : ''}
    ${trends.length ? `${o ? '<div class="divider"></div>' : ''}<p class="small">${tr(`Pro Thema: die ersten gegen die letzten ${HISTORY} Antworten`)}</p>
      ${(all ? trends : trends.slice(0, 4)).map((t) => `<div class="item u" style="${UNIT_VARS[t.unit]}"><i></i><span><b>${esc(tr(t.title))}</b>${pct(t.early.acc)} → ${pct(t.recent.acc)} · ${seconds(t.early.ms)} → ${seconds(t.recent.ms)}</span>${chip(verdict(t))}</div>`).join('')}
      ${trends.length > 4 ? `<button class="link press" style="font-size:15px" data-a="trends">${all ? tr('Weniger anzeigen') : tr(`Alle ${trends.length} Themen anzeigen`)}</button>` : ''}` : ''}
  </div>`;
}

function skills(S) {
  const strong = T.strengths(S, 3);
  const weak = T.weaknesses(S, 3);
  if (!strong.length && !weak.length) return note('scope', tr('Beantworte in einem Thema mindestens 8 Aufgaben – dann zeige ich dir hier deine Stärken und Schwächen.'));
  const row = (s, btn) => `<div class="item u" style="${UNIT_VARS[s.unit]}"><i></i><span><b>${esc(tr(s.title))}</b>${s.basis < s.answers ? tr('zuletzt %a richtig', pct(s.acc)) : tr('%a richtig', pct(s.acc))} · ${count(s.answers, 'Aufgabe', 'Aufgaben')}${s.avgMs == null ? '' : ` · Ø${NB}${seconds(s.avgMs)}`}</span>${btn ? `<button class="press" data-skill="${s.id}" aria-label="${tr('%a üben', esc(tr(s.title)))}">${tr('Üben')}</button>` : ''}</div>`;
  return `<div class="card roomy e">
    ${strong.length ? `<h3 class="gh s">${icon('star')}${tr('Deine Stärken')}</h3>${strong.map((s) => row(s)).join('')}` : ''}
    ${strong.length && weak.length ? '<div class="divider"></div>' : ''}
    ${weak.length ? `<h3 class="gh w">${icon('sync')}${tr('Hier lohnt sich Übung')}</h3>${weak.map((s) => row(s, true)).join('')}` : ''}</div>`;
}

function units(S) {
  const list = T.unitStats(S).filter((u) => u.answers > 0);
  if (!list.length) return '';
  return `${section(tr('Einheiten'), tr('Trefferquote'))}<div class="card roomy e">${list
    .map((u) => `<div class="ustat u" style="${UNIT_VARS[u.id]}"><p><span>${u.id + 1}. ${esc(tr(u.title))}</span><b>${pct(u.acc)}</b></p>${meter(u.acc, 'thin', '--c:var(--ui)')}<small>${count(u.answers, 'Aufgabe', 'Aufgaben')}${u.avgMs == null ? '' : ` · ${tr('Ø %a', seconds(u.avgMs))}`}</small></div>`)
    .join('')}</div>`;
}

// ---------- Kalender ----------
const WEEKS = 16;
function calendarCard(box, S, today) {
  const weeks = T.calendar(S, WEEKS, today);
  const past = weeks.flat().filter((d) => !d.future);
  const learned = past.filter((d) => d.xp > 0).length;
  const goalDays = past.filter((d) => d.level >= 3).length;
  const month = (id) => Number(id.slice(5, 7));
  // Monatsname über der ersten Woche eines Monats (nicht zu dicht am nächsten)
  const label = (w) => {
    const m = month(weeks[w][0].id);
    if (!w) return month(weeks[2][0].id) === m ? monthName(m) : '';
    return month(weeks[w - 1][0].id) !== m ? monthName(m) : '';
  };
  const sel = selection(show);
  box.innerHTML = `<div class="calhead"><b></b><span></span></div>
    <div class="cal" role="img" aria-label="${tr(`Lernkalender: in den letzten ${WEEKS} Wochen an ${plural(learned, 'Tag', 'Tagen')} gelernt, an ${plural(goalDays, 'Tag', 'Tagen')} davon das Tagesziel geschafft.`)}">
      <b></b>${Array.from({ length: 7 }, (_, r) => `<span class="d">${r % 2 ? '' : dayShort(weeks[0][r].id)}</span>`).join('')}
      ${weeks.map((w, i) => `<b>${label(i)}</b>${w.map((d) => `<i data-d="${d.id}" data-l="${d.future ? 0 : d.level}" class="${d.future ? 'future' : ''}${d.id === today ? ' today' : ''}"></i>`).join('')}`).join('')}
    </div>
    <div class="scale"><span>${tr('weniger')}</span>${[0, 1, 2, 3, 4].map((l) => `<i data-l="${l}"></i>`).join('')}<span>${tr('mehr')}</span><span>${tr(`Tagesziel an ${plural(goalDays, 'Tag', 'Tagen')}`)}</span></div>`;
  function show() {
    const d = past.find((x) => x.id === sel.id);
    $('.calhead b', box).textContent = d ? `${dayName(d.id)}, ${shortDay(d.id, today)}` : tr(`Letzte ${WEEKS} Wochen`);
    $('.calhead span', box).textContent = d ? (d.xp ? `${num(d.xp)} XP` : tr('nicht gelernt')) : count(learned, 'Lerntag', 'Lerntage');
    $$('.sel', box).forEach((x) => x.classList.remove('sel'));
    if (d) $(`[data-d="${d.id}"]`, box).classList.add('sel');
  }
  show();
  $('.cal', box).addEventListener('click', (e) => {
    // Auch zwischen den kleinen Kästchen treffen: das nächste Feld zählt
    const r = $('.cal', box).getBoundingClientRect();
    const pitch = (r.width + 3) / (WEEKS + 1);
    const w = Math.floor((e.clientX - r.left) / pitch) - 1;
    const k = Math.floor((e.clientY - r.top - 15) / pitch);
    const d = weeks[w]?.[k];
    if (d && !d.future) sel.pick(d.id);
  });
}

function parts(S) {
  const list = T.dayParts(S);
  const top = Math.max(...list.map((p) => p.lessons));
  if (!top) return '';
  const fav = list.find((p) => p.lessons === top);
  return `${section(tr('Wann du lernst'))}<div class="card roomy e"><h3 class="h">${tr('Du lernst am liebsten %a.', tr(fav.title).toLowerCase())}</h3>${list
    .map((p) => `<div class="part" role="img" aria-label="${tr(p.title)}, ${tr(p.hours)}: ${count(p.lessons, 'Lektion', 'Lektionen')}"><span>${tr(p.title)}<small>${tr(p.hours)}</small></span>${meter(p.lessons / top, `thin${p === fav ? '' : ' pale'}`)}<b>${num(p.lessons)}</b></div>`)
    .join('')}</div>`;
}

function recordTiles(S, today) {
  const r = T.records(S);
  const t = (label, ic, tint, value, day, sub = NB) => tile(label, icon(ic), value, { tint, small: true, sub: day ? tr('am %a', shortDay(day, today)) : sub });
  return `<div class="tiles e">
    ${t(tr('Längste Serie'), 'flame', '--flame', count(r.bestStreak, 'Tag', 'Tage'))}
    ${t(tr('Bester Tag'), 'star', '--gold', r.bestXP ? `${num(r.bestXP.value)} XP` : '–', r.bestXP?.day)}
    ${t(tr('Meiste Aufgaben'), 'tasks', '--pri', r.mostAnswers ? num(r.mostAnswers.value) : '–', r.mostAnswers?.day)}
    ${t(tr('Längste Lernzeit'), 'clock', '--pri', r.longestTime ? duration(r.longestTime.value) : '–', r.longestTime?.day)}
    ${t(tr('Schnellster Tag'), 'hare', '--pri', r.fastestDay ? tr('Ø %a', seconds(r.fastestDay.value)) : '–', r.fastestDay?.day)}
    ${t(tr('Richtig in Folge'), 'seal', '--pri', r.comboBest ? num(r.comboBest) : '–')}
    ${t(tr('Blitz-Rekord'), 'bolt', '--gold', r.blitzBest ? count(r.blitzBest, 'Punkt', 'Punkte') : '–')}
    ${t(tr('Fehlerfrei'), 'sparkles', '--gold', count(r.perfect, 'Lektion', 'Lektionen'))}
    ${t(tr('Probeprüfung'), 'grad', '--pri', r.examBest ? tr(`${r.examBest} Punkte`) : '–', null, r.examBest ? tr(`Note ${grade(r.examBest).n}`) : NB)}
    ${t(tr('Tagesaufgaben'), 'done', '--ok', count(r.questDays, 'Tag', 'Tage'), null, tr('alle drei geschafft'))}
  </div><p class="small">${tr(`Insgesamt %a Lernzeit und ${plural(r.totalAnswers, 'Aufgabe', 'Aufgaben')} an ${plural(r.activeDays, 'Lerntag', 'Lerntagen')}.`, duration(r.totalMs))}</p>`;
}

// ---------- Ansicht ----------
const MIN = [5, 10, 15, 20, 30, 45, 60, 90, 120, 180, 240, 360, 480, 600];
const SEC = [4, 6, 8, 10, 12, 15, 20, 30, 45, 60];

export function statsView(page) {
  let range = 'week';
  let all = false;
  let points = [];
  let sum = null;
  let charts = [];
  let room = 330;
  // Ist der Tab gerade verborgen (die Auswahl läuft ab), gilt die letzte Breite
  const wide = () => (room = page.clientWidth ? page.clientWidth - 62 : room);
  const label = (p) => (range === 'week' && p.current ? tr('Heute') : p.label);

  function time(sel) {
    const list = points.map((p) => ({ id: p.id, label: label(p), now: p.current, v: p.stats.ms / 60000 }));
    const top = niceTop(Math.max(1, ...list.map((p) => p.v)), MIN);
    const name = (m) => (top >= 120 ? tr(`${one(m / 60)} Std.`) : tr(`${fmt(m)} Min.`));
    const s = points.find((p) => p.id === sel);
    return {
      value: duration(s ? s.stats.ms : points.reduce((n, p) => n + p.stats.ms, 0)),
      caption: s ? s.detail : range === 'all' ? tr('seit Beginn') : tr('zusammen'),
      plot: plot({ width: wide(), height: 170, kind: 'bar', points: list, axis: [0, top / 2, top].map((v) => [v, name(v)]), hi: top, sel, ratio: range === 'month' ? 0.7 : 0.6, radius: range === 'month' ? 2 : 4 }),
      rows: [...points].reverse().map((p) => [p.detail, duration(p.stats.ms)]),
    };
  }

  const trend = (acc) => (sel) => {
    const dots = points
      .filter((p) => (acc ? p.stats.answers >= 5 && p.stats.accuracy !== null : p.stats.rn >= 5 && p.stats.avgMs !== null))
      .map((p) => ({ id: p.id, detail: p.detail, v: acc ? p.stats.accuracy * 100 : p.stats.avgMs / 1000, text: acc ? pct(p.stats.accuracy) : seconds(p.stats.avgMs) }));
    const s = dots.find((d) => d.id === sel);
    const n = sum.now;
    const base = {
      value: s?.text ?? (acc ? (n.accuracy == null ? '–' : pct(n.accuracy)) : n.avgMs == null ? '–' : seconds(n.avgMs)),
      caption: s?.detail ?? (acc ? tr('im Schnitt') : tr('im Schnitt, weniger ist besser')),
      rows: [...dots].reverse().map((d) => [d.detail, d.text]),
    };
    if (dots.length < 2) {
      const monthly = points.length > 1 && points.every((p) => p.id.endsWith('-01'));
      return {
        ...base,
        few: range !== 'all'
          ? tr('Noch zu wenig Daten. Löse an mindestens zwei Tagen je 5 Aufgaben, dann siehst du hier deinen Verlauf.')
          : monthly
            ? tr('Noch zu wenig Daten. Löse in mindestens zwei Monaten je 5 Aufgaben, dann siehst du hier deinen Verlauf.')
            : tr('Noch zu wenig Daten. Löse in mindestens zwei Wochen je 5 Aufgaben, dann siehst du hier deinen Verlauf.'),
      };
    }
    const vs = dots.map((d) => d.v);
    const lo = acc ? Math.max(0, Math.min(80, Math.floor((Math.min(...vs) - 5) / 10) * 10)) : 0;
    const hi = acc ? 100 : niceTop(Math.max(...vs) * 1.1, SEC);
    return {
      ...base,
      pickable: dots.map((d) => d.id),
      plot: plot({
        width: wide(), height: 150, kind: 'line', lo, hi, sel,
        points: points.map((p) => ({ id: p.id, label: label(p), now: p.current, v: dots.find((d) => d.id === p.id)?.v ?? null })),
        axis: [lo, (lo + hi) / 2, hi].map((v) => [v, tr(`${fmt(v)}${NB}${acc ? '%' : 's'}`)]),
      }),
    };
  };

  function data() {
    sum = T.summary(store.S, range, store.today);
    points = T.series(store.S, range, store.today);
  }
  function showRange(swap) {
    data();
    $('#kpis', page).innerHTML = kpis(sum, range, store.today);
    fitTiles(page);
    charts.forEach((c) => c.update({ swap }));
  }

  page.addEventListener('click', (e) => {
    const b = e.target.closest('button');
    if (!b) return;
    const d = b.dataset;
    if (d.range && d.range !== range) {
      range = d.range;
      haptic.selection();
      $$('[data-range]', page).forEach((x) => x.setAttribute('aria-checked', x === b));
      $('.seg', page).style.setProperty('--k', T.RANGES.findIndex((r) => r.id === range));
      showRange(true);
    } else if (d.skill) practice(d.skill);
    else if (d.a === 'learn') selectTab('learn');
    else if (d.a === 'week') openWeek(lastWeek(store.S, store.today));
    else if (d.a === 'trends') {
      all = !all;
      $('#better', page).innerHTML = improvement(store.S, store.today, all);
    }
  });

  function render() {
    const S = store.S;
    if (!Object.values(S.days).some((x) => x.t > 0 || x.n > 0)) {
      charts = [];
      page.innerHTML = `<h1 class="e">${tr('Statistik')}</h1><div class="empty e" style="--i:1">${taler('think', 120)}<h2>${tr('Noch keine Statistik')}</h2><p>${tr('Schließe deine erste Lektion ab – dann siehst du hier deine Lernzeit, deine Trefferquote, dein Tempo und wie du besser wirst.')}</p><button class="btn" data-a="learn">${tr('Zur ersten Lektion')}</button></div>`;
      return;
    }
    const today = store.today;
    const week = lastWeek(S, today);
    page.innerHTML = `<h1 class="e">${tr('Statistik')}</h1><p class="lead e">${tr('Wie viel du lernst, wie sicher und wie schnell du rechnest – und wie du besser wirst.')}</p>
      <div class="seg e" role="radiogroup" aria-label="${tr('Zeitraum')}" style="--n:3;--k:${T.RANGES.findIndex((r) => r.id === range)}">${T.RANGES.map((r) => `<button role="radio" data-range="${r.id}" aria-checked="${r.id === range}">${tr(r.title)}</button>`).join('')}</div>
      <div id="kpis" class="e"></div>
      ${week ? `<button class="card weekcard press e" data-a="week">${icon('calendar')}<span><b>${tr('Wochenrückblick')}</b>${weekSpan(week)}</span>${icon('right')}</button>` : ''}
      <div class="card e" id="c-time" style="--i:1"></div><div class="card e" id="c-acc" style="--i:2"></div><div class="card e" id="c-speed" style="--i:3"></div>
      ${section(tr('Fortschritt'))}${progress(S, today)}
      ${section(tr('Verbesserung'))}<div id="better">${improvement(S, today, all)}</div>
      ${section(tr('Stärken & Schwächen'))}${skills(S)}
      ${units(S)}
      ${section(tr('Lernkalender'))}<div class="card e" id="c-cal"></div>
      ${parts(S)}
      ${section(tr('Rekorde'))}${recordTiles(S, today)}`;
    data();
    charts = [
      chartCard($('#c-time', page), { title: tr('Lernzeit'), height: 170, make: time }),
      chartCard($('#c-acc', page), { title: tr('Trefferquote'), height: 150, make: trend(true) }),
      chartCard($('#c-speed', page), { title: tr('Ø Antwortzeit'), height: 150, make: trend(false) }),
    ];
    calendarCard($('#c-cal', page), S, today);
    showRange(false);
  }
  return {
    render,
    resize() {
      if (charts.length && !page.hidden) {
        charts.forEach((c) => c.update());
        fitTiles(page);
      }
    },
  };
}
