// Übersetzungen prüfen: node tools/lang.mjs [en|pl]   – alle Texte zum Übersetzen ausgeben: node tools/lang.mjs list
// Sammelt jeden Text der App (Aufgaben durch Ausprobieren, Oberfläche aus tr('…') und T('…') im Quelltext) und vergleicht ihn mit js/lang/.
import { readFile, readdir } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { SKILLS, UNITS } from '../js/curriculum/index.js';
import { finalize } from '../js/engine.js';
import { setSeed } from '../js/util.js';
import { split, isMath } from '../js/i18n.js';
import { ACHIEVEMENTS } from '../js/state.js';
import { NEWS } from '../js/news.js';

const ROOT = fileURLToPath(new URL('..', import.meta.url));

/** Alle Texte aus Aufgaben und Lernkarten: Schlüssel → { ex: Beispiel, at: Fundort } */
export function learnTexts(rounds = 1500) {
  const out = new Map();
  const put = (at, s) => {
    if (!s) return;
    for (const lead of ['Antwort: ', 'Stimmt nicht – richtig ist ']) if (s.startsWith(lead)) s = s.slice(lead.length);
    const { key } = split(s);
    if (!isMath(key) && !out.has(key)) out.set(key, { ex: s.replace(/\u00a0/g, ' '), at });
  };
  for (const k of ['Antwort: %a', 'Stimmt nicht – richtig ist %a']) out.set(k, { ex: k, at: 'Allgemein' });
  UNITS.forEach((u) => {
    put(`Einheit ${u.index + 1}`, u.title);
    put(`Einheit ${u.index + 1}`, u.desc);
    for (const s of u.skills) {
      const at = `Einheit ${u.index + 1} ${s.id}`;
      put(at + ' Titel', s.title);
      put(at + ' Untertitel', s.desc);
      for (const b of s.card) for (const [kind, v] of Object.entries(b)) for (const x of [v].flat(2)) put(`${at} Karte:${kind}`, x);
      for (let lv = 1; lv <= 3; lv++) {
        for (let i = 0; i < rounds; i++) {
          setSeed(lv * 1e6 + i);
          const q = finalize(SKILLS[s.id].gen(lv), s, lv);
          put(`${at} Aufgabe`, q.story);
          put(`${at} Aufgabe`, q.prompt);
          put(`${at} Überschrift`, q.label);
          put(`${at} Aussage`, q.claim);
          put(`${at} Einheit`, q.unit);
          for (const x of q.options || []) put(`${at} Auswahl`, x);
          for (const x of q.steps) put(`${at} Lösungsweg`, x);
          put(`${at} Ergebnis`, q.answerText);
        }
      }
    }
  });
  setSeed(null);
  return out;
}

/** Zeichenketten in tr('…') und T('…'); ${…} steht dort immer für eine Zahl, ${plural(n, 'a', 'b')} für „# a“ oder „# b“ */
function literals(code) {
  const out = [];
  for (const m of code.matchAll(/(?<![\w.$])(?:tr|T|mark)\((?=['`])/g)) {
    let i = m.index + m[0].length;
    const q = code[i++];
    let list = [''];
    const add = (x) => (list = list.map((s) => s + x));
    while (code[i] !== q) {
      if (code[i] === '\\') {
        const u = /^\\u([0-9a-f]{4})/i.exec(code.slice(i, i + 6));
        add(u ? String.fromCharCode(parseInt(u[1], 16)) : code[i + 1] === 'n' ? '\n' : code[i + 1]);
        i += u ? 6 : 2;
      } else if (q === '`' && code.startsWith('${', i)) {
        let depth = 1;
        let k = i + 2;
        for (; depth; k++) depth += code[k] === '{' ? 1 : code[k] === '}' ? -1 : 0;
        const p = /^\$\{plural\(.*, '([^']+)', '([^']+)'\)\}$/.exec(code.slice(i, k));
        list = p ? list.flatMap((s) => [`${s}1 ${p[1]}`, `${s}2 ${p[2]}`]) : list.map((s) => s + '2');
        i = k;
      } else add(code[i++]);
    }
    out.push(...list);
  }
  for (const m of code.matchAll(/(?<![\w.$])count\(.*?, '([^']+)', '([^']+)'\)/g)) out.push(`1 ${m[1]}`, `2 ${m[2]}`);
  return out;
}

export async function uiTexts() {
  const out = new Map();
  const put = (at, s) => {
    const { key } = split(s);
    if (!isMath(key) && !out.has(key)) out.set(key, { ex: s, at });
  };
  for (const s of ['45 Sek.', '24 Min.', '2 Std.', '1 Std. 5 Min.', '6,4 s', '250 XP', 'Kopfkapital Rechentrainer']) put('Allgemeines', s);
  for (const a of ACHIEVEMENTS) for (const s of [a.title, a.desc]) put('Erfolge', s);
  for (const r of NEWS) for (const n of r.items) for (const s of [n.title, n.text]) put(`Neu in ${r.version}`, s);
  const files = (await readdir(ROOT + 'js', { recursive: true })).filter((f) => f.endsWith('.js') && !/^(lang|curriculum)|^i18n/.test(f)).sort();
  for (const f of files) {
    for (const s of literals(await readFile(ROOT + 'js/' + f, 'utf8'))) put(f, s);
  }
  return out;
}

/** Fehlende und verdächtige Einträge eines Wörterbuchs */
export function check(id, dict, texts) {
  const bad = [];
  for (const [key, { at, ex }] of texts) {
    const to = dict.text[key];
    const n = split(ex).slots.length;
    const used = new Set([...(to || '').matchAll(/\{(\d+)/g)].map((m) => +m[1]));
    if (to === undefined) bad.push(`fehlt (${at}): ${key}`);
    else if (!to.trim()) bad.push(`leer: ${key}`);
    else if ([...used].some((k) => k < 1 || k > n)) bad.push(`Platzhalter gibt es nicht: ${key} → ${to}`);
    else if (Array.from({ length: n }, (_, i) => i + 1).some((k) => !used.has(k)) && !(dict.free || []).includes(key)) bad.push(`Zahl vergessen: ${key} → ${to}`);
    else if (/[#@]/.test(key.includes('(#)') ? '' : to)) bad.push(`# oder @ in der Übersetzung: ${key} → ${to}`);
    else if ((key.match(/\*\*/g) || []).length !== (to.match(/\*\*/g) || []).length) bad.push(`**fett** passt nicht: ${key} → ${to}`);
    else if (['%a', '%b', '%c'].some((w) => key.includes(w) !== to.includes(w))) bad.push(`%a/%b passt nicht: ${key} → ${to}`);
    else if (/[<>"]/.test(to)) bad.push(`< > oder " in der Übersetzung: ${key} → ${to}`);
    else if (/\{\d+:[^}]*\}/.test(to) && [...to.matchAll(/\{\d+:([^}]*)\}/g)].some((m) => m[1].split('|').length < (id === 'pl' ? 3 : 2))) bad.push(`zu wenige Formen: ${key} → ${to}`);
    else if (id === 'en' && / : | · .*\{|\} · /.test(to) && !/[A-Za-z] · /.test(to)) bad.push(`englische Rechenzeichen (× ÷) fehlen: ${key} → ${to}`);
  }
  const old = Object.keys(dict.text).filter((k) => !texts.has(k));
  return { bad, old, count: Object.keys(dict.text).length };
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const what = process.argv[2] || 'en';
  const learn = learnTexts();
  const ui = await uiTexts();
  if (what === 'list') {
    for (const [name, m] of [['LERNEN', learn], ['OBERFLÄCHE', ui]]) {
      console.log(`\n===== ${name} (${m.size})`);
      let last = '';
      for (const [key, { ex, at }] of m) {
        if (at !== last) console.log(`\n--- ${at}`);
        last = at;
        console.log(key === split(ex).key && key === ex ? JSON.stringify(key) : `${JSON.stringify(key)}   z. B. ${ex}`);
      }
    }
  } else {
    const { bad, old, count } = check(what, (await import(`../js/lang/${what}.js`)).default, new Map([...learn, ...ui]));
    for (const b of bad.slice(0, +process.argv[3] || 60)) console.log(b);
    console.log(`${what}: ${count} Einträge, ${bad.length} Probleme, ${old.length} unbenutzt`);
    for (const k of old.slice(0, 20)) console.log('  unbenutzt:', k);
    process.exitCode = bad.length ? 1 : 0;
  }
}
