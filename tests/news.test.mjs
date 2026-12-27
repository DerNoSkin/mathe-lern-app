// „Was ist neu?“: Jede Version hat ihre Neuerungen; die iPhone-App zeigt dieselben, bis zu ihrer eigenen Version
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { NEWS, VERSION, newsSince } from '../js/news.js';
import { icon } from '../js/icons.js';

const read = (f) => readFile(new URL('../' + f, import.meta.url), 'utf8');

test('Neueste Version zuerst, jede mit Neuerungen, Symbolen und Farben', async () => {
  const css = await read('css/app.css');
  const num = (v) => v.split('.').map(Number);
  NEWS.forEach((r, i) => {
    assert.match(r.version, /^\d+(\.\d+)+$/);
    assert.match(r.date, /^\d{4}-\d\d-\d\d$/);
    if (i) {
      const [a, b] = [num(NEWS[i - 1].version), num(r.version)];
      const k = a.findIndex((x, j) => x !== (b[j] ?? 0));
      assert.ok(k >= 0 && a[k] > (b[k] ?? 0), `${NEWS[i - 1].version} steht vor ${r.version}`);
      assert.ok(NEWS[i - 1].date >= r.date);
    }
    assert.ok(r.items.length);
    for (const n of r.items) {
      assert.ok(icon(n.icon).includes('<path') || icon(n.icon).includes('<circle'), n.icon);
      assert.ok(css.includes(`--${n.tint}:`), n.tint);
      assert.ok(n.title.length <= 28 && n.text.length <= 110, n.title);
    }
  });
});

test('Gezeigt wird, was seit der zuletzt gesehenen Version dazukam', () => {
  assert.deepEqual(newsSince(VERSION), []);
  assert.deepEqual(newsSince(null), NEWS.slice(0, 1));
  assert.deepEqual(newsSince('0.1'), NEWS.slice(0, 1));
  NEWS.forEach((r, i) => assert.equal(newsSince(r.version).length, i));
});

test('Die iPhone-App zeigt dieselben Neuerungen; sie liegt höchstens eine Version zurück', async () => {
  const own = (await read('ios/project.yml')).match(/MARKETING_VERSION: "([\d.]+)"/)[1];
  const back = NEWS.findIndex((r) => r.version === own);
  assert.ok(back === 0 || back === 1, own);
  const swift = await read('ios/KopfkapitalCore/Sources/KopfkapitalCore/News.swift');
  const list = [];
  for (const m of swift.matchAll(/Release\(version: "(.+?)", date: "(.+?)"|Item\(icon: "(.+?)", tint: \.(\w+), title: de\("(.+?)"\), text: de\("(.+?)"\)\)/g)) {
    if (m[1]) list.push({ version: m[1], date: m[2], items: [] });
    else list.at(-1).items.push({ icon: m[3], tint: m[4], title: m[5], text: m[6] });
  }
  assert.deepEqual(list, NEWS.slice(back));
  const symbols = await read('ios/Kopfkapital/Graphics.swift');
  for (const n of NEWS.slice(back).flatMap((r) => r.items)) assert.ok(symbols.includes(`case "${n.icon}":`), 'Symbol fehlt in sf(): ' + n.icon);
});
