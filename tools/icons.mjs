// Erzeugt die PNG-App-Symbole der Web- und der iPhone-App aus icons/icon.svg: node tools/icons.mjs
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

// iPhone: normal, dunkel und eingefärbt (ab iOS 18). Bei den letzten beiden bleibt der Hintergrund frei –
// den dunklen Verlauf legt iOS selbst darunter; eingefärbt wird ein Graustufenbild.
const ios = fileURLToPath(new URL('../ios/Kopfkapital/Assets.xcassets/AppIcon.appiconset/', import.meta.url));
const free = svg.replace(/<rect [^>]*\/>/, '');
const IOS = [
  ['AppIcon-1024.png', svg, false],
  ['AppIcon-1024-dark.png', free, true],
  ['AppIcon-1024-tinted.png', `<div style="filter:grayscale(1) brightness(1.2)">${free}</div>`, true],
];

const browser = await chromium.launch();
async function render(path, body, size, omitBackground) {
  const page = await browser.newPage({ viewport: { width: size, height: size }, deviceScaleFactor: 1 });
  await page.setContent(`<!DOCTYPE html><html><body style="margin:0;width:${size}px;height:${size}px;overflow:hidden">${body}</body></html>`);
  await page.screenshot({ path, omitBackground });
  await page.close();
  console.log('geschrieben:', path);
}
for (const [name, size] of SIZES) await render(dir + name, svg, size, false);
for (const [name, body, omitBackground] of IOS) await render(ios + name, body, 1024, omitBackground);
await browser.close();
