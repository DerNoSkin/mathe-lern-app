// Eine Lektion: Aufgabe, Ziffernblock oder Antwortknöpfe, Rückmeldung mit Lösungsweg. Auch Blitzrunde, Probeprüfung und Einstufungstest.
import { store, finishLesson, quitLesson, keepLesson } from '../store.js';
import { BLITZ_MS } from '../lesson.js';
import { $, $$, h, ask, play, after, setMeter, reduced, stayAwake, letSleep } from '../ui.js';
import { icon, taler } from '../icons.js';
import { sfx, haptic } from '../sound.js';
import { esc } from '../util.js';
import { tr, lang, typing } from '../i18n.js';

const KEYS = ['1', '2', '3', '4', '5', '6', '7', '8', '9', ',', '0', 'del'];
const isBig = (q) => q.expr || (!q.story && tr(q.prompt).length <= 30);

export function lessonView() {
  const l = store.lesson;
  const blitz = l.kind === 'blitz';
  const exam = l.kind === 'exam';
  const el = h(`<div class="screen lesson${blitz ? ' blitz' : ''}">
    <div class="lhead"><button class="xbtn" aria-label="${tr('Lektion beenden')}">${icon('x')}</button>
      ${blitz
        ? `<div class="meter thick time" role="timer" aria-label="${tr('Restzeit')}"><i style="--w:100%"></i></div><div class="count score">${icon('bolt')}<span class="num" aria-label="${tr('Punkte')}">0</span></div>`
        : '<div class="meter thick" role="progressbar" aria-label="' + tr('Fortschritt') + '" aria-valuenow="0"><i style="--w:0px"></i></div>' + (exam ? '<div class="count of"></div>' : '')}
      ${l.hasHints ? `<button class="xbtn help">${icon('bulb')}</button>` : ''}
    </div>
    <div class="stage"></div>
    <div class="dock"><div class="controls"></div></div>
    <div class="vh" aria-live="polite"></div>
  </div>`);
  const stage = $('.stage', el);
  const controls = $('.controls', el);
  const bar = $('.lhead .meter', el);
  const live = $('[aria-live]', el);
  const help = $('.help', el);
  const quitting = new AbortController();
  let alive = true;
  let over = false;
  let asking = false;

  // ---------- Aufgabe ----------
  function page() {
    const q = l.question;
    const big = isBig(q);
    const mood = `<div class="mood">${taler('think', 64)}</div>`;
    const parts = [
      l.isRetry ? `<div><span class="again">${icon('undo')}${tr('Fehler von vorhin – neue Aufgabe')}</span></div>` : '',
      `<h1 tabindex="-1">${esc(tr(q.label))}</h1>`,
      q.story || !big
        ? `<div class="say">${mood}<div>${q.story ? `<p>${esc(tr(q.story))}</p>` : ''}${big ? '' : `<p class="ask">${esc(tr(q.prompt))}</p>`}</div></div>`
        : '',
      big ? `<p class="big">${esc(tr(q.prompt))}</p>` : '',
      q.claim ? `<p class="claim">${esc(tr(q.claim))}</p>` : '',
      tips(),
    ];
    if (q.type === 'input') {
      const unit = q.unit ? `<span class="un">${esc(tr(q.unit))}</span>` : '';
      const before = lang === 'en' && q.unit === '€'; // €5 statt 5 €
      parts.push(`<div class="answer" role="status" aria-label="${tr('Deine Antwort')}">${q.expr ? '<span class="eq">=</span>' : ''}${before ? unit : ''}<span class="typed"></span>${before ? '' : unit}</div>`);
    } else if (q.type === 'tf') {
      parts.push(`<div class="options tf"><button class="opt" data-p="true">${icon('check')}${tr('Stimmt')}</button><button class="opt" data-p="false">${icon('x')}${tr('Stimmt nicht')}</button></div>`);
    } else {
      const one = q.options.some((o) => tr(o).length > 12);
      parts.push(`<div class="options${one ? ' one' : ''}">${q.options.map((o, i) => `<button class="opt" data-p="${i}">${esc(tr(o))}</button>`).join('')}</div>`);
    }
    return h(`<div class="q">${parts.join('')}</div>`);
  }

  /** Aufgedeckte Schritte des Lösungswegs, zwischen Aufgabe und Antwort */
  const tips = () =>
    l.hints
      ? `<div class="tips">${icon('bulb')}<ol>${l.shownHints.map((s, i) => `<li><b>${i + 1}.</b><span>${esc(tr(s))}</span></li>`).join('')}</ol></div>`
      : '';

  let current = null;
  /** Neue Aufgabe zeigen: die alte gleitet nach links hinaus, die neue von rechts herein */
  function showQuestion(first = false) {
    const old = current;
    current = page();
    stayAwake();
    stage.append(current);
    if (old) {
      old.setAttribute('inert', '');
      if (reduced()) old.remove();
      else {
        old.classList.add('qout');
        current.classList.add('qin');
        after(600, () => {
          old.remove();
          current?.classList.remove('qin');
        });
      }
    }
    if (exam) {
      const c = $('.count', el);
      c.textContent = `${l.i + 1} / ${l.slots}`;
      c.setAttribute('aria-label', tr(`Aufgabe ${l.i + 1} von ${l.slots}`));
    }
    typed(null);
    dock();
    fit();
    if (!first) $('h1', current).focus({ preventScroll: true });
  }

  /**
   * Kleiner Bildschirm: Die Aufgabe rückt in zwei Stufen zusammen, bis sie samt Antwort über die Tasten passt.
   * Reicht das nicht, lässt sie sich schieben; das Antwortfeld bleibt dabei sichtbar (sticky).
   */
  function fit() {
    for (const n of [0, 1, 2]) {
      current.dataset.fit = n;
      fitPrompt([42, 34, 28][n]);
      if (current.scrollHeight <= current.clientHeight) return;
    }
  }

  /** Große Aufgabe: höchstens drei Zeilen, sonst kleiner */
  function fitPrompt(max) {
    const p = $('.big', current);
    if (!p) return;
    for (const s of [42, 38, 34, 30, 28, 26, 22].filter((x) => x <= max)) {
      p.style.fontSize = s + 'px';
      if (p.scrollWidth <= p.clientWidth && p.clientHeight - 6 <= s * 1.2 * 3 + 2) break;
    }
  }

  /** Getippte Ziffern; nur die neue erscheint mit einer kleinen Bewegung */
  function typed(k) {
    const box = $('.typed', current);
    if (!box) return;
    const text = typing(l.input);
    box.innerHTML = text
      ? [...text].map((c, i, a) => `<span${i === a.length - 1 && k && k !== 'del' ? ' class="new"' : ''}>${esc(c)}</span>`).join('') + '<i class="caret"></i>'
      : '<i class="caret"></i><span class="none">?</span>';
    const ans = $('.answer', current);
    for (const s of [36, 32, 28, 24, 20, 17, 15]) {
      ans.style.fontSize = s + 'px';
      if (ans.scrollWidth <= ans.clientWidth) break;
    }
  }

  // ---------- Ziffernblock und Knopf ----------
  let shape = '';
  function dock() {
    const input = l.question.type === 'input';
    const want = `${input}`;
    if (want !== shape) {
      shape = want;
      controls.innerHTML =
        (input ? `<div class="keys">${KEYS.map((k) => `<button data-k="${k}" aria-label="${k === 'del' ? tr('Löschen') : k === ',' ? tr('Komma') : k}">${k === 'del' ? icon('del') : typing(k)}</button>`).join('')}</div>` : '') +
        (input || !blitz ? `<button class="btn ok check" disabled>${blitz ? 'OK' : exam ? tr('Weiter') : tr('Prüfen')}</button>` : '');
    }
    ready();
  }
  function ready() {
    const b = $('.check', controls);
    if (b) b.disabled = !l.canSubmit;
    if (!help) return;
    help.disabled = !l.canHint;
    help.setAttribute('aria-label', l.hints ? tr('Nächsten Schritt zeigen') : tr('Tipp zeigen'));
  }

  let hintFrom = 0;
  /** Nächster Schritt als Tipp. Ein Doppeltipp deckt nicht gleich zwei auf. */
  function hint() {
    if (over || performance.now() < hintFrom) return;
    const text = l.hint();
    if (!text) return;
    hintFrom = performance.now() + 400;
    sfx('tap');
    haptic.tap();
    stayAwake();
    $('.tips', current)?.remove();
    const box = h(tips());
    $('.answer, .options', current).before(box);
    fit();
    // Reicht der Platz nicht, ist der neue Schritt wichtiger als der Anfang der Aufgabe
    const cut = box.getBoundingClientRect().bottom - current.getBoundingClientRect().bottom + ($('.answer', current)?.offsetHeight ?? 0) + 20;
    if (cut > 0) current.scrollTop += cut;
    if (!reduced()) play(box.querySelector('li:last-child'), 'new', 460);
    live.textContent = tr('Tipp: %a', tr(text));
    ready();
    keepLesson();
  }

  function key(k) {
    if (over || l.phase !== 'ask' || l.question.type !== 'input') return;
    const before = l.input;
    l.key(k);
    haptic.tap();
    stayAwake();
    if (l.input !== before) typed(k);
    ready();
  }

  function choose(p) {
    if (over || l.phase !== 'ask') return;
    l.choose(p);
    if (blitz) return submit();
    sfx('tap');
    haptic.selection();
    picked();
    ready();
  }
  function picked() {
    for (const b of $$('.opt', current)) {
      const on = b.dataset.p === String(l.pick);
      b.classList.toggle('picked', on);
      b.setAttribute('aria-pressed', on);
    }
  }

  // ---------- Prüfen ----------
  function submit() {
    if (over) return;
    const q = l.question;
    const r = l.submit();
    if (!r) return;
    if (r.exam) {
      sfx('tap');
      haptic.tap();
      progress();
      if (r.end) return end();
      keepLesson();
      return showQuestion();
    }
    sfx(r.ok ? (!r.flash && !l.hints && l.combo >= 3 && l.combo % 3 === 0 ? 'combo' : 'ok') : 'bad');
    r.ok ? haptic.success() : haptic.error();
    if (r.flash) {
      flash(r);
      return showQuestion();
    }
    mark(q, r.ok);
    progress();
    combo();
    feedback(r.ok);
    keepLesson();
  }

  function progress() {
    setMeter(bar, l.progress);
    bar.setAttribute('aria-valuenow', Math.round(l.progress * 100));
  }

  function mark(q, ok) {
    const box = $('.answer', current);
    if (box) box.classList.add(ok ? 'right' : 'wrong');
    for (const b of $$('.opt', current)) {
      const p = b.dataset.p;
      b.disabled = true;
      b.classList.remove('picked');
      if (p === String(q.correct)) b.classList.add('right');
      else if (p === String(l.pick)) b.classList.add('wrong');
    }
    const m = $('.mood', current);
    if (m) {
      m.innerHTML = taler(ok ? 'cheer' : 'sad', 64);
      if (ok && !reduced()) play(m.firstElementChild, 'hops', 460);
    }
  }

  function combo() {
    let c = $('.count', el);
    if (l.combo < 3) return c?.remove();
    if (!c) {
      c = h(`<div class="count bounce">${icon('flame')}<span class="num"></span></div>`);
      bar.after(c);
    } else if (l.combo !== Number($('span', c).textContent)) play(c, 'pulse', 460);
    $('span', c).textContent = l.combo;
    c.setAttribute('aria-label', tr(`${l.combo} richtig in Folge`));
  }

  let panel = null;
  let usableFrom = 0;
  function feedback(ok) {
    const q = l.question;
    const sub = l.feedbackSub;
    const title = ok ? tr(l.praise) : tr('Nicht ganz');
    panel = h(`<div class="panel${ok ? '' : ' no'}">
      <div class="verdict"><span class="o">${icon(ok ? 'check' : 'x')}</span><div><h2>${esc(title)}</h2>${sub ? `<p>${esc(sub)}</p>` : ''}</div></div>
      ${q.steps?.length ? `<div class="way${ok ? '' : ' open'}"><button class="foldhead" aria-expanded="${!ok}">${tr('Lösungsweg')}${icon('down', 'down')}</button><div class="fold"><div><ol>${q.steps.map((s, i) => `<li><b>${i + 1}.</b><span>${esc(tr(s))}</span></li>`).join('')}</ol></div></div></div>` : ''}
      <button class="btn ${ok ? 'ok' : 'bad'} next">${ok ? tr('Weiter') : tr('Verstanden')}</button></div>`);
    // Nach einem Fehler zählt ein Doppeltipp auf „Prüfen“ nicht als „Verstanden“
    usableFrom = ok ? 0 : performance.now() + 300;
    controls.classList.add('off');
    controls.setAttribute('inert', '');
    ready();
    $('.dock', el).append(panel);
    live.textContent = `${title}. ${sub}`;
    $('.next', panel).focus({ preventScroll: true });
  }

  function next() {
    if (over || l.phase !== 'feedback' || performance.now() < usableFrom) return;
    haptic.tap();
    if (l.next()) return end();
    const p = panel;
    panel = null;
    p.setAttribute('inert', '');
    p.classList.add('leave');
    after(reduced() ? 0 : 420, () => p.remove());
    controls.classList.remove('off');
    controls.removeAttribute('inert');
    live.textContent = '';
    showQuestion();
  }

  /** Fortgesetzte Lektion: Fortschritt, Serie, Auswahl und Rückmeldung wie vor der Unterbrechung */
  function restored() {
    progress();
    combo();
    if (l.pick !== null) picked();
    if (l.phase !== 'feedback') return;
    mark(l.question, l.ok);
    feedback(l.ok);
  }

  function end() {
    if (over) return;
    over = true;
    clearInterval(clock);
    quitting.abort();
    finishLesson();
  }

  // ---------- Blitzrunde ----------
  function flash(r) {
    $('.flash', el)?.remove();
    // Das „= “ davor kennt das Wörterbuch nicht: Übersetzt wird nur die Lösung („= 3 Monate“)
    const answer = r.flash.startsWith('= ') ? tr(r.flash.slice(2)) : null;
    const f = h(`<div class="flash${r.ok ? '' : ' no'}" aria-hidden="true">${esc(answer ? `= ${answer}` : tr(r.flash))}</div>`);
    el.append(f);
    setTimeout(() => f.remove(), 950);
    live.textContent = r.ok ? tr('Richtig') : answer ? tr('Falsch. Richtig ist %a', answer) : tr('Falsch, %a', tr(r.flash));
    const s = $('.score span', el);
    s.textContent = l.score;
    if (r.ok) play($('.score', el), 'pulse', 460);
  }
  let clock = 0;
  let lastSecond = 99;
  function tick() {
    const left = l.timeLeft();
    if (left <= 0) return end();
    const total = Math.max(1, l.blitzEnd - l.start || BLITZ_MS);
    bar.firstElementChild.style.setProperty('--w', `max(16px, ${((100 * left) / total).toFixed(2)}%)`);
    const s = Math.ceil(left / 1000);
    bar.classList.toggle('hurry', s <= 10);
    if (s <= 10 && s !== lastSecond) play(bar, 'beat', 460);
    if (s !== lastSecond && (s <= 10 || s % 10 === 0)) bar.setAttribute('aria-valuetext', tr(`${s} Sekunden`));
    lastSecond = s;
  }

  // ---------- Bedienung ----------
  async function quit() {
    if (asking || over) return;
    asking = true;
    const yes = await ask({
      title: exam ? tr('Probeprüfung abbrechen?') : tr('Lektion beenden?'),
      text: exam ? tr('Wenn du jetzt aufhörst, wird sie nicht gewertet.') : tr('Wenn du jetzt aufhörst, geht der Fortschritt dieser Lektion verloren.'),
      ok: exam ? tr('Abbrechen') : tr('Beenden'),
      cancel: exam ? tr('Weiterrechnen') : tr('Weiterlernen'),
      destructive: true,
      signal: quitting.signal,
    });
    asking = false;
    if (yes && !over) {
      over = true;
      clearInterval(clock);
      quitLesson();
    }
  }

  // Tasten reagieren sofort beim Berühren, nicht erst beim Loslassen. Ein Klick ohne Berührung (VoiceOver) zählt auch.
  let touched = -Infinity;
  controls.addEventListener('pointerdown', (e) => {
    const b = e.target.closest('[data-k]');
    if (!b || e.button) return;
    touched = performance.now();
    b.classList.add('down');
    const up = () => b.classList.remove('down');
    addEventListener('pointerup', up, { once: true });
    addEventListener('pointercancel', up, { once: true });
    key(b.dataset.k);
  });
  el.addEventListener('click', (e) => {
    const b = e.target.closest('button');
    if (!b || !alive) return;
    // Mit der Maus geklickt, dann getippt: Die Eingabetaste soll prüfen, nicht diesen Knopf noch einmal auslösen
    if (e.detail && b.matches('.help, .xbtn, .foldhead')) b.blur();
    if (b === help) hint();
    else if (b.classList.contains('xbtn')) quit();
    else if (b.dataset.k) {
      if (performance.now() - touched > 900) key(b.dataset.k);
    } else if (b.dataset.p !== undefined) choose(b.closest('.tf') ? b.dataset.p === 'true' : Number(b.dataset.p));
    else if (b.classList.contains('check')) submit();
    else if (b.classList.contains('next')) next();
    else if (b.classList.contains('foldhead')) {
      const on = b.parentElement.classList.toggle('open');
      b.setAttribute('aria-expanded', on);
    }
  });
  const onKey = (e) => {
    if (asking || e.metaKey || e.ctrlKey || e.altKey) return;
    const k = e.key === '.' ? ',' : e.key === 'Backspace' ? 'del' : e.key;
    if (k === 'Enter') {
      if (e.target.closest?.('button:not(.next):not(.check):not([data-k]):not(.picked)')) return;
      e.preventDefault();
      l.phase === 'feedback' ? next() : submit();
    } else if (KEYS.includes(k)) {
      if (l.question.type === 'input') key(k);
      else {
        const o = $$('.opt', current)[Number(k) - 1];
        if (o) o.click();
      }
    } else if (k === 't') hint();
    else if (k === 'Escape') {
      e.preventDefault(); // sonst schließt derselbe Tastendruck die Rückfrage gleich wieder
      quit();
    }
  };
  document.addEventListener('keydown', onKey);
  let away = 0;
  const onShow = () => {
    if (over) return;
    if (document.visibilityState !== 'visible') {
      away = Date.now();
      return keepLesson();
    }
    // Die Zeit im Hintergrund zählt nicht zur Antwort
    if (away) l.skip(Date.now() - away);
    away = 0;
    stayAwake();
    if (l.blitzEnd) tick();
  };
  document.addEventListener('visibilitychange', onShow);
  // Handy gedreht oder Safari blendet seine Leisten ein
  const onResize = () => !over && l.phase === 'ask' && fit();
  addEventListener('resize', onResize);

  return {
    el,
    /** Sobald die Ansicht im Dokument steht */
    start() {
      showQuestion(true);
      if (l.log.length && !blitz) restored();
      if (blitz) {
        tick();
        clock = setInterval(tick, 250);
      }
    },
    stop() {
      alive = false;
      letSleep();
      clearInterval(clock);
      quitting.abort();
      document.removeEventListener('keydown', onKey);
      document.removeEventListener('visibilitychange', onShow);
      removeEventListener('resize', onResize);
    },
  };
}
