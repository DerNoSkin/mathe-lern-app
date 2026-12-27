// Abgleich gegen ein nachgebautes GitHub: zwei Geräte, Ausfälle, verlorene Antworten, Zurücksetzen.
import test from 'node:test';
import assert from 'node:assert/strict';
import * as St from '../js/state.js';
import { Sync, FILE, isToken } from '../js/sync.js';

const TOKEN = 'ghp_' + 'a'.repeat(36);

function github({ scope = true } = {}) {
  const gists = new Map();
  const g = { gists, online: true, loseReply: false, log: [], token: TOKEN, before: null };
  const reply = (status, body) => ({ ok: status < 300, status, headers: new Map(), json: async () => structuredClone(body) });
  g.fetch = async (url, { method, headers, body, cache }) => {
    if (!g.online) throw new TypeError('Failed to fetch');
    assert.equal(cache, 'no-store');
    const path = url.replace('https://api.github.com/gists', '');
    g.log.push(method + ' ' + path.replace(/\?.*/, ''));
    if (headers.Authorization !== 'Bearer ' + g.token) return reply(401, {});
    let res;
    if (method === 'GET' && path.startsWith('?')) res = reply(200, scope && /page=1$/.test(path) ? [...gists.values()] : []);
    else if (method === 'GET') res = gists.has(path.slice(1)) ? reply(200, gists.get(path.slice(1))) : reply(404, {});
    else if (!scope) res = reply(404, {});
    else {
      await g.before?.();
      const id = method === 'POST' ? 'g' + (gists.size + 1) : path.slice(1);
      if (method === 'PATCH' && !gists.has(id)) return reply(404, {});
      const gist = { id, created_at: gists.get(id)?.created_at || '2026-12-22T0' + gists.size, files: JSON.parse(body).files };
      if (method === 'POST') assert.equal(JSON.parse(body).public, false);
      gists.set(id, gist);
      res = reply(200, gist);
    }
    if (g.loseReply && method !== 'GET') {
      g.loseReply = false;
      throw new TypeError('Verbindung weg');
    }
    return res;
  };
  return g;
}

function device(g, state = St.defaultState('2026-12-01')) {
  const mem = new Map();
  const storage = { getItem: (k) => mem.get(k) ?? null, setItem: (k, v) => mem.set(k, v), removeItem: (k) => mem.delete(k) };
  const d = { state, mem };
  const make = () => (d.sync = new Sync({ get: () => d.state, apply: (s) => (d.state = s), fetch: g.fetch, storage }));
  make();
  d.restart = make;
  let clock = 1000;
  d.learn = (xp, day = '2026-12-22', skill = 'add') => {
    St.addDay(d.state, { xp, n: 1, c: 7, t: 8, ms: 60000, rt: 8000, rn: 8, p: 1 }, day);
    for (let k = 0; k < 8; k++) St.recordAnswer(d.state, skill, k > 0, 1000, day);
    d.state.updatedAt = device.now = (device.now || 1000) + ++clock;
  };
  return d;
}
const same = (a, b) => assert.equal(St.toJSON(a.state), St.toJSON(b.state));

test('Schlüssel erkennen', () => {
  assert.ok(isToken(TOKEN) && isToken(' github_pat_' + 'x'.repeat(40) + '\n'));
  assert.ok(!isToken('KK1:abc') && !isToken('') && !isToken('ghp_kurz'));
});

test('Zweites Gerät bekommt den Stand, danach läuft es in beide Richtungen', async () => {
  const g = github();
  const web = device(g);
  const phone = device(g);
  web.learn(15);
  await web.sync.connect(TOKEN);
  assert.equal(g.gists.size, 1);
  await phone.sync.connect(TOKEN);
  assert.equal(g.gists.size, 1, 'keine zweite Datei');
  same(web, phone);
  phone.learn(10);
  await phone.sync.run();
  await web.sync.run();
  assert.equal(St.totalXP(web.state), 25);
  same(web, phone);
});

test('Ohne Netz auf beiden Geräten gelernt: alles zählt, nichts doppelt', async () => {
  const g = github();
  const web = device(g);
  const phone = device(g);
  web.learn(10);
  await web.sync.connect(TOKEN);
  await phone.sync.connect(TOKEN);
  g.online = false;
  web.learn(15);
  phone.learn(20);
  phone.learn(5, '2026-12-22', 'sub');
  await web.sync.run();
  await phone.sync.run();
  assert.equal(web.sync.status, 'offline');
  g.online = true;
  for (const d of [web, phone, web, phone, web]) await d.sync.run();
  assert.equal(St.totalXP(web.state), 50);
  assert.equal(St.lessonsDone(web.state), 4);
  assert.equal(web.state.skills.add.t, 24);
  assert.equal(web.state.skills.add.k, 24);
  assert.equal(web.state.days['2026-12-22'].rn, 32);
  same(web, phone);
});

test('Nichts Neues: es wird nur gelesen', async () => {
  const g = github();
  const web = device(g);
  web.learn(10);
  await web.sync.connect(TOKEN);
  g.log.length = 0;
  web.restart();
  await web.sync.run();
  assert.deepEqual(g.log, ['GET /g1']);
  assert.equal(web.sync.status, 'ok');
});

test('Antwort beim Schreiben verloren: beim nächsten Mal wird nicht doppelt gezählt', async () => {
  const g = github();
  const web = device(g);
  const phone = device(g);
  web.learn(10);
  await web.sync.connect(TOKEN);
  await phone.sync.connect(TOKEN);
  web.learn(15);
  g.loseReply = true;
  await web.sync.run();
  assert.equal(web.sync.status, 'offline');
  phone.learn(20);
  await phone.sync.run();
  web.restart();
  await web.sync.run();
  assert.equal(St.totalXP(web.state), 45);
  await phone.sync.run();
  same(web, phone);
});

test('Beide schreiben im selben Moment: niemand verliert seinen Stand', async () => {
  const g = github();
  const web = device(g);
  const phone = device(g);
  web.learn(10);
  await web.sync.connect(TOKEN);
  await phone.sync.connect(TOKEN);
  web.learn(15);
  phone.learn(40);
  let once = true;
  g.before = async () => {
    if (!once) return;
    once = false;
    await phone.sync.run(); // schreibt zwischen Lesen und Schreiben des anderen
  };
  await web.sync.run();
  g.before = null;
  for (const d of [phone, web, phone]) await d.sync.run();
  assert.ok(St.totalXP(web.state) >= 50, String(St.totalXP(web.state)));
  same(web, phone);
});

test('Während des Abgleichs gelernt: kommt gleich hinterher', async () => {
  const g = github();
  const web = device(g);
  web.learn(10);
  await web.sync.connect(TOKEN);
  let once = true;
  web.learn(5);
  g.before = async () => {
    if (!once) return;
    once = false;
    web.learn(15);
    web.sync.run();
  };
  await web.sync.run();
  const file = JSON.parse(g.gists.get('g1').files[FILE].content);
  assert.equal(St.totalXP(St.normalize(file.state)), 30);
  assert.equal(St.totalXP(web.state), 30);
});

test('Zurücksetzen gilt auf allen Geräten', async () => {
  const g = github();
  const web = device(g);
  const phone = device(g);
  web.learn(10);
  await web.sync.connect(TOKEN);
  await phone.sync.connect(TOKEN);
  web.state = St.defaultState();
  web.state.resetAt = web.state.updatedAt = (device.now += 1000);
  await web.sync.run();
  await phone.sync.run();
  assert.equal(St.totalXP(phone.state), 0);
  phone.learn(10);
  await phone.sync.run();
  await web.sync.run();
  assert.equal(St.totalXP(web.state), 10);
});

test('Einstellungen: die Änderung zählt, egal wer zuletzt gelernt hat', async () => {
  const g = github();
  const web = device(g);
  const phone = device(g);
  web.learn(10);
  await web.sync.connect(TOKEN);
  await phone.sync.connect(TOKEN);
  web.state.settings.goal = 50;
  web.state.updatedAt = device.now += 1;
  phone.learn(10);
  for (const d of [web, phone, web]) await d.sync.run();
  assert.equal(phone.state.settings.goal, 50);
  assert.equal(web.state.settings.goal, 50);
});

test('Töne, Vibration und Erinnerung stellt jedes Gerät für sich ein', async () => {
  const g = github();
  const phone = device(g);
  phone.state.settings = { ...phone.state.settings, reminder: true, reminderHour: 7, haptics: false };
  phone.learn(10);
  await phone.sync.connect(TOKEN);
  const web = device(g);
  web.state.settings.sound = false;
  web.learn(5, '2026-12-20');
  await web.sync.connect(TOKEN);
  for (const d of [phone, web, phone]) await d.sync.run();
  assert.deepEqual([phone.state.settings.reminder, phone.state.settings.reminderHour, phone.state.settings.haptics, phone.state.settings.sound], [true, 7, false, true]);
  assert.deepEqual([web.state.settings.reminder, web.state.settings.haptics, web.state.settings.sound], [false, true, false]);
  assert.equal(St.totalXP(web.state), 15);
  // Unterschiedliche Einstellungen allein lösen kein Schreiben aus
  g.log.length = 0;
  for (const d of [phone, web, phone]) await d.sync.run();
  assert.ok(g.log.every((x) => x.startsWith('GET')), g.log.join());
});

test('In den Hintergrund: ausstehender Abgleich läuft sofort', async () => {
  const g = github();
  const web = device(g);
  await web.sync.connect(TOKEN);
  g.log.length = 0;
  web.sync.flush();
  assert.equal(g.log.length, 0);
  web.learn(10);
  web.sync.soon(60000);
  web.sync.flush();
  await web.sync.running;
  assert.equal(web.sync.status, 'ok');
  assert.ok(g.log.some((x) => x.startsWith('PATCH')));
});

test('Fehlerhafte Schlüssel werden abgelehnt und nicht behalten', async () => {
  const g = github();
  const web = device(g);
  await assert.rejects(web.sync.connect('ghp_' + 'b'.repeat(36)), { code: 'auth' });
  assert.ok(!web.sync.connected);
  const none = device(github({ scope: false }));
  await assert.rejects(none.sync.connect(TOKEN), { code: 'scope' });
  assert.ok(!none.sync.connected);
});

test('Schlüssel später widerrufen: Hinweis, Fortschritt bleibt', async () => {
  const g = github();
  const web = device(g);
  web.learn(10);
  await web.sync.connect(TOKEN);
  g.token = 'anders';
  web.learn(10);
  await web.sync.run();
  assert.equal(web.sync.status, 'auth');
  assert.ok(web.sync.connected);
  assert.equal(St.totalXP(web.state), 20);
});

test('Datei gelöscht: wird neu angelegt; beschädigt: wird nicht überschrieben', async () => {
  const g = github();
  const web = device(g);
  web.learn(10);
  await web.sync.connect(TOKEN);
  g.gists.clear();
  web.learn(10);
  await web.sync.run();
  assert.equal(web.sync.status, 'ok');
  assert.equal(St.totalXP(web.state), 20);
  const gist = [...g.gists.values()][0];
  gist.files[FILE].content = '{"app":"kopf';
  await web.sync.run();
  assert.equal(web.sync.status, 'broken');
  assert.equal(gist.files[FILE].content, '{"app":"kopf');
});

test('Trennen: Fortschritt bleibt, der Schlüssel ist weg', async () => {
  const g = github();
  const web = device(g);
  web.learn(10);
  await web.sync.connect(TOKEN);
  web.sync.disconnect();
  assert.equal(web.mem.size, 0);
  g.log.length = 0;
  await web.sync.run();
  web.sync.soon(0);
  assert.deepEqual(g.log, []);
  assert.equal(St.totalXP(web.state), 10);
});
