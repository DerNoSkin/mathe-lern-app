// Ende-zu-Ende-Test der Speicherung im Claude-Konto (als Claude-Artefakt).
// Die Laufzeit (window.claude mit db und user) wird nachgebaut; geprüft wird,
// was die App speichert, wann sie es speichert und wie sie ohne Schreibrecht reagiert.
// Aufruf: node tools/e2e-cloud.mjs
import { createRequire } from 'node:module';
import { serve } from './serve.mjs';

const require = createRequire(import.meta.url);
const { chromium, devices } = require('playwright');

const PORT = (Number(process.env.E2E_PORT) || 8765) + 1;
const URL = `http://localhost:${PORT}/?test`;
const DOC = 'data/users/u-123/progress';
let fails = 0;

function ok(cond, msg) {
  if (cond) console.log('  ✓ ' + msg);
  else {
    fails++;
    console.log('  ✗ ' + msg);
  }
}

/** Läuft in der Seite: nachgebaute Claude-Laufzeit mit einem Dokumentspeicher. */
function fakeClaude(cfg) {
  const calls = (window.__calls = []);
  let body = cfg.remote || null;
  const later = (ms) => new Promise((r) => setTimeout(r, ms));
  window.claude = {
    use: async (name) => {
      await later(20);
      if (name === 'user') return { id: async () => 'u-123', can: async () => cfg.can };
      if (name !== 'db') return null;
      return {
        doc: (path) => ({
          path,
          onSnapshot(next) {
            calls.push(['sub', path]);
            setTimeout(() => next({ exists: !!body, data: () => body || undefined, metadata: { fromCache: false, hasPendingWrites: false } }), 60);
            return () => {};
          },
          async set(data) {
            calls.push(['set', path, data]);
            await later(30);
            if (cfg.deny) throw { code: 'invalid_argument', message: 'nur Leserecht' };
            body = data;
          },
        }),
      };
    },
  };
}

const has = async (page, sel) => (await page.locator(sel).count()) > 0;
const calls = (page, kind) => page.evaluate((k) => window.__calls.filter((c) => c[0] === k), kind);

async function answerRight(page) {
  const a = await page.evaluate(() => window.__kk.answer());
  if (a.type === 'input') for (const ch of a.text) await page.click(`#layer [data-k="${ch}"]`);
  else await page.click(`#layer .opt[data-v="${a.value}"]`);
  if (await has(page, '#layer [data-act="check"]:not([disabled])')) await page.click('#layer [data-act="check"]');
}

async function onboardAndLearn(page) {
  await page.waitForSelector('#layer .screen.onb');
  await page.click('[data-act="onb"][data-step="goal"]');
  await page.click('[data-act="onb-goal"][data-g="30"]');
  await page.click('[data-act="onb"][data-step="level"]');
  await page.click('[data-act="onb-start"]');
  await page.click('[data-act="card-go"]');
  let n = 0;
  while (await has(page, '#layer .screen.lesson')) {
    await answerRight(page);
    await page.waitForSelector('#layer .fb');
    await page.click('#layer [data-act="next"]');
    if (++n > 40) throw new Error('Lektion endet nicht');
  }
  while (await has(page, '#layer [data-act="flow"]')) await page.click('#layer [data-act="flow"]');
}

async function storeText(page) {
  await page.click('#tabs [data-tab="profile"]');
  await page.waitForSelector('#view .store');
  return page.textContent('#view .store');
}

async function open(browser, cfg, errors) {
  const ctx = await browser.newContext({ ...devices['iPhone 13'], locale: 'de-DE' });
  await ctx.addInitScript(fakeClaude, cfg);
  const page = await ctx.newPage();
  page.on('pageerror', (e) => errors.push(e.message));
  page.on('console', (m) => m.type() === 'error' && errors.push(m.text()));
  await page.goto(URL);
  return { ctx, page };
}

async function main() {
  const server = await serve(PORT);
  const browser = await chromium.launch();
  const errors = [];
  try {
    console.log('Konto: speichern');
    let { ctx, page } = await open(browser, { can: true }, errors);
    await page.waitForSelector('#layer .screen.onb');
    await page.waitForTimeout(400);
    ok((await calls(page, 'sub')).some((c) => c[1] === DOC), 'eigenes Dokument abonniert');
    ok(!(await calls(page, 'set')).length, 'unberührter Startzustand wird nicht gespeichert');
    await onboardAndLearn(page);
    await page.waitForFunction(() => {
      const s = window.__calls.filter((c) => c[0] === 'set').pop();
      return s && JSON.parse(s[2].json).skills?.add?.lv === 1;
    });
    await page.waitForTimeout(300);
    const sets = await calls(page, 'set');
    const last = sets.at(-1);
    const saved = JSON.parse(last[2].json);
    ok(last[1] === DOC && last[2].v === 1 && last[2].at === saved.updatedAt, 'Dokument {v, at, json} am richtigen Ort');
    ok(saved.onboarded && saved.settings.goal === 30 && Object.values(saved.days)[0]?.xp === 15, 'Stand mit Ziel, Stufe und 15 XP gespeichert');
    ok(sets.length <= 6, `nur bei Änderungen gespeichert (${sets.length} Schreibvorgänge)`);
    ok((await storeText(page)).includes('Claude-Konto'), 'Profil: „im Claude-Konto gespeichert“');
    const remote = last[2];
    await ctx.close();

    console.log('Zweites Gerät');
    ({ ctx, page } = await open(browser, { can: true, remote }, errors));
    await page.waitForFunction(() => window.__kk?.S.skills?.add?.lv === 1);
    await page.waitForSelector('#view .node.cur');
    ok(!(await has(page, '#layer .screen.onb')), 'kein Onboarding, Stand aus dem Konto übernommen');
    ok((await page.evaluate(() => window.__kk.S.settings.goal)) === 30, 'Tagesziel übernommen');
    await page.waitForTimeout(300);
    ok(!(await calls(page, 'set')).length, 'übernommener Stand wird nicht gleich zurückgeschrieben');
    await ctx.close();

    console.log('Nur Leserecht');
    ({ ctx, page } = await open(browser, { can: false }, errors));
    await onboardAndLearn(page);
    await page.waitForTimeout(300);
    ok(!(await calls(page, 'sub')).length && !(await calls(page, 'set')).length, 'kein Zugriff auf den Speicher versucht');
    ok((await storeText(page)).includes('auf diesem Gerät gespeichert'), 'Profil: „auf diesem Gerät gespeichert“');
    await ctx.close();

    console.log('Schreiben abgelehnt');
    ({ ctx, page } = await open(browser, { deny: true }, errors));
    await onboardAndLearn(page);
    await page.waitForTimeout(300);
    ok((await calls(page, 'set')).length === 1, 'nach der Ablehnung kein weiterer Schreibversuch');
    ok((await storeText(page)).includes('auf diesem Gerät gespeichert'), 'Profil: „auf diesem Gerät gespeichert“');
    ok((await page.evaluate(() => window.__kk.S.skills.add?.lv)) === 1, 'Fortschritt bleibt erhalten');
    await ctx.close();

    ok(!errors.length, 'keine JavaScript-Fehler' + (errors.length ? ': ' + errors.join(' | ') : ''));
  } finally {
    await browser.close();
    server.close();
  }
  console.log(fails ? `\n${fails} Prüfung(en) fehlgeschlagen` : '\nAlle Prüfungen bestanden');
  process.exit(fails ? 1 : 0);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
