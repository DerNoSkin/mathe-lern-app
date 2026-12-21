// Erzeugt Vergleichsdaten für die Swift-Version (ios/KopfkapitalCore):
// Mit festem Seed liefert jeder Generator in JavaScript und Swift exakt dieselben Aufgaben.
// Aufruf: node tools/ios-fixtures.mjs [ausgabe.json]
//         RAW=24 Q=16 node tools/ios-fixtures.mjs /tmp/gross.json   (mehr Seeds)
import { writeFileSync } from 'node:fs';
import { setSeed } from '../js/util.js';
import { SKILLS, UNITS, LEVELS } from '../js/curriculum/index.js';
import { makeQuestion, skillLesson, reviewLesson, mixedLesson, jumpLesson } from '../js/engine.js';

const OUT = process.argv[2] || new URL('../ios/KopfkapitalCore/Tests/KopfkapitalCoreTests/Fixtures/parity.json', import.meta.url);
const RAW = Number(process.env.RAW || 8);
const Q = Number(process.env.Q || 6);

const num = (x) => (Number.isFinite(x) ? x : null);
const strip = (q) => {
  const { id, ...rest } = q;
  return rest;
};

const raw = [];
const questions = [];
const lessons = [];

for (const id of Object.keys(SKILLS)) {
  for (let lv = 1; lv <= LEVELS; lv++) {
    for (let seed = 1; seed <= RAW; seed++) {
      setSeed(seed * 7919 + lv);
      const r = SKILLS[id].gen(lv);
      raw.push({ skill: id, lv, seed: seed * 7919 + lv, r: { ...r, a: r.a === undefined ? undefined : num(r.a), wrong: r.wrong?.map(num) } });
    }
    for (let seed = 1; seed <= Q; seed++) {
      const s = 100000 + seed * 104729 + lv;
      setSeed(s);
      questions.push({ skill: id, lv, seed: s, q: strip(makeQuestion(id, lv)) });
    }
  }
}

const ids = Object.keys(SKILLS);
for (let k = 0; k < 6; k++) {
  const id = ids[(k * 7) % ids.length];
  const lv = (k % LEVELS) + 1;
  setSeed(5000 + k);
  lessons.push({ kind: 'skill', skill: id, lv, seed: 5000 + k, qs: skillLesson(id, lv).map(strip) });
}
for (let u = 0; u < UNITS.length; u++) {
  const earlier = UNITS.slice(0, u).flatMap((x) => x.skills.map((s) => s.id));
  setSeed(6000 + u);
  lessons.push({ kind: 'review', unit: u, earlier, seed: 6000 + u, qs: reviewLesson(u, 10, earlier).map(strip) });
}
{
  const pool = ids.slice(0, 9).map((id, i) => ({ id, lv: (i % 3) + 1, w: 1 + (i % 4) }));
  setSeed(7000);
  lessons.push({ kind: 'mixed', pool, seed: 7000, qs: mixedLesson(pool, 10).map(strip) });
}
for (const [from, target] of [[0, 2], [0, 4], [3, 7]]) {
  if (target > UNITS.length) continue;
  setSeed(8000 + target);
  lessons.push({ kind: 'jump', from, target, seed: 8000 + target, qs: jumpLesson(from, target).map(strip) });
}
setSeed(null);

// Lehrplan-Texte (Titel, Beschreibungen, Lernkarten) zum Abgleich der Swift-Kopie
const meta = UNITS.map((u) => ({
  id: u.id,
  title: u.title,
  desc: u.desc,
  color: u.color,
  skills: u.skills.map((s) => ({ id: s.id, title: s.title, sym: s.sym ?? null, icon: s.icon ?? null, desc: s.desc, card: s.card })),
}));

writeFileSync(OUT, JSON.stringify({ raw, questions, lessons, meta }));
console.log(`${raw.length} Rohaufgaben, ${questions.length} Aufgaben, ${lessons.length} Lektionen → ${OUT}`);
