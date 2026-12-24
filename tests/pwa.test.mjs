// Installierbare App: Dateiliste und Prüfsumme des Service Workers, Manifest, alle Verweise vorhanden
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFile, access } from 'node:fs/promises';
import { build } from '../tools/sw.mjs';

const root = new URL('..', import.meta.url);
const read = (f) => readFile(new URL(f, root), 'utf8');
const there = (f) => access(new URL(f, root));

test('sw.js kennt den aktuellen Stand (sonst: node tools/sw.mjs)', async () => {
  const { old, text } = await build();
  assert.ok(old === text, 'sw.js ist veraltet – node tools/sw.mjs laufen lassen');
});

test('Jeder Import und jeder Verweis zeigt auf eine vorhandene Datei, die offline dabei ist', async () => {
  const { files } = await build();
  for (const f of files.filter((x) => x.endsWith('.js'))) {
    for (const [, to] of (await read(f)).matchAll(/from '(\.[^']+)'/g)) {
      const path = new URL(to, 'http://x/' + f).pathname.slice(1);
      assert.ok(files.includes(path), `${f} braucht ${path}`);
    }
  }
  for (const [, to] of (await read('index.html')).matchAll(/(?:src|href)="([^"#]+)"/g)) {
    assert.ok(!/^https?:/.test(to), 'Fremde Datei: ' + to);
    assert.ok(files.includes(to), `index.html braucht ${to}`);
  }
});

test('Manifest: installierbar und auch in einem Unterordner lauffähig', async () => {
  const m = JSON.parse(await read('manifest.webmanifest'));
  assert.equal(m.display, 'standalone');
  assert.equal(m.start_url, './');
  assert.equal(m.scope, './');
  for (const i of m.icons) await there(i.src);
  for (const size of ['192x192', '512x512']) assert.ok(m.icons.some((i) => i.sizes === size));
  assert.ok(m.icons.some((i) => i.purpose === 'maskable'));
  for (const s of m.shortcuts) assert.match(s.url, /^\.\/\?start=(next|daily|blitz|mistakes)$/);
});
