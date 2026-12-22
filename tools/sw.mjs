// Dateiliste und Prüfsumme in sw.js aktualisieren: node tools/sw.mjs
import { readFile, writeFile, readdir } from 'node:fs/promises';
import { createHash } from 'node:crypto';
import { fileURLToPath } from 'node:url';

const ROOT = fileURLToPath(new URL('..', import.meta.url));

export async function build() {
  const list = async (dir) =>
    (await readdir(ROOT + dir, { withFileTypes: true, recursive: true }))
      .filter((f) => f.isFile())
      .map((f) => `${f.parentPath}/${f.name}`.replaceAll('\\', '/').slice(ROOT.length));
  const files = ['index.html', 'manifest.webmanifest', ...(await list('css')), ...(await list('icons')), ...(await list('js'))].sort();
  const hash = createHash('sha256');
  for (const f of files) hash.update(f).update(await readFile(ROOT + f));
  const old = await readFile(ROOT + 'sw.js', 'utf8');
  const text = old
    .replace(/const STAMP = '.*';/, `const STAMP = '${hash.digest('hex').slice(0, 10)}';`)
    .replace(/const FILES = \[[^\]]*\];/, `const FILES = [\n${['./', ...files.filter((f) => f !== 'index.html')].map((f) => `  '${f}',`).join('\n')}\n];`);
  return { old, text, files };
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const { old, text } = await build();
  if (old !== text) await writeFile(ROOT + 'sw.js', text);
  console.log(old === text ? 'sw.js ist aktuell' : 'sw.js aktualisiert');
}
