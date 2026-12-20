// Ende-zu-Ende-Test im emulierten iPhone (Playwright + Chromium).
// Aufruf: npm run e2e            – nur prüfen
//         SHOTS=pfad npm run e2e  – zusätzlich Screenshots speichern
import { createRequire } from 'node:module';
import { mkdir } from 'node:fs/promises';
import { serve } from './serve.mjs';

const require = createRequire(import.meta.url);
const { chromium, devices } = require('playwright');

const SHOTS = process.env.SHOTS || '';
const PORT = Number(process.env.E2E_PORT) || 8765; // E2E_PORT: für parallele Testläufe
const URL = `http://localhost:${PORT}/?test`;
let fails = 0;

function ok(cond, msg) {
  if (cond) console.log('  ✓ ' + msg);
  else {
    fails++;
    console.log('  ✗ ' + msg);
  }
}

async function shot(page, name) {
  if (!SHOTS) return;
  await page.waitForTimeout(450); // Einblend-Animationen abwarten
  await page.screenshot({ path: `${SHOTS}/${name}.png`, scale: 'css' });
}

const has = async (page, sel) => (await page.locator(sel).count()) > 0;

/** Beantwortet die aktuelle Aufgabe – richtig oder absichtlich falsch. */
async function answer(page, right = true) {
  const a = await page.evaluate(() => window.__kk.answer());
  if (a.type === 'input') {
    const text = right ? a.text : a.text + '7';
    for (const ch of text) await page.click(`#layer [data-k="${ch}"]`);
  } else if (a.type === 'choice') {
    const n = await page.locator('#layer .opt').count();
    await page.click(`#layer .opt[data-v="${right ? a.value : (a.value + 1) % n}"]`);
  } else {
    await page.click(`#layer .opt[data-v="${right ? a.value : !a.value}"]`);
  }
  if (await has(page, '#layer [data-act="check"]:not([disabled])')) await page.click('#layer [data-act="check"]');
}

async function playLesson(page, { wrongAt = [], shotFirst = '' } = {}) {
  let n = 0;
  while (await has(page, '#layer .screen.lesson')) {
    if (n === 0 && shotFirst) await shot(page, shotFirst + '-frage');
    await answer(page, !wrongAt.includes(n));
    await page.waitForSelector('#layer .fb');
    if (n === 0 && shotFirst) await shot(page, shotFirst + '-feedback');
    if (wrongAt[0] === n && shotFirst) await shot(page, shotFirst + '-falsch');
    await page.click('#layer [data-act="next"]');
    n++;
    if (n > 40) throw new Error('Lektion endet nicht');
  }
  return n;
}

async function finishFlow(page, shotName = '') {
  const titles = [];
  let k = 0;
  while (await has(page, '#layer [data-act="flow"]')) {
    titles.push((await page.textContent('#layer h1')).trim());
    if (shotName) await shot(page, `${shotName}-${++k}`);
    await page.click('#layer [data-act="flow"]');
  }
  return titles;
}

const noOverflow = (page) => page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth + 1);

async function main() {
  if (SHOTS) await mkdir(SHOTS, { recursive: true });
  const server = await serve(PORT);
  const browser = await chromium.launch();
  const errors = [];
  try {
    const ctx = await browser.newContext({ ...devices['iPhone 13'], locale: 'de-DE' });
    const page = await ctx.newPage();
    page.on('pageerror', (e) => errors.push(e.message));
    page.on('console', (m) => m.type() === 'error' && errors.push(m.text()));

    console.log('Onboarding');
    await page.goto(URL);
    await page.waitForSelector('#layer .screen.onb');
    await shot(page, '01-willkommen');
    const btn = await page.locator('#layer .hfoot .btn').first().boundingBox();
    ok(btn && btn.y + btn.height <= 844, 'Start-Knopf ohne Scrollen sichtbar');
    await page.click('[data-act="onb"][data-step="goal"]');
    await page.click('[data-act="onb-goal"][data-g="30"]');
    await shot(page, '02-tagesziel');
    await page.click('[data-act="onb"][data-step="level"]');
    await shot(page, '03-einstieg');
    await page.click('[data-act="onb-start"]');
    await page.waitForSelector('#layer .screen.card');
    await shot(page, '04-lernkarte');
    await page.click('[data-act="card-go"]');
    await page.waitForSelector('#layer .screen.lesson');

    console.log('Erste Lektion (ein Fehler)');
    const n1 = await playLesson(page, { wrongAt: [1], shotFirst: '05-lektion' });
    ok(n1 === 9, `8 Aufgaben + 1 Wiederholung (waren ${n1})`);
    const t1 = await finishFlow(page, '06-ergebnis');
    ok(t1[0] === 'Lektion geschafft!', 'Ergebnisbildschirm');
    ok(t1.includes('Serie gestartet!'), 'Serienbildschirm');
    ok(t1.includes('Neuer Erfolg!'), 'Erfolg „Erste Schritte“');
    let s = await page.evaluate(() => window.__kk.S);
    ok(s.skills.add?.lv === 1 && s.onboarded && s.settings.goal === 30, 'Stufe 1, Ziel 30, Onboarding fertig');
    ok(Object.values(s.days)[0]?.xp === 10, '10 XP (nicht fehlerfrei)');
    await shot(page, '07-pfad');
    ok(await noOverflow(page), 'Lernpfad ohne seitliches Scrollen');

    console.log('Neu laden: Fortschritt bleibt');
    await page.reload();
    await page.waitForSelector('#view .node.cur');
    ok(!(await has(page, '#layer .screen')), 'kein Onboarding nach Neuladen');
    ok((await page.textContent('#top')).includes('10'), 'XP in der Kopfzeile');

    console.log('Zweite Lektion (fehlerfrei)');
    await page.click('#view .node.cur');
    await page.waitForSelector('#sheet .sheet');
    await shot(page, '08-knoten');
    await page.click('#sheet [data-act="start"]');
    await page.waitForSelector('#layer .screen.lesson');
    ok((await playLesson(page)) === 8, '8 Aufgaben');
    ok(await has(page, '#layer .badge'), 'Fehlerfrei-Abzeichen');
    await finishFlow(page);
    s = await page.evaluate(() => window.__kk.S);
    ok(s.skills.add.lv === 2 && s.perfect === 1, 'Stufe 2, 1 fehlerfreie Lektion');

    console.log('Training');
    await page.click('#tabs [data-tab="train"]');
    await shot(page, '09-training');
    ok(await noOverflow(page), 'Training ohne seitliches Scrollen');
    await page.click('[data-act="daily"]');
    await page.waitForSelector('#layer .screen.lesson');
    ok((await playLesson(page)) === 10, 'Tagestraining mit 10 Aufgaben');
    const t3 = await finishFlow(page, '10-training');
    ok(t3.includes('Tagesziel erreicht!'), 'Tagesziel-Bildschirm (40 von 30 XP)');

    console.log('Blitzrunde');
    await page.click('[data-act="blitz"]');
    await page.waitForSelector('#layer .timer');
    for (let k = 0; k < 4; k++) await answer(page, k !== 2);
    await shot(page, '11-blitz');
    await page.evaluate(() => (window.__kk.L.blitzEnd = Date.now() + 300));
    await page.waitForSelector('#layer .screen.result', { timeout: 3000 });
    ok((await page.textContent('#layer h1')).includes('Zeit um'), 'Blitzrunde endet');
    await finishFlow(page);
    s = await page.evaluate(() => window.__kk.S);
    ok(s.blitzBest === 3, `Blitz-Rekord 3 (ist ${s.blitzBest})`);

    console.log('Wissen');
    await page.click('#tabs [data-tab="know"]');
    await page.click('#ku-6 summary');
    await shot(page, '12-wissen');
    ok(await noOverflow(page), 'Wissen ohne seitliches Scrollen');
    await page.click('#ku-6 [data-act="card"]');
    await page.waitForSelector('#layer .screen.card');
    await shot(page, '13-lernkarte-zinsen');
    await page.click('#layer [data-act="card-close"]');

    console.log('Profil');
    await page.click('#tabs [data-tab="profile"]');
    ok((await page.locator('.col').count()) === 7, 'Wochendiagramm mit 7 Tagen');
    await shot(page, '14-profil');
    ok(await noOverflow(page), 'Profil ohne seitliches Scrollen');
    await page.click('[data-act="goal"][data-g="20"]');
    await page.click('[data-act="sound"]');
    s = await page.evaluate(() => window.__kk.S);
    ok(s.settings.goal === 20 && s.settings.sound === false, 'Einstellungen gespeichert');
    const code = await page.evaluate(async () => (await import('./js/state.js')).exportCode(window.__kk.S));
    ok(code.startsWith('KK1:'), 'Sicherungscode erzeugt');

    console.log('Einstufungstest bis Einheit 3');
    await page.click('#tabs [data-tab="learn"]');
    await page.click('#view .jump[data-u="2"]');
    await page.click('#sheet [data-act="jump-go"]');
    await page.waitForSelector('#layer .screen.lesson');
    await playLesson(page, { wrongAt: [3] });
    const t4 = await finishFlow(page);
    ok(t4[0] === 'Test bestanden!', 'Test mit 1 Fehler bestanden');
    s = await page.evaluate(() => window.__kk.S);
    ok(s.reviews.u1 && s.reviews.u2 && s.skills.est?.lv === 3, 'Einheiten 1 und 2 freigeschaltet');
    await shot(page, '15-pfad-einheit3');

    console.log('Zurücksetzen und Wiederherstellen');
    await page.click('#tabs [data-tab="profile"]');
    await page.click('[data-act="reset"]');
    await page.click('.dlg [data-r="1"]');
    await page.waitForSelector('#layer .screen.onb');
    s = await page.evaluate(() => window.__kk.S);
    ok(!s.onboarded && !Object.keys(s.skills).length, 'Fortschritt gelöscht');
    await page.click('[data-act="onb-restore"]');
    await page.fill('.dlg textarea', code);
    await page.click('.dlg [data-r="1"]');
    await page.click('.dlg [data-r="1"]');
    await page.waitForSelector('#view .node');
    s = await page.evaluate(() => window.__kk.S);
    ok(s.onboarded && s.skills.add?.lv === 2 && s.blitzBest === 3, 'Fortschritt aus Code wiederhergestellt');

    console.log('Dunkles Design');
    await page.emulateMedia({ colorScheme: 'dark' });
    await page.click('#tabs [data-tab="learn"]');
    await shot(page, '16-dunkel-pfad');
    await page.click('#view .node.cur');
    await page.click('#sheet [data-act="start"]');
    await page.waitForSelector('#layer .screen');
    if (await has(page, '#layer .screen.card')) await page.click('[data-act="card-go"]');
    await answer(page, false);
    await page.waitForSelector('#layer .fb');
    await shot(page, '17-dunkel-falsch');
    await page.click('#layer [data-act="quit"]');
    await page.click('.dlg [data-r="1"]');
    await page.click('#tabs [data-tab="profile"]');
    await shot(page, '18-dunkel-profil');
    await ctx.close();

    console.log('Kleines iPhone (SE)');
    const ctx2 = await browser.newContext({ ...devices['iPhone SE'], locale: 'de-DE' });
    const p2 = await ctx2.newPage();
    p2.on('pageerror', (e) => errors.push(e.message));
    await p2.goto(URL);
    await p2.waitForSelector('#layer .screen.onb');
    await shot(p2, '19-se-willkommen');
    const b2 = await p2.locator('#layer .hfoot .btn').first().boundingBox();
    ok(b2 && b2.y + b2.height <= 667, 'Start-Knopf auf dem SE sichtbar');
    await p2.click('[data-act="onb"][data-step="goal"]');
    await p2.click('[data-act="onb"][data-step="level"]');
    await p2.click('[data-act="onb-start"]');
    await p2.click('[data-act="card-go"]');
    await p2.waitForSelector('#layer .screen.lesson');
    const cb = await p2.locator('#layer [data-act="check"]').boundingBox();
    ok(cb && cb.y + cb.height <= 667, 'Prüfen-Knopf auf dem SE ohne Scrollen sichtbar');
    await shot(p2, '20-se-lektion');
    await ctx2.close();
  } finally {
    await browser.close();
    server.close();
  }
  ok(errors.length === 0, 'keine JavaScript-Fehler' + (errors.length ? ': ' + errors.join(' | ') : ''));
  console.log(fails ? `\n${fails} Prüfung(en) fehlgeschlagen` : '\nAlle Prüfungen bestanden');
  process.exit(fails ? 1 : 0);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
