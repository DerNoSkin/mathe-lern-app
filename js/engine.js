// Aufgaben-Engine: Rohaufgaben → Eingabe / Auswahl / Stimmt-das, Lektionen bauen, prüfen.
import { SKILLS, UNITS, LEVELS } from './curriculum/index.js';
import { rand, pick, shuffle, clean, hasMaxDec, withUnit, parseInput, ri, singular } from './util.js';

let qid = 0;

/** Plausible falsche Antworten ergänzen (nie 0: Das verrät sich sofort). */
export function makeWrong(a, given = [], n = 3, maxDec = 2) {
  const ok = (x) => Number.isFinite(x) && x > 0 && Math.abs(x - a) > 1e-9 && hasMaxDec(x, maxDec);
  const out = [];
  const add = (x) => {
    x = clean(x);
    if (ok(x) && !out.some((y) => Math.abs(y - x) < 1e-9)) out.push(x);
  };
  shuffle(given).forEach(add);
  const mag = Math.abs(a) < 10 ? 1 : Math.abs(a) < 100 ? pick([1, 2, 10]) : Math.abs(a) < 1000 ? pick([10, 20, 50]) : pick([100, 50, 1000]);
  const generic = [a + mag, a - mag, a * 10, a / 10, a + 2 * mag, a - 2 * mag, a * 2, a / 2, a + 1, a + 0.5];
  for (const g of generic) {
    if (out.length >= n) break;
    add(g);
  }
  return out.slice(0, n);
}

/** Rohaufgabe → fertige Aufgabe für die Oberfläche (mit Einzahl nach „1“ in allem, was man liest). */
export function finalize(raw, skill, level, opts = {}) {
  const q = assemble(raw, skill, level, opts);
  for (const k of ['story', 'prompt', 'claim', 'answerText']) if (q[k]) q[k] = singular(q[k]);
  for (const k of ['steps', 'options']) if (q[k]) q[k] = q[k].map(singular);
  return q;
}

function assemble(raw, skill, level, opts) {
  const tidy = (t) => String(t).replace(/\.\./g, '.');
  const q = {
    id: ++qid,
    skill: skill.id,
    level,
    story: tidy(raw.story || ''),
    prompt: tidy(raw.q),
    unit: raw.unit || '',
    expr: !!raw.expr,
    steps: (raw.steps || []).map(tidy),
  };
  if (raw.options) {
    q.type = 'choice';
    q.label = raw.label || 'Wähle die richtige Antwort';
    q.options = raw.options;
    q.correct = raw.correct;
    q.answerText = raw.options[raw.correct];
    return q;
  }
  if (raw.tf !== undefined) {
    q.type = 'tf';
    q.label = raw.label || 'Stimmt das?';
    q.correct = !!raw.tf;
    q.answerText = raw.tf ? 'Stimmt' : 'Stimmt nicht';
    return q;
  }
  const a = clean(raw.a);
  q.answer = a;
  q.answerText = withUnit(a, q.unit);
  let kind = 'input';
  if (!opts.forceInput) {
    const r = rand();
    const pc = level === 1 ? 0.12 : 0.15;
    const pt = level === 1 ? 0.1 : 0.13;
    if (r < pc && !raw.noMC) kind = 'choice';
    else if (r < pc + pt && !raw.noTF) kind = 'tf';
  }
  if (kind === 'choice') {
    const wrong = makeWrong(a, raw.wrong || [], 3, raw.dec || 2);
    if (wrong.length === 3) {
      const vals = shuffle([a, ...wrong]);
      q.type = 'choice';
      q.label = raw.expr ? 'Wähle das richtige Ergebnis' : raw.label || 'Wähle die richtige Antwort';
      q.options = vals.map((v) => withUnit(v, q.unit));
      q.correct = vals.indexOf(a);
      q.answerText = q.options[q.correct];
      delete q.answer;
      return q;
    }
  }
  if (kind === 'tf') {
    const wrong = makeWrong(a, raw.wrong || [], 1, raw.dec || 2);
    if (wrong.length) {
      const truth = rand() < 0.5;
      const shown = truth ? a : wrong[0];
      q.type = 'tf';
      q.label = 'Stimmt das?';
      if (raw.expr) q.prompt = `${raw.q} = ${withUnit(shown, q.unit)}`;
      else {
        q.claim = `Antwort: ${withUnit(shown, q.unit)}`;
        if (raw.label && !q.story) q.story = raw.label;
      }
      q.correct = truth;
      q.answerText = truth ? 'Stimmt' : `Stimmt nicht – richtig ist ${withUnit(a, q.unit)}`;
      q.steps = [...q.steps];
      delete q.answer;
      return q;
    }
  }
  q.type = 'input';
  q.label = raw.label || (raw.expr ? 'Rechne im Kopf' : 'Löse im Kopf');
  return q;
}

export function makeQuestion(skillId, level, opts) {
  const skill = SKILLS[skillId];
  return finalize(skill.gen(level), skill, level, opts);
}

/** Prüft eine Antwort. resp: String (Eingabe), Index (Auswahl) oder Boolean (Stimmt das?). */
export function check(q, resp) {
  if (q.type === 'input') {
    const v = parseInput(resp);
    return Number.isFinite(v) && Math.abs(v - q.answer) < 1e-6;
  }
  return resp === q.correct;
}

/** Woran sich zwei gleiche Aufgaben erkennen lassen */
const sameKey = (q) => q.prompt + '|' + q.story + '|' + (q.claim || '');

function uniqueList(makeOne, count) {
  const list = [];
  const seen = new Set();
  let guard = 0;
  while (list.length < count && guard++ < count * 25) {
    const q = makeOne(list.length);
    const key = sameKey(q);
    if (seen.has(key)) continue;
    seen.add(key);
    list.push(q);
  }
  return list;
}

/** Neue Aufgabe dieser Art, die in used noch nicht vorkommt (null: in 25 Versuchen war keine dabei) */
export function newQuestion(skillId, level, used) {
  const seen = new Set(used.map(sameKey));
  for (let i = 0; i < 25; i++) {
    const q = makeQuestion(skillId, level);
    if (!seen.has(sameKey(q))) return q;
  }
  return null;
}

/** Lektion für eine Fertigkeit auf Stufe lv: langsam steigend (erst leichter, dann Zielstufe). */
export function skillLesson(skillId, lv, count = 8) {
  const warm = lv > 1 ? Math.round(count * 0.3) : 0;
  return uniqueList((i) => makeQuestion(skillId, i < warm ? lv - 1 : lv, { forceInput: i === 0 }), count);
}

/** Wiederholung (Tresor) einer Einheit: alle Fertigkeiten gemischt, Stufe 2–3, plus etwas aus früheren Einheiten. */
export function reviewLesson(unitIdx, count = 10, earlierSkills = []) {
  const own = UNITS[unitIdx].skills.map((s) => s.id);
  return uniqueList((i) => {
    const fromEarlier = earlierSkills.length && i >= count - 2;
    const sid = fromEarlier ? pick(earlierSkills) : own[i % own.length];
    return makeQuestion(sid, fromEarlier ? 2 : i < 3 ? 2 : ri(2, LEVELS), { forceInput: i === 0 });
  }, count);
}

/** Gemischtes Training aus gewichteten Fertigkeiten [{id, lv, w}]. */
export function mixedLesson(pool, count = 10, opts = {}) {
  const items = pool.map((p) => [p, p.w]);
  return uniqueList(() => {
    const total = items.reduce((s, [, w]) => s + w, 0);
    let r = rand() * total;
    let p = items[0][0];
    for (const [v, w] of items) {
      if ((r -= w) <= 0) {
        p = v;
        break;
      }
    }
    return makeQuestion(p.id, Math.max(1, Math.min(LEVELS, p.lv)), opts);
  }, count);
}

/** Fehler-Training: der Reihe nach zu jeder Art (auch mehrfach) eine neue Aufgabe, höchstens count, am Ende gemischt. */
export function mistakeLesson(kinds, count = 10) {
  const list = [];
  for (const k of kinds) {
    if (list.length >= count) break;
    const q = newQuestion(k.skill, k.lv, list);
    if (q) list.push(q);
  }
  return shuffle(list);
}

/** Einstufungstest bis Einheit target (exklusiv): Fragen aus allen übersprungenen Einheiten. */
export function jumpLesson(fromUnit, target, count = 12) {
  const ids = [];
  for (let u = fromUnit; u < target; u++) UNITS[u].skills.forEach((s) => ids.push(s.id));
  const order = shuffle(ids);
  return uniqueList((i) => makeQuestion(order[i % order.length], 2, { forceInput: true }), Math.min(count, Math.max(6, ids.length)));
}

/** Probeprüfung: der Reihe nach aus allen Themen [{id, lv}], bunt gemischt und immer mit selbst gerechneter Antwort. */
export function examLesson(pool, count = 20) {
  const order = shuffle(pool);
  return uniqueList((i) => {
    const p = order[i % order.length];
    return makeQuestion(p.id, p.lv, { forceInput: true });
  }, count);
}

/** Eigenes Training: Themen [{id, lv}] reihum, jedes gleich oft. Gibt eines nichts Neues mehr her, springen die anderen ein. */
export function customLesson(pool, count) {
  const queue = shuffle(pool);
  const list = [];
  while (queue.length && list.length < count) {
    const p = queue.shift();
    const q = newQuestion(p.id, p.lv, list);
    if (!q) continue;
    list.push(q);
    queue.push(p);
  }
  return list;
}

export { SKILLS, UNITS, LEVELS };
