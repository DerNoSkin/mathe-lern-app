// Erzeugt die PNG-App-Symbole aus icons/icon.svg: node tools/icons.mjs
import { createRequire } from 'node:module';
import { readFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright');
const dir = fileURLToPath(new URL('../icons/', import.meta.url));
const svg = (await readFile(dir + 'icon.svg', 'utf8')).replace(/width="512" height="512"/, 'width="100%" height="100%"');

const SIZES = [
  ['apple-touch-icon.png', 180],
  ['icon-192.png', 192],
  ['icon-512.png', 512],
  ['icon-maskable-512.png', 512],
];

const browser = await chromium.launch();
for (const [name, size] of SIZES) {
  const page = await browser.newPage({ viewport: { width: size, height: size }, deviceScaleFactor: 1 });
  await page.setContent(`<!DOCTYPE html><html><body style="margin:0;width:${size}px;height:${size}px;overflow:hidden">${svg}</body></html>`);
  await page.screenshot({ path: dir + name, omitBackground: false });
  await page.close();
  console.log('geschrieben:', name);
}
await browser.close();
