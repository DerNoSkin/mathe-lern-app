// Profil: Überblick, letzte 7 Tage, Einheiten, Erfolge, Einstellungen, Abgleich, Sicherung, Installation
import { UNITS } from '../curriculum/index.js';
import { store, setSetting, resetAll, selectTab, showNews, changeLang } from '../store.js';
import * as St from '../state.js';
import { $, $$, ask, copyText, meter, reduced, section, toast, unitAttr } from '../ui.js';
import { icon, named, coin, taler } from '../icons.js';
import { sfx, haptic } from '../sound.js';
import { esc, fmt, wholePercent, plural, addDays } from '../util.js';
import { fold, niceTop, plot, selection } from './charts.js';
import { tile, pct, fitTiles } from './stats.js';
import { GOALS, useCode } from './onboarding.js';
import { canSync, syncBox, syncAction } from './sync.js';
import { VERSION } from '../news.js';
import { tr, lang, LANGS, num, count, longDate, shortDate, dayName } from '../i18n.js';

/** Vom Home-Bildschirm gestartet? */
export const installed = () => navigator.standalone === true || matchMedia('(display-mode: standalone)').matches;
const isApple = /iP(hone|ad|od)/.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);

function installBox() {
  if (installed() || !canSync()) return '';
  const steps = isApple
    ? [tr('Tippe in Safari auf **Teilen** %a (bei neueren iPhones zuerst auf „•••“).', icon('share')), tr('Wähle **„Zum Home-Bildschirm“** und dann **„Hinzufügen“**.'), tr('Öffne Kopfkapital ab jetzt über das Symbol. Es startet ohne Browserleiste und läuft auch ohne Internet.')]
    : [tr('Öffne das Menü deines Browsers.'), tr('Wähle **„App installieren“** oder **„Zum Startbildschirm hinzufügen“**.'), tr('Öffne Kopfkapital ab jetzt über das Symbol. Es läuft auch ohne Internet.')];
  return `${section(tr('Als App installieren'))}<div class="pbox e"><ol class="steps">${steps.map((s) => `<li>${s.replace(/\*\*(.+?)\*\*/g, '<b>$1</b>')}</li>`).join('')}</ol>
    ${isApple ? '<p class="small" style="margin-top:14px">' + tr('Die App auf dem Home-Bildschirm hat einen eigenen Speicher. Richte den Abgleich deshalb dort ein – oder nimm deinen Lernstand mit dem Sicherungscode mit.') + '</p>' : ''}</div>`;
}

export function profileView(page) {
  let draft = '';
  let tableOpen = false;
  const shone = new Set(); // Erfolge, deren Glanz schon lief
  const sel = selection(() => week());

  /** XP der letzten 7 Tage mit Tagesziel */
  function week() {
    const box = $('#c-week .chart', page);
    if (!box || page.hidden) return;
    const S = store.S;
    const goal = S.settings.goal;
    const days = Array.from({ length: 7 }, (_, i) => addDays(store.today, i - 6));
    const xp = days.map((d) => St.todayXP(S, d));
    const top = niceTop(Math.max(goal, ...xp) / 0.85, [10, 20, 30, 40, 60, 80, 100, 120, 160, 200, 300, 400, 600, 800, 1000]);
    const name = (d) => `${dayName(d)}, ${shortDate(d)}`;
    const p = plot({
      width: page.clientWidth - 62, height: 180, kind: 'bar', hi: top, ratio: 0.55, side: 'left', sel: sel.id,
      points: days.map((d, i) => ({ id: d, label: d === store.today ? tr('Heute') : dayName(d), now: d === store.today, v: xp[i] })),
      axis: [0, top / 2, top].map((v) => [v, num(v)]),
      goal: [goal, tr(`Tagesziel ${goal}`)],
      tag: num(xp[6]),
    });
    box.innerHTML = p.svg;
    box._at = p.at;
    const k = days.indexOf(sel.id);
    $('#c-week .wh span', page).textContent = k >= 0 ? `${num(xp[k])} XP · ${name(sel.id)}` : tr(`zusammen ${fmt(xp.reduce((a, b) => a + b, 0))} XP`);
    $('#c-week .rows', page).innerHTML = days.map((d, i) => `<li><span>${name(d)}</span><b>${num(xp[i])} XP</b></li>`).reverse().join('');
  }

  function render() {
    const S = store.S;
    const today = store.today;
    const info = St.streakInfo(S, today);
    const st = info.run;
    const acc = St.accuracy(S);
    const got = St.ACHIEVEMENTS.filter((a) => S.ach[a.id]);
    const set = S.settings;
    const row = (ic, title, control, small = '') => `<li><span class="o">${icon(ic)}</span><span>${title}${small ? `<small>${small}</small>` : ''}</span>${control}</li>`;
    const toggle = (name, title) => `<button class="switch" role="switch" data-set="${name}" aria-checked="${set[name]}" aria-label="${title}"></button>`;
    page.innerHTML = `<div class="phead e">${taler(st > 0 ? 'cheer' : 'happy', 88)}<div><h1>${tr('Dein Fortschritt')}</h1><p>${tr('Dabei seit %a', longDate(S.createdAt))}</p></div></div>
      <div class="tiles e" style="--i:1">
        ${tile(tr('Lernserie'), icon('flame'), count(st, 'Tag', 'Tage'), { tint: '--flame', sub: tr(`Rekord: ${plural(info.best, 'Tag', 'Tage')}`) })}
        ${tile(tr('Gesamt-XP'), coin(), num(St.totalXP(S)), { sub: tr(`heute ${fmt(St.todayXP(S, today))} XP`) })}
        ${tile(tr('Lektionen'), icon('done'), num(St.lessonsDone(S)), { tint: '--ok', sub: tr(`${fmt(S.perfect)} davon fehlerfrei`) })}
        ${tile(tr('Trefferquote'), icon('target'), acc == null ? '–' : pct(acc), { sub: tr('aller Antworten') })}
      </div>
      <div class="card shield e" style="--i:2"><span class="o">${icon('shield')}</span><div><h2>${tr('Serienschutz')}</h2><p>${
        info.next ? tr(`Noch ${plural(info.next, 'Lerntag', 'Lerntage')} in Folge bis zum nächsten.`) : tr('Dein Vorrat ist voll.')
      } ${tr('Verpasst du einen Tag, bleibt deine Serie damit bestehen.')}</p></div><b role="img" aria-label="${tr(`${info.have} von ${St.SHIELD_MAX} vorhanden`)}">${info.have}<small>/${St.SHIELD_MAX}</small></b></div>
      <div class="card e" id="c-week" style="--i:2"><div class="wh"><h2>${tr('XP der letzten 7 Tage')}</h2><span></span></div><div class="chart grow" style="height:180px"></div>
        <div class="tab${tableOpen ? ' open' : ''}"><button class="foldhead" data-a="table" aria-expanded="${tableOpen}">${tr('Als Tabelle anzeigen')}${icon('right', 'right')}</button><div class="fold"${tableOpen ? '' : ' inert'}><ul class="rows"></ul></div></div></div>
      <button class="ghost e" style="--i:3" data-a="stats">${icon('bars')}${tr('Alle Statistiken ansehen')}</button>
      ${section(tr('Einheiten'))}
      <div class="card roomy e">${UNITS.map((u, i) => {
        const v = St.unitProgress(S, i);
        const p = wholePercent(v);
        return `<div ${unitAttr(i, 'uprog')} role="img" aria-label="${esc(tr(`Einheit ${i + 1}, %a: ${p} Prozent geschafft`, tr(u.title)))}"><span class="nr">${i + 1}</span><span>${esc(tr(u.title))}${meter(v, 'thin', '--c:var(--ui)')}</span><b>${pct(v)}</b></div>`;
      }).join('')}</div>
      ${section(tr('Erfolge'), tr(`${got.length} von ${St.ACHIEVEMENTS.length}`))}
      <ul class="ach e">${St.ACHIEVEMENTS.map((a) => {
        const has = !!S.ach[a.id];
        const shine = has && !shone.has(a.id) && !reduced();
        if (has) shone.add(a.id);
        return `<li class="${has ? 'got' : ''}" aria-label="${esc(`${tr(a.title)}: ${tr(a.desc)}. ${has ? tr('Erreicht') : tr('Noch nicht erreicht')}`)}"><span class="o">${named(has ? a.icon : 'lock')}</span><span><b>${esc(tr(a.title))}</b>${esc(tr(a.desc))}</span>${shine ? '<i class="shine"></i>' : ''}</li>`;
      }).join('')}</ul>
      ${section(tr('Einstellungen'))}
      <ul class="set e">
        ${row('target', tr('Tagesziel (XP)'), `<span class="seg" role="radiogroup" aria-label="${tr('Tagesziel')}" style="--n:${GOALS.length};--k:${GOALS.findIndex(([n]) => n === set.goal)}">${GOALS.map(([n]) => `<button role="radio" data-goal="${n}" aria-checked="${n === set.goal}">${n}</button>`).join('')}</span>`)}
        ${row('globe', tr('Sprache'), `<span class="seg" role="radiogroup" aria-label="${tr('Sprache')}" style="--n:${LANGS.length};--k:${LANGS.findIndex((l) => l.id === lang)}">${LANGS.map((l) => `<button role="radio" data-lang="${l.id}" lang="${l.id}" aria-label="${l.name}" aria-checked="${l.id === lang}">${l.id.toUpperCase()}</button>`).join('')}</span>`)}
        ${row('sound', tr('Töne'), toggle('sound', tr('Töne')))}
        ${row('vibe', tr('Vibration'), toggle('haptics', tr('Vibration')), tr('Soweit dein Browser sie erlaubt'))}
      </ul>
      ${canSync() ? `${section(tr('Abgleich mit der iPhone-App'))}<div id="sync" class="stack e">${syncBox()}</div>` : ''}
      ${installBox()}
      ${section(tr('Sicherung'))}
      <div class="info e"><span class="o">${icon('vault')}</span><div><p>${tr('Dein Fortschritt wird auf diesem Gerät gespeichert. Löschst du die App oder die Websitedaten, ist er weg.')}</p><p>${tr('Der Sicherungscode enthält deinen kompletten Fortschritt – für ein anderes Gerät oder zur Sicherheit. Bewahre ihn zum Beispiel in deinen Notizen auf.')}</p></div></div>
      <div class="row2 e"><button class="ghost" data-a="copy">${icon('copy')}${tr('Kopieren')}</button>${navigator.share ? `<button class="ghost" data-a="share">${icon('share')}${tr('Teilen')}</button>` : ''}</div>
      <div class="pbox e${draft ? ' open' : ''}"><button class="foldhead" data-a="paste-open" aria-expanded="${!!draft}">${tr('Sicherungscode einfügen')}${icon('right', 'right')}</button>
        <div class="fold"${draft ? '' : ' inert'}><div><textarea aria-label="${tr('Sicherungscode')}" placeholder="KK1:…" autocapitalize="off" autocorrect="off" spellcheck="false">${esc(draft)}</textarea>
          <div class="bar">${navigator.clipboard?.readText ? `<button class="capsule press" data-a="paste">${icon('paste')}${tr('Einsetzen')}</button>` : '<span></span>'}<button class="link press" data-a="use"${draft ? '' : ' disabled'}>${tr('Fortschritt übernehmen')}</button></div></div></div></div>
      <button class="ghost danger e" data-a="reset">${icon('trash')}${tr('Fortschritt zurücksetzen')}</button>
      <button class="ver press" data-a="news">Kopfkapital ${VERSION} · <b>${tr('Was ist neu?')}</b></button>`;
    week();
    fitTiles(page);
  }

  const setDraft = (v) => {
    draft = v;
    $('[data-a=use]', page).disabled = !v.trim();
  };
  page.addEventListener('input', (e) => e.target.matches('textarea') && setDraft(e.target.value));

  const actions = {
    stats: () => selectTab('stats'),
    news: showNews,
    table: (b) => (tableOpen = fold(b)),
    'paste-open': (b) => fold(b),
    async copy(b) {
      if (!(await copyText(St.exportCode(store.S)))) return toast(tr('Kopieren hat nicht geklappt'), { warn: true });
      haptic.success();
      toast(tr('Sicherungscode kopiert'));
      b.innerHTML = `${icon('check')}${tr('Kopieren')}`;
      setTimeout(() => (b.innerHTML = `${icon('copy')}${tr('Kopieren')}`), 1800);
    },
    share: () => navigator.share({ title: tr('Kopfkapital-Sicherung'), text: St.exportCode(store.S) }).catch(() => {}),
    async paste() {
      const text = await navigator.clipboard.readText().catch(() => '');
      if (!text) return;
      $('.pbox textarea', page).value = text;
      setDraft(text);
    },
    async use() {
      const yes = await ask({ title: tr('Fortschritt übernehmen?'), text: tr('Der Stand aus dem Code wird mit deinem aktuellen Fortschritt zusammengeführt. Dabei geht nichts verloren.'), ok: tr('Übernehmen') });
      if (!yes) return;
      const code = draft;
      draft = '';
      if (!(await useCode(code))) {
        draft = code;
        render();
      }
    },
    async reset() {
      const text = canSync() && syncOn()
        ? tr('Alle Lektionen, XP, Serien und Erfolge werden gelöscht – auch in der iPhone-App, denn der Abgleich ist eingerichtet. Das lässt sich nicht rückgängig machen.')
        : tr('Alle Lektionen, XP, Serien und Erfolge werden gelöscht. Das lässt sich nicht rückgängig machen.');
      if (await ask({ title: tr('Fortschritt zurücksetzen?'), text, ok: tr('Zurücksetzen'), destructive: true })) {
        shone.clear();
        resetAll();
      }
    },
  };
  const syncOn = () => !!$('[data-a=sync-off]', page);

  page.addEventListener('click', (e) => {
    const chart = e.target.closest('#c-week .chart');
    if (chart) return sel.pick(chart._at(e.clientX - chart.getBoundingClientRect().left));
    const b = e.target.closest('button');
    if (!b) return;
    const d = b.dataset;
    if (d.goal) {
      haptic.selection();
      // Nur die Auswahl verschieben: Die Ansicht zeichnet sich nach dem Gleiten neu
      const seg = b.closest('.seg');
      seg.style.setProperty('--k', GOALS.findIndex(([n]) => n === Number(d.goal)));
      $$('button', seg).forEach((x) => x.setAttribute('aria-checked', x === b));
      setSetting('goal', Number(d.goal));
    } else if (d.lang) {
      if (d.lang === lang) return;
      haptic.selection();
      changeLang(d.lang);
    } else if (d.set) {
      const on = b.getAttribute('aria-checked') !== 'true';
      b.setAttribute('aria-checked', on);
      setSetting(d.set, on);
      if (on) d.set === 'sound' ? sfx('ok') : haptic.success();
    } else if (d.a?.startsWith('sync')) syncAction(d.a);
    else actions[d.a]?.(b);
  });

  let shown = null;
  return {
    /** Ändern sich nur Einstellungen, bleibt die Seite stehen (sonst ruckelten Schalter und Auswahl) */
    render() {
      const S = store.S;
      const key = JSON.stringify([store.today, S.days, S.ach, S.reviews, S.perfect, S.createdAt, S.onboarded, Object.values(S.skills).map((k) => [k.lv, k.t])]);
      if (shown === key && page.firstChild) {
        week();
        for (const b of $$('[data-set]', page)) b.setAttribute('aria-checked', S.settings[b.dataset.set]);
        const k = GOALS.findIndex(([n]) => n === S.settings.goal);
        $('.set .seg', page).style.setProperty('--k', k);
        $$('[data-goal]', page).forEach((b, i) => b.setAttribute('aria-checked', i === k));
        return;
      }
      shown = key;
      render();
    },
    resize() {
      if (!page.hidden && page.firstChild) {
        week();
        fitTiles(page);
      }
    },
    opened: () => $('#sync', page) && ($('#sync', page).innerHTML = syncBox()),
    syncChanged() {
      const box = $('#sync', page);
      if (box) box.innerHTML = syncBox();
    },
  };
}
