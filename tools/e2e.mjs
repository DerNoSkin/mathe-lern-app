// Ende-zu-Ende-Test der Web-App im nachgebildeten iPhone (Playwright + Chromium).
// npm run e2e [name …] – ohne Namen laufen alle Abläufe gleichzeitig (start, englisch, polnisch, tabs, wissen, pruefung, eigenes, einheit12, weiter, aufgaben, klein, offline,
// abgleich, sicherung, konto)
import { createRequire } from 'node:module';
import { serve } from './serve.mjs';

const require = createRequire(import.meta.url);
const { chromium, devices } = require('playwright');
const PORT = Number(process.env.E2E_PORT) || 8765;
const HOME = `http://localhost:${PORT}/`;
const BASE = '/mathe-lern-app';
const PAGES = `http://localhost:${PORT + 1}${BASE}/`;

class Run {
  constructor(name, browser) {
    Object.assign(this, { name, browser, lines: [], fails: 0, errors: [] });
  }
  ok(cond, msg) {
    if (!cond) this.fails++;
    this.lines.push(`  ${cond ? '✓' : '✗'} ${msg}`);
  }
  async open(url, { init, arg, context, locale = 'de-DE' } = {}) {
    const ctx = context || (await this.browser.newContext({ ...devices['iPhone 13'], locale, timezoneId: 'Europe/Berlin', permissions: ['clipboard-read', 'clipboard-write'] }));
    if (init) await ctx.addInitScript(init, arg);
    const page = await ctx.newPage();
    page.setDefaultTimeout(6000);
    page.on('pageerror', (e) => this.errors.push(e.message));
    page.on('console', (m) => m.type() === 'error' && !/Failed to load resource|ERR_INTERNET/.test(m.text()) && this.errors.push(m.text()));
    await page.goto(url);
    return page;
  }
}

// ---------- Bausteine ----------
const state = (page) => page.evaluate(() => JSON.parse(kk.St.toJSON(kk.store.S)));
const wide = (page) => page.evaluate(() => document.documentElement.scrollWidth > innerWidth || [...document.querySelectorAll('.page:not([hidden]), .scroll')].some((e) => e.scrollWidth > e.clientWidth + 1));

/** Aktuelle Aufgabe wie ein Mensch beantworten */
async function answer(page, right = true) {
  const q = await page.evaluate(() => {
    const { type, answer, correct } = kk.store.lesson.question;
    return { type, answer, correct };
  });
  if (q.type === 'input') {
    const text = String(q.answer).replace('.', ',') + (right ? '' : '7');
    for (const c of text) await page.tap(`.keys [data-k="${c}"]`);
  } else {
    const all = await page.locator('.q:not([inert]) .opt').evaluateAll((l) => l.map((b) => b.dataset.p));
    await page.tap(`.q:not([inert]) .opt[data-p="${right ? q.correct : all.find((p) => p !== String(q.correct))}"]`);
  }
}
/** „Weiter“ erst antippen, wenn das Feld steht: Solange es hereinfährt, scrollt Playwright danach und tippt daneben */
async function next(page) {
  await page.waitForFunction(() => document.querySelector('.panel:not([inert])')?.getAnimations().length === 0);
  if (await page.locator('.panel.no').count()) await page.waitForTimeout(420); // der Lösungsweg nimmt nicht sofort einen Tipp an
  await page.tap('.panel:not([inert]) .next');
}
async function lesson(page, wrong = []) {
  let n = 0;
  while (await page.locator('.lesson:not([inert])').count()) {
    await answer(page, !wrong.includes(n));
    await page.tap('.check');
    await next(page);
    if (++n > 40) throw new Error('Lektion endet nicht');
    await page.waitForFunction(() => !kk.store.screen || kk.store.screen.name === 'results' || kk.store.lesson.phase === 'ask');
    if ((await page.evaluate(() => kk.store.screen?.name)) !== 'lesson') break;
  }
  return n;
}
async function results(page) {
  const titles = [];
  while (await page.evaluate(() => kk.store.screen?.name === 'results')) {
    const now = page.locator('.result:not([inert])');
    titles.push(await now.locator('h1').textContent());
    const left = await page.evaluate(() => kk.store.flow.length);
    while (await page.evaluate((k) => kk.store.screen?.name === 'results' && kk.store.flow.length === k, left)) {
      await now.locator('.btn').tap({ timeout: 1500 }).catch(() => {});
      await page.waitForTimeout(60);
    }
    if (titles.length > 9) throw new Error('Ergebnisse enden nicht');
  }
  return titles;
}
async function onboard(page, goal = 30) {
  await page.waitForTimeout(400); // erst nach kurzer Zeit antippbar (Schutz vor Doppeltipps)
  await page.tap('[data-go="goal"]');
  await page.tap(`[data-goal="${goal}"]`);
  await page.waitForTimeout(400);
  await page.tap('[data-go="level"]');
  await page.waitForTimeout(400);
  await page.tap('[data-start="0"]');
}
/** Von der Lernkarte in die Lektion. Direkt nach dem Öffnen nimmt sie noch keinen Tipp an (Schutz vor Doppeltipps). */
async function begin(page) {
  const there = () => page.evaluate(() => kk.store.screen?.name === 'lesson');
  for (let k = 0; k < 15 && !(await there()); k++) {
    await page.waitForTimeout(400);
    await page.locator('.cardfoot [data-a="go"]').tap({ timeout: 1000 }).catch(() => {});
  }
  if (!(await there())) throw new Error('Lektion öffnet sich nicht');
}
const tab = (page, id) => page.tap(`#t-${id}`);
/** Rückfrage beantworten. Auch sie nimmt nicht sofort einen Tipp an (Schutz vor Doppeltipps). */
async function reply(page, v) {
  await page.waitForSelector('dialog.alert');
  await page.waitForTimeout(420);
  await page.tap(`dialog.alert [data-v="${v}"]`);
}

/** Lernstand mitten im Lernpfad, mit 40 Lerntagen */
async function seed(page) {
  await page.evaluate(() => {
    const { St, store } = kk;
    const add = (n) => {
      const d = new Date();
      d.setDate(d.getDate() - n);
      return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
    };
    const s = St.defaultState(add(39));
    s.onboarded = true;
    const ids = ['add', 'sub', 'mul', 'div', 'dbl'];
    ids.forEach((id) => St.setSkillLevel(s, id, 3));
    Object.values(s.skills).forEach((k) => (k.seen = true));
    s.reviews.u1 = add(5);
    for (let i = 39; i >= 0; i--) {
      for (let k = 0; k < 12; k++) St.recordAnswer(s, ids[k % 5], (k + i) % 6 > 0, 9000 - (39 - i) * 100, add(i));
      St.addDay(s, { xp: 25, n: 1, c: 10, t: 12, ms: 90000, rt: 12 * 7000, rn: 12, p: 1 }, add(i));
      s.hours[19]++;
    }
    St.addMistake(s, 'mul', 3);
    St.addMistake(s, 'sub', 2);
    St.newAchievements(s, add(0));
    s.updatedAt = Date.now();
    St.saveLocal(s);
  });
  await page.reload();
}

/** Alle Bildschirme in einer anderen Sprache: Es bleibt kein deutscher Text übrig und nichts ragt hinaus */
async function language(t, id, locale, words) {
  const page = await t.open(HOME + '?test&still&blitz=1500', { locale });
  const left = new Set();
  const look = async (where) => {
    for (const k of await page.evaluate(() => [...kk.missing])) left.add(k);
    if (await wide(page)) t.ok(false, `${where} ragt hinaus`);
    const bad = await page.evaluate(() => /undefined|NaN|\{\d|%[a-d]\b/.exec(document.body.innerText)?.[0]);
    if (bad) t.ok(false, `${where}: „${bad}“`);
  };
  const shut = async () => {
    await page.evaluate(() => document.querySelector('dialog.sheet').shut());
    await page.waitForFunction(() => !document.querySelector('dialog'));
  };
  const shown = () => page.evaluate(() => [document.documentElement.lang, document.querySelector('.hello h2').textContent]);
  await page.waitForSelector('.hello h2');
  const [first, title] = await shown();
  t.ok(first === id && title.includes(words.hello), `neues Gerät startet in seiner Sprache: ${title}`);
  await page.tap('[data-lang="de"]');
  await page.waitForFunction(() => document.documentElement.lang === 'de');
  t.ok((await shown())[1].startsWith('Kopfrechnen') && (await page.locator('.ostep').count()) === 1, 'auf der ersten Seite umstellen');
  await page.tap(`[data-lang="${id}"]`);
  await page.waitForFunction((x) => document.documentElement.lang === x, id);
  await page.tap('[data-a="have"]');
  await look('Lernstand übernehmen');
  await page.tap('dialog [data-a="code"]');
  await page.waitForSelector('dialog textarea');
  await page.fill('dialog textarea', 'KK1:kaputt');
  await page.tap('dialog [data-a="use"]');
  await page.waitForSelector('dialog.alert');
  await look('kaputter Code');
  await reply(page, 1);
  await shut();
  for (const go of ['goal', 'level', 'pick']) {
    await page.tap(`[data-go="${go}"]`);
    await look('Einstieg');
  }
  await page.tap('[data-a="back"]');
  await page.tap('[data-start="0"]');
  await look('Lernkarte');
  await begin(page);
  // Tipp, falsche Antwort mit Lösungsweg, Abbrechen
  await page.tap('.lesson .help');
  await answer(page, false);
  await page.tap('.check');
  await look('Lösungsweg');
  await next(page);
  await page.tap('.lhead .xbtn >> nth=0');
  await page.waitForSelector('dialog.alert');
  await look('Rückfrage');
  await reply(page, 0);
  await lesson(page);
  for (let k = 0; k < 9 && (await page.evaluate(() => kk.store.screen?.name === 'results')); k++) {
    await look('Ergebnis');
    if (!k) {
      await page.tap('.result .look');
      await look('Fehler zum Nachlesen');
      await shut();
    }
    await page.waitForTimeout(420);
    await page.locator('.result:not([inert]) .btn').tap();
  }
  await seed(page);
  await page.waitForSelector('#t-learn'); // das Wörterbuch lädt vor dem ersten Bild
  t.ok((await page.evaluate(() => document.documentElement.lang)) === id, 'die Sprache bleibt nach dem Neuladen');
  for (const [n, sheet] of [['.node.cur button', 1], ['.node.done button', 1], ['.node.lock button', 1], ['.jump:visible', 1], ['.pins button', 1]]) {
    await page.locator(n).first().tap();
    await page.waitForSelector('dialog.sheet');
    await look('Blatt ' + n);
    await shut();
  }
  if (await page.locator('.wbar [data-a="week"]').count()) {
    await page.tap('.wbar [data-a="week"]');
    await look('Wochenrückblick');
    await shut();
  }
  await tab(page, 'train');
  await look('Training');
  await page.tap('[data-a="choose"]');
  await look('Eigenes Training');
  await shut();
  for (const kind of ['exam', 'mistakes', 'daily', 'blitz']) {
    await tab(page, 'train');
    await page.tap(`[data-a="${kind}"]`);
    await page.waitForFunction(() => kk.store.screen?.name === 'lesson');
    if (kind === 'blitz') {
      await answer(page);
      await page.tap('.check');
      await page.waitForFunction(() => kk.store.screen?.name === 'results');
    } else if (kind === 'exam') {
      for (let k = 0; k < 20; k++) {
        await answer(page, k % 4 > 0);
        await page.tap('.check');
        await look('Probeprüfung');
      }
      await page.waitForFunction(() => kk.store.screen?.name === 'results');
    } else await lesson(page, [0]);
    await look('Ergebnis ' + kind);
    await results(page);
  }
  await tab(page, 'know');
  await page.fill('#p-know input', words.search);
  t.ok((await page.locator('#p-know .hits mark').count()) > 0, `Suche findet „${words.search}“`);
  await look('Suche');
  await page.fill('#p-know input', '');
  await page.tap('[data-v="formulas"]');
  await look('Formeln');
  await tab(page, 'stats');
  for (const range of ['month', 'all', 'week']) {
    await page.tap(`[data-range="${range}"]`);
    await look('Statistik');
  }
  await tab(page, 'profile');
  await look('Profil');
  await page.tap('[data-a="sync-setup"]');
  await look('Abgleich');
  await shut();
  await page.tap('[data-a="reset"]');
  await look('Zurücksetzen');
  await reply(page, 0);
  await page.tap('[data-a="news"]');
  await look('Das ist neu');
  await page.tap('.news [data-a="close"]');
  await page.waitForFunction(() => !kk.store.screen);
  await page.setViewportSize({ width: 320, height: 568 });
  for (const x of ['learn', 'train', 'know', 'stats', 'profile']) {
    await tab(page, x);
    await look(`${x} auf 320 Pixel`);
  }
  t.ok(!left.size, left.size ? `nicht übersetzt: ${[...left].slice(0, 12).join(' | ')}` : 'jeder Text ist übersetzt');
  // Im Profil zurück auf Deutsch: Man bleibt im Profil, und der Lernstand bleibt gleich
  const before = JSON.stringify(await state(page));
  await page.tap('.set [data-lang="de"]');
  await page.waitForFunction(() => document.documentElement.lang === 'de');
  t.ok((await page.textContent('#p-profile h1')) === 'Dein Fortschritt' && (await page.textContent('#t-learn')) === 'Lernen' && JSON.stringify(await state(page)) === before, 'im Profil umstellen: gleiche Seite, gleicher Lernstand');
  // Wer schon auf Deutsch lernt, behält Deutsch, auch auf einem anderssprachigen Gerät
  await page.evaluate(() => localStorage.removeItem('kopfkapital.sprache'));
  await page.reload();
  t.ok((await page.evaluate(() => document.documentElement.lang)) === 'de', 'nach dem Update bleibt Deutsch eingestellt');
}

// ---------- Abläufe ----------
const runs = {
  englisch: (t) => language(t, 'en', 'en-GB', { hello: 'arithmetic', search: 'interest' }),
  polnisch: (t) => language(t, 'pl', 'pl-PL', { hello: 'pamięci', search: 'odsetki' }),

  async start(t) {
    const page = await t.open(HOME + '?test');
    await onboard(page);
    t.ok(await page.locator('text=Neue Fertigkeit').count(), 'nach dem Einstieg kommt die erste Lernkarte');
    await begin(page);
    await page.waitForTimeout(400);
    // Beenden abbrechen
    await page.tap('[aria-label="Lektion beenden"]');
    await reply(page, 0);
    await page.waitForTimeout(300);
    // Tastatur: Escape fragt nach. Mit der Maus nachgefragt, weitergelernt, getippt: Die Eingabetaste prüft.
    await page.keyboard.press('Escape');
    await page.waitForTimeout(300);
    t.ok(await page.locator('dialog.alert').count(), 'Escape fragt nach, statt die Rückfrage gleich wieder zu schließen');
    await page.keyboard.press('Escape');
    await page.waitForFunction(() => !document.querySelector('dialog'));
    await page.click('[aria-label="Lektion beenden"]');
    await reply(page, 0);
    await page.waitForFunction(() => !document.querySelector('dialog'));
    await page.keyboard.type(await page.evaluate(() => String(kk.store.lesson.question.answer).replace('.', ',')));
    await page.keyboard.press('Enter');
    t.ok((await page.evaluate(() => kk.store.lesson.phase)) === 'feedback', 'nach „Weiterlernen“ prüft die Eingabetaste');
    await next(page);
    await page.waitForFunction(() => kk.store.lesson.phase === 'ask');
    const n = 1 + (await lesson(page, [1]));
    t.ok(n === 9, `Lektion mit einem Fehler: 8 Aufgaben und eine Wiederholung (${n})`);
    const titles = await results(page);
    t.ok(titles[0] === 'Lektion geschafft!' && titles.includes('Serie gestartet!') && titles.includes('Neuer Erfolg!'), 'Ergebnis, Serie und Erfolg: ' + titles.join(' · '));
    await page.waitForTimeout(900);
    const s = await state(page);
    t.ok(s.skills.add.lv === 1 && s.settings.goal === 30 && Object.values(s.days)[0].xp === 10 && Object.keys(s.mistakes).length === 1, 'Stufe, Ziel, XP und Fehler gespeichert');
    t.ok((await page.textContent('#goal')).includes('10/30 XP') && (await page.textContent('#streak')).trim() === '1', 'Kopfzeile zeigt 10/30 XP und Serie 1');
    t.ok((await page.textContent('.node.cur .bubble')) === 'Weiter', 'Lernpfad steht auf „Weiter“');
    await page.reload();
    t.ok(JSON.stringify(await state(page)) === JSON.stringify(s) && !(await page.evaluate(() => kk.store.screen)), 'nach dem Neuladen ist alles noch da');
    // Zweite Lektion über den Pfad, Doppeltipp auf „Prüfen“ nach einem Fehler
    await page.tap('.node.cur button');
    await page.waitForTimeout(500);
    await page.tap('text=Lektion 2 starten');
    await page.waitForFunction(() => kk.store.screen?.name === 'lesson');
    await page.waitForTimeout(400);
    await answer(page, false);
    await page.evaluate(() => {
      document.querySelector('.check').click();
      document.querySelector('.next')?.click();
    });
    t.ok(await page.locator('.panel.no').count(), 'Doppeltipp überspringt den Lösungsweg nicht');
    await next(page);
    await page.waitForTimeout(500);
    await page.tap('[aria-label="Lektion beenden"]');
    await reply(page, 1);
    await page.waitForFunction(() => !kk.store.screen);
    t.ok((await state(page)).skills.add.lv === 1, 'abgebrochene Lektion zählt nicht');
    // Safari mit „Alle Cookies blockieren“: Schon der Zugriff auf localStorage wirft
    const blocked = await t.open(HOME + '?test&still', { init: () => Object.defineProperty(window, 'localStorage', { get() { throw new DOMException('gesperrt', 'SecurityError'); } }) });
    t.ok(await blocked.locator('text=Los geht’s').count(), 'startet auch, wenn der Browser den Speicher sperrt');
  },

  async tabs(t) {
    const page = await t.open(HOME + '?test&still&blitz=2500');
    await seed(page);
    for (const [id, text] of [['learn', 'Rechentricks'], ['train', 'Fehler wiederholen'], ['know', 'Zinsrechnung'], ['stats', 'Lernkalender'], ['profile', 'Erfolge']]) {
      await tab(page, id);
      t.ok((await page.textContent(`#p-${id}`)).includes(text) && !(await wide(page)), `${id}: Inhalt da, nichts ragt hinaus`);
    }
    await tab(page, 'stats');
    for (const r of ['month', 'all', 'week']) {
      await page.tap(`[data-range="${r}"]`);
      t.ok((await page.locator('#p-stats .chart svg').count()) === 3 && !/NaN|undefined|null/.test(await page.innerHTML('#p-stats')), `Statistik „${r}“: drei Diagramme, keine kaputten Werte`);
    }
    const before = await page.textContent('#c-time .chead span');
    await page.locator('#c-time .chart').tap({ position: { x: 30, y: 60 } });
    t.ok((await page.textContent('#c-time .chead span')) !== before, 'Antippen eines Balkens zeigt den Tag');
    await page.locator('.cal').scrollIntoViewIfNeeded();
    await page.locator('.cal .today').click({ force: true });
    t.ok((await page.textContent('.calhead span')) === '25 XP', 'Antippen im Kalender zeigt die XP');
    await tab(page, 'train');
    await page.tap('text=Fehler wiederholen');
    await lesson(page);
    t.ok((await results(page))[0] === 'Alle Fehler erledigt!', 'Fehler wiederholen räumt die Fehler ab');
    await tab(page, 'train');
    await page.tap('text=Blitzrunde');
    await answer(page);
    await page.tap('.check');
    await page.waitForFunction(() => kk.store.screen?.name === 'results');
    t.ok((await state(page)).blitzBest === 1, 'Blitzrunde endet von selbst und zählt den Punkt');
    await results(page);
    await tab(page, 'know');
    await page.tap('.ku[data-u="6"] .foldhead');
    await page.tap('.ku[data-u="6"] .fold button >> nth=0');
    t.ok((await page.textContent('.lcard')).includes('Kapital · Zinssatz'), 'Lernkarte öffnet sich aus „Wissen“');
    await page.tap('.cardhead [data-a=close]');
    await tab(page, 'profile');
    await page.tap('[data-goal="50"]');
    await page.tap('[data-set="sound"]');
    const s = (await state(page)).settings;
    t.ok(s.goal === 50 && s.sound === false && (await page.textContent('#goal')).includes('/50 XP'), 'Tagesziel und Ton umgestellt');
    for (const [q, name] of [['next', 'lesson'], ['daily', 'lesson'], ['mistakes', null]]) {
      await page.goto(HOME + '?test&still&start=' + q);
      const got = await page.evaluate(() => [kk.store.screen?.name ?? null, location.search]);
      t.ok((got[0] === name || got[0] === 'card') && !got[1].includes('start'), `Kurzbefehl ${q}`);
    }
    await page.goto(HOME + '?test&still');
    await page.setViewportSize({ width: 320, height: 568 });
    for (const id of ['learn', 'train', 'know', 'stats', 'profile']) {
      await tab(page, id);
      t.ok(!(await wide(page)), `${id}: passt auch auf 320 Pixel`);
    }
  },

  async wissen(t) {
    const page = await t.open(HOME + '?test');
    await seed(page);
    await tab(page, 'know');
    const field = page.locator('#p-know input');
    const hits = page.locator('#p-know .hits [data-card]');
    t.ok(parseFloat(await field.evaluate((e) => getComputedStyle(e).fontSize)) >= 16, 'Suchfeld: Schrift groß genug, Safari vergrößert die Seite nicht');
    await field.tap();
    await field.pressSequentially('umsatzsteuer');
    t.ok((await hits.filter({ hasText: 'Rabatt' }).locator('mark').textContent()) === 'Umsatzsteuer', 'findet das Thema über ein Stichwort und zeigt die Fundstelle');
    await field.fill('Quantenphysik');
    t.ok((await hits.count()) === 0 && (await page.locator('.hits h2').isVisible()), 'nichts gefunden: Hinweis statt leerer Seite');
    // Der Abgleich bringt einen neuen Stand: Suchtext und Tastatur bleiben
    await field.fill('verdopp');
    await page.evaluate(() => kk.sync.apply(kk.St.normalize(kk.St.compact(kk.store.S))));
    t.ok((await field.inputValue()) === 'verdopp' && (await field.evaluate((e) => e === document.activeElement)), 'neuer Lernstand stört beim Tippen nicht');
    await field.press('Enter');
    t.ok(await field.evaluate((e) => e !== document.activeElement), '„Suchen“ schließt die Tastatur');
    await hits.first().evaluate((b) => (b.click(), b.click()));
    await page.waitForSelector('.lcard');
    await page.waitForTimeout(400);
    t.ok((await page.locator('.lcard').count()) === 1 && (await page.textContent('.lcard h1')) === 'Verdoppeln & Halbieren', 'Treffer öffnet die Lernkarte, auch beim Doppeltipp nur einmal');
    await page.tap('.cardfoot [data-a="practice"]');
    await page.waitForFunction(() => kk.store.screen?.name === 'lesson' && kk.store.lesson.skill === 'dbl');
    await page.waitForTimeout(700);
    await page.tap('[aria-label="Lektion beenden"]');
    await reply(page, 1);
    await page.waitForFunction(() => !kk.store.screen);
    await page.waitForTimeout(500);
    t.ok((await field.inputValue()) === 'verdopp' && (await hits.count()) > 0, 'nach dem Üben stehen die Treffer noch da');
    await page.tap('.wipe');
    t.ok((await field.inputValue()) === '' && (await page.locator('.browse').isVisible()), 'Suche gelöscht: wieder alle Lernkarten');
    // Formelsammlung
    await page.tap('[data-v="formulas"]');
    const [shown, all] = await page.evaluate(async () => [document.querySelectorAll('.formulas b').length, (await import('/js/curriculum/index.js')).UNITS.flatMap((u) => u.skills.flatMap((s) => s.card.filter((b) => b.f))).length]);
    t.ok(shown === all && !(await wide(page)), `Formelsammlung zeigt alle ${all} Formeln`);
    await page.locator('.formulas [data-card="gw"]').tap();
    await page.waitForSelector('.lcard');
    t.ok((await page.textContent('.lcard h1')) === 'Grundwert' && !(await page.locator('.cardfoot [data-a="practice"]').count()), 'Formel führt zur Lernkarte; nicht begonnen: kein „Jetzt üben“');
    await page.waitForTimeout(400);
    await page.tap('.cardhead [data-a="close"]');
    await page.waitForFunction(() => !kk.store.screen);
    await page.waitForTimeout(300);
    await page.locator('.formulas [data-card="gw"]').focus();
    await page.keyboard.press('Enter');
    await page.waitForSelector('.lcard');
    const inCard = await page.evaluate(() => document.activeElement.textContent);
    await page.keyboard.press('Escape');
    await page.waitForFunction(() => !kk.store.screen);
    t.ok(inCard === 'Grundwert' && (await page.evaluate(() => document.activeElement.dataset.card)) === 'gw', 'der Fokus geht in die Karte und danach zurück auf die Formel');
    await page.waitForTimeout(300);
    // Buch-Knopf im Lernpfad: schlägt die Einheit auf, auch wenn noch etwas gesucht wird
    await field.fill('zins');
    await tab(page, 'learn');
    await page.locator('[data-guide="1"]').tap();
    t.ok((await page.locator('.ku.open[data-u="1"]').isVisible()) && (await field.inputValue()) === '', 'Buch-Knopf im Lernpfad öffnet die Lernkarten der Einheit');
    await page.setViewportSize({ width: 320, height: 568 });
    for (const q of ['zins', '%', 'devisen']) {
      await field.fill(q);
      t.ok(!(await wide(page)), `„${q}“: passt auch auf 320 Pixel`);
    }
  },

  async pruefung(t) {
    const page = await t.open(HOME + '?test');
    await seed(page);
    await tab(page, 'train');
    await page.tap('[data-a="exam"]');
    await page.waitForFunction(() => kk.store.screen?.name === 'lesson');
    await page.waitForTimeout(400);
    let told = 0;
    for (let k = 0; k < 20; k++) {
      const id = await page.evaluate(() => kk.store.lesson.question.id);
      await answer(page, k !== 4 && k !== 9);
      await page.tap('.check');
      told += await page.locator('.panel, .flash').count();
      await page.waitForFunction((x) => kk.store.lesson.question.id !== x || kk.store.screen.name === 'results', id);
    }
    await page.waitForFunction(() => kk.store.screen?.name === 'results');
    t.ok(!told, 'während der Probeprüfung verrät nichts, ob es richtig war');
    t.ok((await page.textContent('.result h1')) === 'Note 2: gut!' && (await page.textContent('.result')).includes('90 von 100'), '18 von 20 richtig: Note 2, 90 Punkte');
    await page.waitForTimeout(500);
    await page.tap('.look');
    t.ok((await page.locator('dialog .miss').count()) === 2 && (await page.locator('dialog .miss ol').count()) === 2, 'beide Fehler stehen mit Lösungsweg zum Nachlesen da');
    await page.waitForTimeout(400);
    await page.tap('dialog [data-a="close"]');
    await page.waitForTimeout(900);
    await results(page);
    await page.waitForFunction(() => !kk.store.screen);
    await page.waitForFunction(() => document.querySelector('[data-a="exam"] em').textContent === 'Rekord 90').catch(() => {});
    t.ok((await state(page)).examBest === 90 && (await page.textContent('[data-a="exam"] em')) === 'Rekord 90', 'bestes Ergebnis gespeichert');
    await tab(page, 'profile');
    t.ok((await page.textContent('.shield')).includes('Dein Vorrat ist voll'), 'Profil zeigt den Serienschutz');
  },

  async eigenes(t) {
    const page = await t.open(HOME + '?test');
    await seed(page);
    await tab(page, 'train');
    t.ok(!(await page.locator('[data-a=again]').count()), 'ohne gemerkte Auswahl gibt es kein „Nochmal starten“');
    const go = page.locator('dialog [data-a=start]');
    const topics = () => page.locator('dialog .sec span').textContent();
    await page.tap('[data-a=choose]');
    t.ok((await go.isDisabled()) && (await topics()) === '0 gewählt', 'Blatt offen, ohne Thema kein Start');
    // Ganze Einheit wählen, ein Thema wieder abwählen
    await page.tap('dialog [data-a=unit][data-v="0"]');
    await page.tap('dialog [data-a=fold] >> nth=0');
    await page.tap('dialog [data-a=skill][data-v=add]');
    t.ok((await topics()) === '3 gewählt' && (await page.getAttribute('dialog [data-a=unit][data-v="0"]', 'aria-checked')) === 'mixed', 'Einheit gewählt, ein Thema abgewählt');
    await page.tap('dialog [data-a=mode][data-v=easy]');
    t.ok((await go.textContent()).includes('+5 XP') && (await page.textContent('dialog .pickmode p')).includes('halben XP'), '„Leicht“ gibt die Hälfte und sagt es');
    await page.tap('dialog [data-a=count][data-v="20"]');
    await page.tap('dialog [data-a=mode][data-v=hard]');
    await page.tap('dialog [data-a=close]');
    await page.waitForFunction(() => !document.querySelector('dialog'));
    await page.tap('[data-a=choose]');
    t.ok((await topics()) === '3 gewählt' && (await go.textContent()) === '20 Aufgaben starten+20 XP', 'angefangene Auswahl bleibt nach dem Schließen');
    await page.tap('dialog [data-a=count][data-v="10"]');
    await go.evaluate((b) => (b.click(), b.click()));
    await page.waitForFunction(() => kk.store.screen?.name === 'lesson');
    const plan = () => page.evaluate(() => {
      const l = kk.store.lesson;
      return `${l.kind} ${l.slots} ${[...new Set(l.items.map((x) => x.q.skill))].sort()} ${Math.min(...l.items.map((x) => x.q.level))}`;
    });
    const first = await plan();
    t.ok(first === 'custom 10 div,mul,sub 3', `Training mit genau dieser Auswahl (${first})`);
    const was = await page.evaluate(() => kk.St.todayXP(kk.store.S));
    const n = await lesson(page, [2]);
    const text = await page.textContent('.result');
    const titles = await results(page);
    t.ok(n === 11 && titles[0] === 'Eigenes Training geschafft!' && /10\sAufgaben aus 3 Themen/.test(text), `Ergebnis: ${titles[0]} (${n} Antworten)`);
    t.ok((await page.evaluate(() => kk.St.todayXP(kk.store.S))) === was + 10, '10 XP');
    await page.reload();
    await tab(page, 'train');
    t.ok((await page.textContent('.own')).includes('Subtrahieren, Multiplizieren, Dividieren') && (await page.textContent('.own small')) === '10 Aufgaben · schwer', 'Auswahl ist nach dem Neuladen noch gemerkt');
    await page.tap('[data-a=again]');
    await page.waitForFunction(() => kk.store.screen?.name === 'lesson');
    t.ok((await plan()) === first, 'mit einem Tipp dasselbe Training noch einmal');
    await page.tap('[aria-label="Lektion beenden"]');
    await reply(page, 1);
    await page.waitForFunction(() => !kk.store.screen);
    await page.setViewportSize({ width: 320, height: 568 });
    await page.tap('[data-a=choose]');
    await page.waitForTimeout(700);
    const fits = await page.evaluate(() => {
      const box = document.querySelector('dialog > div');
      const b = document.querySelector('dialog [data-a=start]').getBoundingClientRect();
      return box.scrollWidth <= box.clientWidth && b.top > 0 && b.bottom <= innerHeight;
    });
    t.ok(fits && !(await wide(page)), 'Blatt passt auf 320 Pixel, der Startknopf ist immer zu sehen');
    await page.tap('dialog [data-a=close]');
    await page.waitForFunction(() => !document.querySelector('dialog'));
    // Zurückgesetzt und neu begonnen: Die alte Auswahl gehört zu einem anderen Lernstand
    await tab(page, 'profile');
    await page.tap('[data-a=reset]');
    await reply(page, 1);
    await page.waitForFunction(() => kk.store.screen?.name === 'onboarding');
    await page.evaluate(() => {
      const { store, St } = kk;
      store.S.onboarded = true;
      St.setSkillLevel(store.S, 'mul', 1);
      St.saveLocal(store.S);
    });
    await page.reload();
    await tab(page, 'train');
    t.ok(!(await page.locator('[data-a=again]').count()), 'nach dem Zurücksetzen ist die Auswahl vergessen');
    await page.tap('[data-a=choose]');
    t.ok((await topics()) === '1 gewählt' && !(await go.isDisabled()), 'nur ein Thema begonnen: Es ist schon gewählt');
  },

  async einheit12(t) {
    const page = await t.open(HOME + '?test&still');
    /** Stand mit so vielen fertigen Einheiten; `open`: nur der letzte Tresor fehlt noch */
    const jump = async (units, open) => {
      await page.evaluate(([n, last]) => {
        const { St, store } = kk;
        const s = St.defaultState();
        s.onboarded = true;
        St.completeUnitsBefore(s, n);
        if (last) delete s.reviews.u12;
        St.addDay(s, { xp: 900, n: 60, c: 500, t: 600 });
        St.newAchievements(s);
        s.updatedAt = Date.now();
        St.saveLocal(s);
      }, [units, open]);
      await page.reload();
    };
    await jump(11, false);
    await page.tap('.node.cur button');
    t.ok((await page.textContent('dialog')).includes('Einheit 12 · Bankpraxis') && !(await wide(page)), 'nach elf Einheiten geht es mit Einheit 12 weiter');
    await page.waitForTimeout(500);
    await page.tap('text=Mit der Lernkarte starten');
    t.ok((await page.textContent('.lcard')).includes('Ausgabeaufschlag'), 'zuerst kommt die Lernkarte');
    await begin(page);
    await lesson(page);
    t.ok((await results(page))[0] === 'Lektion geschafft!' && (await state(page)).skills.fon.lv === 1, 'erste Lektion gespielt und gespeichert');
    await jump(12, true);
    await page.tap('.node.cur button');
    await page.waitForTimeout(500);
    await page.tap('text=Tresor öffnen');
    await page.waitForFunction(() => kk.store.screen?.name === 'lesson');
    await lesson(page);
    const text = await page.textContent('.result');
    await results(page);
    const s = await state(page);
    t.ok(text.includes('letzten Tresor') && s.ach.u12 && s.ach.all && s.reviews.u12, 'letzter Tresor geknackt, beide Erfolge da');
  },

  async weiter(t) {
    const page = await t.open(HOME + '?test&still');
    await seed(page);
    const startPractice = (id) =>
      page.evaluate(async (id) => {
        const [{ practice }, { setSeed }] = await Promise.all([import('/js/store.js'), import('/js/util.js')]);
        setSeed(8);
        practice(id);
      }, id);
    const go = async (right) => {
      await answer(page, right);
      await page.tap('.check');
      if (!right) await page.waitForTimeout(350);
      await page.tap('.next');
    };
    const now = () => page.evaluate(() => { const l = kk.store.lesson; return { q: l.question.prompt + l.question.story, i: l.i, done: l.done, hints: l.hints, input: l.input, tips: document.querySelectorAll('.tips li').length }; });
    // Tipp: ein Schritt je Tipp, ein Doppeltipp zählt einmal, die Antwort bleibt möglich
    await startPractice('div');
    const steps = await page.evaluate(() => kk.store.lesson.question.steps);
    await page.dblclick('.help');
    t.ok((await page.locator('.tips li').count()) === 1 && !(await page.textContent('.tips')).includes(steps.at(-1)), 'Tipp zeigt den ersten Schritt, ohne das Ergebnis zu verraten');
    await page.waitForTimeout(450);
    await page.keyboard.type(await page.evaluate(() => { const q = kk.store.lesson.question; return q.type === 'input' ? String(q.answer).replace('.', ',') : q.type === 'tf' ? (q.correct ? '1' : '2') : String(q.correct + 1); }));
    await page.evaluate(() => document.activeElement.closest('.opt')?.blur());
    await page.keyboard.press('Enter');
    t.ok((await page.evaluate(() => kk.store.lesson.phase)) === 'feedback', 'danach prüft die Eingabetaste, statt den nächsten Schritt zu zeigen');
    await page.tap('.next');
    t.ok(!(await page.locator('.tips').count()), 'die nächste Aufgabe beginnt ohne Tipp');
    await go(false);
    await go(true);
    await page.waitForTimeout(450);
    await page.tap('.help');
    if ((await page.evaluate(() => kk.store.lesson.question.type)) === 'input') await page.tap('.keys [data-k="1"]');
    const was = await now();
    // iOS beendet die App: neu laden, weitermachen
    await page.reload();
    t.ok(!(await page.evaluate(() => kk.store.screen)) && (await page.textContent('.resume')).includes('2 / 8'), 'nach dem Neuladen bietet der Lernpfad die Lektion an: 2 von 8');
    await page.tap('.resume .go');
    t.ok(JSON.stringify(await now()) === JSON.stringify(was) && was.tips === 1, 'dieselbe Aufgabe mit Tipp und Eingabe wie vorher');
    if (was.input) await page.tap('.keys [data-k="del"]');
    const before = (await state(page)).skills.div;
    const n = await lesson(page);
    t.ok(n === 6, `noch 5 Aufgaben und eine Wiederholung (${n})`);
    await results(page);
    const after = (await state(page)).skills.div;
    t.ok(after.t === before.t + 9 && after.c === before.c + 8 && after.k === before.k + 7, 'alle 9 Antworten zählen, die 2 mit Tipp nicht im Tempo');
    const gone = async () => !(await page.locator('.resume').count()) && !(await page.evaluate(() => localStorage['kopfkapital.lektion']));
    t.ok(await gone(), 'nach dem Ergebnis ist nichts mehr zum Fortsetzen da');
    // Bewusst beendet
    await startPractice('div');
    await go(true);
    await page.tap('[aria-label="Lektion beenden"]');
    await reply(page, 1);
    await page.reload();
    t.ok(await gone(), 'mit dem X beendet: Lektion ist verworfen');
    // Auf der Rückmeldung unterbrochen, dann über die Karte verworfen
    await startPractice('div');
    await go(true);
    await answer(page, false);
    await page.tap('.check');
    await page.reload();
    await page.tap('.resume .go');
    t.ok((await page.locator('.panel.no').count()) && (await page.locator('.q .wrong').count()), 'auf dem Lösungsweg unterbrochen: Er steht wieder da');
    await page.reload();
    // Eine neue Lektion ohne Antwort lässt die alte liegen
    await startPractice('add');
    await page.tap('[aria-label="Lektion beenden"]');
    await reply(page, 1);
    await page.waitForFunction(() => !kk.store.screen);
    t.ok((await page.textContent('.resume')).includes('1 / 8'), 'eine neue Lektion ohne Antwort überschreibt sie nicht');
    await page.tap('.resume .xbtn');
    await reply(page, 1);
    await page.waitForFunction(() => !document.querySelector('.resume'));
    t.ok(await gone(), 'auf der Karte verworfen');
    // Zweites Fenster: Dort ging es inzwischen weiter, dann wurde die Lektion dort verworfen
    await startPractice('div');
    await go(true);
    await page.reload();
    const other = await t.open(HOME + '?test&still', { context: page.context() });
    await other.tap('.resume .go');
    await answer(other);
    await other.tap('.check');
    await other.tap('.next');
    await page.tap('.resume .go');
    t.ok((await now()).i === 2, 'macht dort weiter, wo das andere Fenster war');
    await page.reload();
    await other.evaluate(() => localStorage.removeItem('kopfkapital.lektion'));
    await page.tap('.resume .go');
    t.ok(!(await page.evaluate(() => kk.store.screen)) && !(await page.locator('.resume').count()), 'im anderen Fenster verworfen: lässt sich nicht mehr fortsetzen');
    await other.close();
    // Kaputt, veraltet, inzwischen zurückgesetzt
    await startPractice('div');
    await go(true);
    const raw = await page.evaluate(() => localStorage['kopfkapital.lektion']);
    const offered = async (text) => {
      // Ohne laufende Lektion, sonst sichert sie sich beim Neuladen selbst
      await page.evaluate((x) => ((kk.store.screen = null), (localStorage['kopfkapital.lektion'] = x)), text);
      await page.reload();
      return page.locator('.resume').count();
    };
    const old = JSON.stringify({ ...JSON.parse(raw), at: Date.now() - 86400000 });
    t.ok((await offered(raw)) === 1 && !(await offered(raw.slice(0, 200))) && !(await offered('{"v":1,"at":1,"lesson":{}}')) && !(await offered(old)) && (await page.locator('.node').count()) > 0, 'kaputte und alte Daten stören den Start nicht');
  },

  /** Tagesaufgaben und Wochenrückblick an einem Montag mit fester Uhr */
  async aufgaben(t) {
    const clock = () => {
      const Real = Date;
      let ahead = new Real(2026, 11, 21, 9).getTime() - Real.now();
      window.__later = (ms) => (ahead += ms);
      window.Date = class extends Real {
        constructor(...a) {
          a.length ? super(...a) : super(Real.now() + ahead);
        }
        static now() {
          return Real.now() + ahead;
        }
      };
    };
    const page = await t.open(HOME + '?test&still', { init: clock });
    // Ohne Lerntage: Aufgaben gibt es schon, einen Rückblick noch nicht
    await page.evaluate(() => {
      const s = kk.St.defaultState();
      s.onboarded = true;
      kk.St.saveLocal(s);
    });
    await page.reload();
    const bar = () => page.textContent('.qbar');
    t.ok((await bar()) === 'Tagesaufgaben0/3' && !(await page.locator('.wbar').count()), 'erster Tag: drei Aufgaben, kein Rückblick');
    await page.evaluate(() => {
      const { St } = kk;
      const s = St.defaultState('2026-12-07');
      s.onboarded = true;
      St.setSkillLevel(s, 'add', 1);
      s.skills.add.seen = true;
      const day = { xp: 20, n: 2, c: 16, t: 20, ms: 200000, rt: 100000, rn: 20, p: 1 };
      for (const d of ['07', '08']) St.addDay(s, day, `2026-12-${d}`);
      for (const d of ['14', '16', '20']) St.addDay(s, day, `2026-12-${d}`);
      // Heute (1 Training, 2 im Lernpfad, 6 Minuten) fehlt noch eine Lektion im Lernpfad
      St.addDay(s, { ...day, ms: 359900 }, '2026-12-21');
      St.saveLocal(s);
    });
    await page.reload();
    t.ok((await bar()) === 'Tagesaufgaben1/3' && (await page.locator('.wbar').count()) === 1, 'Montag: Stand der Aufgaben und Hinweis auf den Rückblick');
    await page.dblclick('.qbar');
    t.ok((await page.locator('dialog .quests li').count()) === 3 && (await page.locator('dialog .quests .done').count()) === 1, 'Blatt zeigt drei Aufgaben, eine geschafft');
    await page.tap('dialog [data-a="close"]');
    await page.tap('.wbar [data-a="week"]');
    const week = await page.textContent('dialog');
    t.ok(week.includes('14.12.–20.12.') && week.includes('Mehr geschafft als davor!') && week.includes('3 von 7') && week.includes('+20'), 'Rückblick vergleicht mit der Woche davor');
    await page.tap('dialog [data-a="close"]');
    await page.reload();
    t.ok(!(await page.locator('.wbar').count()), 'angesehen: Der Hinweis kommt nicht wieder');
    await tab(page, 'stats');
    t.ok(!(await page.locator('.qbar').isVisible()) && (await page.locator('#p-stats .tile.small').count()) % 2 === 0, 'Leiste nur im Lernpfad, Rekorde ohne Lücke');
    await page.tap('.weekcard');
    t.ok((await page.textContent('dialog')).includes('Deine Woche'), 'in der Statistik bleibt der Rückblick abrufbar');
    await page.tap('dialog [data-a="close"]');
    await tab(page, 'learn');
    await page.tap('.node.cur button');
    await page.tap('dialog [data-a="start"]');
    await page.waitForFunction(() => kk.store.screen?.name === 'lesson');
    await lesson(page);
    t.ok((await page.textContent('.bonus.quest')).includes('2 Tagesaufgaben geschafft'), 'Ergebnis nennt die geschafften Aufgaben');
    const titles = await results(page);
    t.ok(titles.includes('Alles erledigt!'), 'alle drei geschafft: eigener Bildschirm (' + titles.join(' · ') + ')');
    await page.waitForFunction(() => document.querySelector('.qbar').textContent === 'Tagesaufgaben geschafft3/3');
    // Nächster Tag, die App lag solange im Hintergrund
    await page.evaluate(() => {
      window.__later(864e5);
      document.dispatchEvent(new Event('visibilitychange'));
    });
    t.ok((await bar()) === 'Tagesaufgaben0/3', 'neuer Tag, neue Aufgaben');
    // Lektion um 23:50 unterbrochen: Das Angebot gilt nach Mitternacht noch kurz und verschwindet dann von selbst
    const offers = [];
    for (const ms of [890 * 6e4, 20 * 6e4, 4 * 36e5]) {
      offers.push(
        await page.evaluate(async (ms) => {
          const { store } = kk;
          window.__later(ms);
          if (ms > 24e6) {
            const [T, L, Saved] = await Promise.all(['store', 'lesson', 'saved'].map((f) => import(`/js/${f}.js`)));
            const l = L.practiceLesson('add', store.S);
            l.key('1');
            l.submit();
            Saved.keep(l, store.S);
            store.saved = Saved.load();
            T.commit();
          } else document.dispatchEvent(new Event('visibilitychange'));
          return document.querySelectorAll('.resume').length;
        }, ms)
      );
    }
    t.ok(offers.join() === '1,1,0', '„Weitermachen?“ läuft nach Mitternacht auch bei offener App ab');
    t.ok(!(await wide(page)), 'nichts ragt über den Rand');
  },

  async klein(t) {
    const small = await t.open(HOME + '?test&still');
    await small.setViewportSize({ width: 320, height: 568 });
    await seed(small);
    await tab(small, 'profile');
    const spot = await small.evaluate(() => {
      const row = document.querySelector('[data-a=reset]');
      document.querySelector('#p-profile').scrollTop = 1e5;
      const r = row.getBoundingClientRect();
      return [215, r.top + 4];
    });
    await small.touchscreen.tap(...spot);
    await small.waitForTimeout(130);
    await small.touchscreen.tap(...spot);
    await small.waitForTimeout(300);
    t.ok((await small.locator('dialog.alert').count()) === 1 && Object.keys((await state(small)).days).length === 40, 'Doppeltipp auf „Zurücksetzen“ löscht nichts');
    await reply(small, 0);
    const over = await small.evaluate(async () => {
      const [{ store }, { resultsView }] = await Promise.all([import('/js/store.js'), import('/js/views/results.js')]);
      const r = { kind: 'skill', skill: 'add', lv: 3, unit: 1, xp: 15, accuracy: 100, ms: 754000, perfect: true, today: store.today, score: 0, fixed: 0, tips: 0, quests: [{ kind: 'p', goal: 3, value: 3, done: true }], missed: [], slots: 8, topics: 1 };
      store.flow = [{ type: 'result', r }];
      const v = resultsView();
      const cover = document.querySelector('#cover');
      cover.hidden = false;
      cover.append(v.el);
      v.start();
      return v.el.querySelector('.three').getBoundingClientRect().bottom - v.el.querySelector('.dockbtn').getBoundingClientRect().top;
    });
    t.ok(over <= 0, 'Ergebnis mit Tagesaufgabe auf 320 × 568: alle Zahlen über dem Knopf');
    await small.close();
    for (const [width, height] of [[320, 568], [375, 553], [390, 664], [750, 342], [667, 325]]) {
      const page = await t.open(HOME + '?test&still');
      await page.setViewportSize({ width, height });
      const [taler, title, button] = await page.evaluate(() => ['.hero .taler', '.hello h1', '.hello + div'].map((q) => document.querySelector(q).getBoundingClientRect().toJSON()));
      t.ok((taler.bottom <= title.top + 2 || taler.right <= title.left) && button.bottom <= height, `${width} × ${height}: Startseite ohne Überlappung, Knopf sichtbar`);
      const bad = await page.evaluate(async () => {
        const [{ store }, { makeQuestion }, { Lesson }, { SKILLS }, { lessonView }, { setSeed }] = await Promise.all(['store', 'engine', 'lesson', 'curriculum/index', 'views/lesson', 'util'].map((f) => import(`/js/${f}.js`)));
        setSeed(11);
        const cover = document.querySelector('#cover');
        cover.innerHTML = '';
        const out = [];
        for (const id of Object.keys(SKILLS)) for (const lv of [1, 2, 3]) for (const tips of [false, true]) {
          const q = makeQuestion(id, lv);
          store.lesson = new Lesson('skill', [q], { skill: id, lv });
          while (tips && store.lesson.hint());
          const v = lessonView();
          cover.append(v.el);
          v.start();
          const box = (s) => v.el.querySelector(s).getBoundingClientRect();
          const dock = box('.dock');
          const el = v.el.querySelector('.q');
          const hidden = q.type === 'input' ? box('.answer').bottom > (dock.left > 50 ? innerHeight : dock.top) + 1 || box('.answer').top < box('.stage').top : el.scrollHeight > el.clientHeight && getComputedStyle(el).overflowY !== 'auto';
          // Eingabefeld über dem Aufgabentext? Es klebt unten, wenn der Text zu lang ist. Mit Tipps darf man scrollen.
          const covered = !tips && q.type === 'input' && q.story && box('.say').bottom > box('.answer').top + 2 && box('.answer').left < box('.say').right;
          if (hidden || covered || dock.bottom > innerHeight + 1 || el.scrollWidth > el.clientWidth) out.push(`${id}/${lv}${tips ? ' mit Tipps' : ''} ${q.prompt}`);
          v.stop();
          v.el.remove();
        }
        return out;
      });
      t.ok(!bad.length, `${width} × ${height}: bei jeder Aufgabe sind Text und Antwortfeld zu sehen${bad.length ? ': ' + bad.slice(0, 3).join(' | ') : ''}`);
    }
  },

  async offline(t) {
    // Wie auf GitHub Pages: im Unterordner, mit Service Worker (ohne ?test)
    let version = 1;
    const server = await serve(PORT + 1, {
      base: BASE,
      patch: (path, body) => {
        if (version === 1) return null;
        if (path.endsWith('sw.js')) return String(body).replace(/const STAMP = '.*'/, "const STAMP = 'neu'");
        return path.endsWith('news.js') && !path.includes('views') ? String(body).replace('NEWS = [', "NEWS = [{ version: '9.9', date: '2027-01-01', items: [{ icon: 'star', tint: 'pri', title: 'Ganz neu', text: 'Test' }] },") : null;
      },
    });
    try {
      const page = await t.open(PAGES);
      await page.evaluate(() => navigator.serviceWorker.ready);
      await page.waitForFunction(() => navigator.serviceWorker.controller);
      const m = await page.evaluate(async () => {
        const r = await fetch(document.querySelector('link[rel=manifest]').href);
        const j = await r.json();
        const icons = await Promise.all(j.icons.map((i) => fetch(new URL(i.src, r.url)).then((x) => x.ok)));
        return { start: new URL(j.start_url, r.url).href, icons: icons.every(Boolean) };
      });
      t.ok(m.start === PAGES && m.icons, 'Manifest zeigt auf den Unterordner, Symbole sind da');
      await page.context().setOffline(true);
      server.closeAllConnections();
      await page.reload();
      t.ok(await page.locator('text=Los geht’s').count(), 'startet ohne Internet');
      await onboard(page);
      t.ok(await page.locator('text=Neue Fertigkeit').count(), 'lernt ohne Internet');
      await page.goto(PAGES + '?start=daily');
      t.ok(await page.locator('#tabs').count(), 'Kurzbefehl startet auch ohne Internet');
      await page.context().setOffline(false);
      // Neue Version: wird als Ganzes geladen und gilt ab dem nächsten Start
      version = 2;
      await page.goto(PAGES);
      for (let i = 0; i < 50 && (await page.evaluate(async () => (await caches.keys()).join())) !== 'kopfkapital-neu'; i++) await page.waitForTimeout(100);
      t.ok(!(await page.locator('.news').count()), 'ohne Update erscheint kein „Das ist neu“');
      await page.reload();
      t.ok((await page.locator('.news h3').allTextContents()).join() === 'Ganz neu', 'nach dem Update: „Das ist neu“ zeigt nur, was seitdem dazukam');
      await page.waitForTimeout(400);
      await page.tap('text=Alles klar');
      await page.locator('.news').waitFor({ state: 'detached' });
      await page.reload();
      t.ok(!(await page.locator('.news').count()), 'beim nächsten Start kommt es nicht noch einmal');
      await tab(page, 'profile');
      const ver = await page.textContent('.ver');
      t.ok(ver.startsWith('Kopfkapital 9.9 '), `neue Version gilt nach dem nächsten Start (${ver})`);
      await page.tap('.ver');
      t.ok((await page.locator('.news h3').count()) > 1, 'im Profil lassen sich alle Neuerungen nachlesen');
      await page.keyboard.press('Escape');
      await page.locator('.news').waitFor({ state: 'detached' });
      t.ok(await page.evaluate(() => JSON.parse(localStorage['kopfkapital.v1']).onboarded), 'der Lernstand bleibt dabei erhalten');
    } finally {
      server.close();
    }
  },

  async abgleich(t) {
    // Nachgebautes GitHub für zwei Geräte
    const TOKEN = 'ghp_' + 'A1b2'.repeat(9);
    const gists = [];
    const github = async (route) => {
      const r = route.request();
      const cors = { 'access-control-allow-origin': '*' };
      const send = (status, body) => route.fulfill({ status, headers: cors, contentType: 'application/json', body: JSON.stringify(body) });
      if (r.headers().authorization !== 'Bearer ' + TOKEN) return send(401, {});
      const id = new URL(r.url()).pathname.split('/')[2];
      if (r.method() === 'GET') return id ? send(gists[id - 1] ? 200 : 404, gists[id - 1] || {}) : send(200, gists);
      const body = r.postDataJSON();
      if (r.method() === 'POST') gists.push({ id: String(gists.length + 1), created_at: '2026-12-22', files: {} });
      const g = r.method() === 'POST' ? gists.at(-1) : gists[id - 1];
      g.files = body.files;
      send(200, g);
    };
    const open = async () => {
      const page = await t.open('about:blank');
      await page.context().route('https://api.github.com/**', github);
      await page.goto(HOME + '?test&still');
      return page;
    };
    const connect = async (page, token) => {
      await page.fill('dialog textarea', token);
      await page.tap('dialog [data-a=connect]');
    };
    const [a, b] = await Promise.all([open(), open()]);
    await seed(a);
    await tab(a, 'profile');
    await a.tap('[data-a=sync-setup]');
    await connect(a, 'KK1:quatsch');
    t.ok((await a.textContent('dialog .err')).includes('nicht wie ein Schlüssel'), 'falscher Text wird erkannt');
    await connect(a, 'ghp_' + 'x'.repeat(36));
    await a.waitForFunction(() => document.querySelector('dialog .err').textContent.includes('nimmt den Schlüssel nicht'));
    await connect(a, TOKEN);
    await a.waitForFunction(() => kk.sync.status === 'ok');
    t.ok((await a.textContent('#sync')).includes('Abgeglichen heute') && gists.length === 1, 'erstes Gerät verbunden, Datei angelegt');
    // Zweites Gerät: gleich beim Einstieg verbinden
    await b.tap('text=Ich habe schon einen Lernstand');
    await b.tap('text=Mit der iPhone-App abgleichen');
    await connect(b, TOKEN);
    await b.waitForFunction(() => kk.sync.status === 'ok' && !kk.store.screen);
    const same = async () => JSON.stringify(await state(a)) === JSON.stringify(await state(b));
    t.ok((await same()) && gists.length === 1, 'zweites Gerät hat denselben Stand, der Einstieg entfällt');
    // Beide lernen gleichzeitig: Beides zählt
    const xp = (s) => Object.values(s.days).reduce((n, d) => n + d.xp, 0);
    const was = xp(await state(a));
    for (const p of [a, b]) {
      await tab(p, 'train');
      await p.tap('text=Tagestraining');
      await lesson(p);
      await results(p);
    }
    const gain = xp(await state(a)) - was + xp(await state(b)) - was;
    await a.evaluate(() => kk.sync.run());
    await b.evaluate(() => kk.sync.run());
    await a.evaluate(() => kk.sync.run());
    t.ok((await same()) && xp(await state(a)) === was + gain, `gleichzeitig gelernt: ${gain} XP zusammengezählt`);
    t.ok(!JSON.stringify(gists).includes('ghp_') && !(await a.evaluate(() => kk.St.exportCode(kk.store.S))).includes('ghp_'), 'der Schlüssel steht weder in der Datei noch im Sicherungscode');
    // Zurücksetzen gilt für beide, danach trennen
    await tab(a, 'profile');
    await a.tap('[data-a=reset]');
    t.ok((await a.textContent('dialog.alert')).includes('auch in der iPhone-App'), 'Zurücksetzen warnt vor dem anderen Gerät');
    await reply(a, 1);
    await a.waitForFunction(() => kk.store.screen?.name === 'onboarding');
    await a.evaluate(() => kk.sync.run());
    await b.evaluate(() => kk.sync.run());
    t.ok(xp(await state(b)) === 0 && (await b.evaluate(() => kk.store.screen?.name)) === 'onboarding', 'zurückgesetzt auf beiden Geräten, auch dort beginnt der Einstieg');
    await a.evaluate(() => kk.sync.disconnect());
    t.ok(!(await a.evaluate(() => localStorage['kopfkapital.abgleich'])), 'nach dem Trennen ist der Schlüssel gelöscht');
  },

  async sicherung(t) {
    const a = await t.open(HOME + '?test&still');
    await seed(a);
    await tab(a, 'profile');
    await a.tap('[data-a=copy]');
    const code = await a.evaluate(() => navigator.clipboard.readText());
    t.ok(code.startsWith('KK1:'), 'Sicherungscode kopiert');
    const b = await t.open(HOME + '?test&still');
    await b.tap('text=Ich habe schon einen Lernstand');
    await b.tap('text=Sicherungscode einfügen');
    await b.fill('dialog textarea', 'KK1:kaputt');
    await b.tap('dialog [data-a=use]');
    await b.waitForSelector('dialog.alert');
    t.ok((await b.textContent('dialog.alert')).includes('nicht geklappt'), 'kaputter Code wird erklärt');
    await reply(b, 1);
    await b.waitForTimeout(100);
    if (!(await b.locator('dialog.sheet').count())) {
      await b.tap('text=Ich habe schon einen Lernstand');
      await b.tap('text=Sicherungscode einfügen');
    }
    await b.fill('dialog textarea', code);
    await b.tap('dialog [data-a=use]');
    await b.waitForFunction(() => !kk.store.screen);
    const [x, y] = [await state(a), await state(b)];
    t.ok(JSON.stringify(x.skills) === JSON.stringify(y.skills) && JSON.stringify(x.days) === JSON.stringify(y.days), 'der ganze Fortschritt ist übernommen');
    // Zwei offene Fenster derselben App
    const c = await t.open(HOME + '?test&still', { context: b.context() });
    await tab(c, 'profile');
    await c.tap('[data-goal="10"]');
    await b.waitForFunction(() => kk.store.S.settings.goal === 10);
    t.ok(true, 'zweites Fenster derselben App zieht mit');
  },

  async konto(t) {
    // Als Claude-Artefakt: Speicher im Konto (window.claude nachgebaut)
    const claude = (cfg) => {
      const calls = (window.__calls = []);
      let body = cfg.remote || null;
      window.claude = {
        use: async (name) => {
          if (name === 'user') return { id: async () => 'u-123', can: async () => cfg.can };
          if (name !== 'db') return null;
          return {
            doc: (path) => ({
              onSnapshot(next) {
                calls.push(['sub', path]);
                setTimeout(() => next({ exists: !!body, data: () => body || undefined, metadata: { fromCache: false } }), 40);
                return () => {};
              },
              async set(data) {
                calls.push(['set', path, data]);
                if (cfg.deny) throw { code: 'invalid_argument' };
                body = data;
              },
            }),
          };
        },
      };
    };
    const sets = (page) => page.evaluate(() => window.__calls.filter((c) => c[0] === 'set'));
    const a = await t.open(HOME + '?test&still', { init: claude, arg: { can: true } });
    await a.waitForTimeout(200);
    t.ok(!(await sets(a)).length, 'unberührter Startzustand wird nicht gespeichert');
    await onboard(a);
    await a.tap('text=Los geht’s >> visible=true');
    await lesson(a);
    await results(a);
    await a.waitForFunction(() => JSON.parse(window.__calls.filter((c) => c[0] === 'set').pop()?.[2].json || '{}').skills?.add?.lv === 1);
    const last = (await sets(a)).at(-1);
    t.ok(last[1] === 'data/users/u-123/progress' && (await sets(a)).length <= 6, 'Stand liegt im eigenen Dokument, wenige Schreibvorgänge');
    await tab(a, 'profile');
    t.ok(!(await a.locator('#sync').count()), 'Abgleich über GitHub wird dort nicht angeboten');
    const b = await t.open(HOME + '?test&still', { init: claude, arg: { can: true, remote: last[2] } });
    await b.waitForFunction(() => !kk.store.screen && kk.store.S.skills.add?.lv === 1);
    t.ok(!(await sets(b)).length, 'zweites Gerät übernimmt den Stand, ohne ihn zurückzuschreiben');
    const c = await t.open(HOME + '?test&still', { init: claude, arg: { can: false } });
    await onboard(c);
    await c.waitForTimeout(200);
    t.ok(!(await c.evaluate(() => window.__calls.length)), 'nur Leserecht: kein Zugriff versucht');
  },
};

const want = process.argv.slice(2);
const names = Object.keys(runs).filter((n) => !want.length || want.includes(n));
const server = await serve(PORT);
const browser = await chromium.launch();
let fails = 0;
await Promise.all(
  names.map(async (name) => {
    const t = new Run(name, browser);
    const t0 = Date.now();
    try {
      await runs[name](t);
    } catch (e) {
      t.ok(false, 'Abbruch: ' + String(e.stack || e).split('\n').filter((l) => !/node_modules|\[2m\s+-\s+(waiting|attempt|retry)/.test(l)).slice(0, 6).join('\n      '));
    }
    t.ok(!t.errors.length, 'keine JavaScript-Fehler' + (t.errors.length ? ': ' + t.errors.join(' | ') : ''));
    fails += t.fails;
    console.log([`${name} (${((Date.now() - t0) / 1000).toFixed(0)} s)`, ...t.lines].join('\n'));
  }),
);
await browser.close();
server.close();
console.log(fails ? `\n${fails} Prüfung(en) fehlgeschlagen` : '\nAlle Prüfungen bestanden');
process.exit(fails ? 1 : 0);
