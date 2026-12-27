// Wörterbücher der iPhone-App: node tools/ios-lang.mjs          prüfen und nach ios/KopfkapitalCore/…/Lang/ schreiben
//                              node tools/ios-lang.mjs fehlt [en|pl]   alle Texte, für die noch eine Übersetzung fehlt
//                              node tools/ios-lang.mjs rest [Datei]    deutsche Texte im Swift-Code, die noch nicht durch tr() gehen
// Grundlage sind die Wörterbücher der Web-App (js/lang/). Was nur die iPhone-App sagt, steht in ios/lang/en.mjs und pl.mjs.
import { readFile, readdir, writeFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { split, isMath } from '../js/i18n.js';
import { learnTexts, check } from './lang.mjs';

const IOS = fileURLToPath(new URL('../ios/', import.meta.url));
const CORE = 'KopfkapitalCore/Sources/KopfkapitalCore/';

const ESC = { n: '\n', t: '\t', '"': '"', '\\': '\\', "'": "'", 0: '\0' };
/** Alle Zeichenketten eines Swift-Textes: { at, end, parts }, parts sind Texte und { code } für \(…) */
export function strings(code) {
  const out = [];
  const read = (i) => {
    const s = { at: i, end: 0, parts: [''] };
    out.push(s);
    for (i++; i < code.length && code[i] !== '"' && code[i] !== '\n'; ) {
      if (code[i] !== '\\') s.parts[s.parts.length - 1] += code[i++];
      else if (code[i + 1] === '(') {
        const from = i + 2;
        let depth = 1;
        for (i = from; depth; i++) {
          if (code[i] === '"') i = read(i) - 1;
          else if (code[i] === '(') depth++;
          else if (code[i] === ')') depth--;
        }
        s.parts.push({ code: code.slice(from, i - 1) }, '');
      } else if (code[i + 1] === 'u') {
        const [all, hex] = /^\\u\{([0-9A-Fa-f]+)\}/.exec(code.slice(i, i + 12));
        s.parts[s.parts.length - 1] += String.fromCodePoint(parseInt(hex, 16));
        i += all.length;
      } else {
        s.parts[s.parts.length - 1] += ESC[code[i + 1]] ?? code[i + 1];
        i += 2;
      }
    }
    return (s.end = i + 1);
  };
  for (let i = 0; i < code.length; i++) {
    if (code.startsWith('//', i)) i = code.indexOf('\n', i);
    else if (code.startsWith('"""', i)) i = code.indexOf('"""', i + 3) + 2;
    else if (code[i] === '"') i = read(i) - 1;
    if (i < 0) break;
  }
  return out;
}

/** Mögliche Fassungen einer Zeichenkette in tr("…"): \(…) ist dort immer eine Zahl, \(plural(n, "a", "b")) wird „1 a“ und „2 b“ */
function versions(s, at) {
  let list = [''];
  for (const p of s.parts) {
    if (typeof p === 'string') list = list.map((x) => x + p);
    else if (p.code === 'NB') list = list.map((x) => x + '\u00a0');
    else {
      const m = /^plural\(.*, "([^"]+)", "([^"]+)"\)$/s.exec(p.code);
      if (!m && p.code.includes('"') && !/^(fmt|String)\(/.test(p.code)) throw new Error(`${at}: In tr("…") darf \\(…) nur eine Zahl oder plural(…) sein: ${p.code}`);
      list = m ? list.flatMap((x) => [`${x}1 ${m[1]}`, `${x}2 ${m[2]}`]) : list.map((x) => x + '2');
    }
  }
  return list;
}

const line = (code, i) => code.slice(0, i).split('\n').length;

async function sources() {
  const out = [];
  for (const dir of [CORE, 'Kopfkapital/']) {
    for (const f of (await readdir(IOS + dir, { recursive: true })).filter((x) => x.endsWith('.swift') && !x.startsWith('Curriculum')).sort()) {
      out.push({ f: f.replace('.swift', ''), code: await readFile(IOS + dir + f, 'utf8'), app: dir === 'Kopfkapital/' });
    }
  }
  return out;
}

/** Alles, was die iPhone-App außer Aufgaben und Lernkarten sagt: Schlüssel → { ex, at } */
export async function swiftTexts() {
  const out = new Map();
  const put = (at, s) => {
    const { key } = split(s);
    if (!isMath(key) && !out.has(key)) out.set(key, { ex: s, at });
  };
  for (const { f, code } of await sources()) {
    for (const s of strings(code)) {
      if (/(?<![\w.])(tr|de)\($/.test(code.slice(0, s.at))) for (const x of versions(s, `${f}:${line(code, s.at)}`)) put(f, x);
    }
    for (const m of code.matchAll(/(?<![\w.])counted\((?:[^"\n]|\n(?!\n))*?, "([^"]+)", "([^"]+)"\)/g)) {
      put(f, `1 ${m[1]}`);
      put(f, `2 ${m[2]}`);
    }
  }
  return out;
}

/** Deutsche Texte, die an tr() vorbeigehen (nur ein Hinweis: Namen von Symbolen und Ähnliches fallen heraus) */
async function rest(only) {
  let n = 0;
  for (const { f, code, app } of await sources()) {
    if (only && f !== only) continue;
    const list = strings(code);
    const wrapped = list.filter((s) => /(?<![\w.])(tr|de)\($/.test(code.slice(0, s.at)));
    for (const s of list) {
      const before = code.slice(Math.max(0, s.at - 200), s.at);
      const text = s.parts.map((p) => (typeof p === 'string' ? p : ' ')).join('');
      if (!/[A-Za-zÄÖÜäöüß]{2}/.test(text)) continue;
      if (/(?<![\w.])(tr|de)\($/.test(before) || wrapped.some((w) => w.at < s.at && s.end <= w.end)) continue;
      if (/(?<![\w.])(counted|plural)\([^"\n]*, ("[^"]*", )?$/.test(before)) continue;
      if (/(systemName|systemImage|icon|Identifier|forKey|suiteName|format|identifier|label|named|Name|subsystem|category|withExtension|sym|id|scene|hasPrefix|hasSuffix|of|with|separatedBy|contains|rawValue|case)(:|\()? *$/.test(before) && !/[ ÄÖÜäöüß]/.test(text)) continue;
      if (!/[ ÄÖÜäöüß]/.test(text) && !/^[A-ZÄÖÜ]/.test(text)) continue;
      if (!app && /^(KK1|Bearer|GET|POST|PATCH|application|X-GitHub)/.test(text)) continue;
      n++;
      console.log(`${f}:${line(code, s.at)}  ${JSON.stringify(text)}`);
    }
  }
  console.log(`${n} Texte ohne tr()`);
}

/** Wörterbuch der iPhone-App: genau die Texte, die sie braucht */
export async function build(id, texts) {
  const web = (await import(`../js/lang/${id}.js`)).default;
  const own = (await import(`../ios/lang/${id}.mjs`)).default;
  const all = { ...web.text, ...own.text };
  const text = {};
  for (const key of texts.keys()) if (all[key] !== undefined) text[key] = all[key];
  const { bad } = check(id, { text, free: [...(web.free ?? []), ...(own.free ?? [])] }, texts);
  const old = Object.keys(own.text).filter((k) => !texts.has(k));
  const twice = Object.keys(own.text).filter((k) => web.text[k] !== undefined);
  return { json: { text, words: web.words, filler: web.filler, symbols: web.symbols }, bad, old, twice };
}

export const file = (id) => `${IOS}${CORE}Lang/${id}.json`;
export const allTexts = async (rounds) => new Map([...learnTexts(rounds), ...(await swiftTexts())]);

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const [what, arg] = process.argv.slice(2);
  if (what === 'rest') await rest(arg);
  else {
    const texts = await allTexts();
    for (const id of arg ? [arg] : ['en', 'pl']) {
      const { json, bad, old, twice } = await build(id, texts);
      if (what === 'fehlt') {
        for (const [key, { at }] of texts) if (json.text[key] === undefined) console.log(`${at}\t${JSON.stringify(key)}`);
        continue;
      }
      await writeFile(file(id), JSON.stringify(json, null, 1) + '\n');
      for (const b of bad.slice(0, 40)) console.log(b);
      for (const k of old) console.log('  unbenutzt in ios/lang:', k);
      for (const k of twice) console.log('  steht schon in js/lang:', k);
      console.log(`${id}: ${Object.keys(json.text).length} Einträge, ${bad.length} Probleme, ${old.length} unbenutzt, ${twice.length} doppelt`);
      if (bad.length) process.exitCode = 1;
    }
  }
}
