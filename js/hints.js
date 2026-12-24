// Tipps: der Lösungsweg Schritt für Schritt, aber nie das Ergebnis. Im Schritt, in dem es zum ersten Mal steht, steht
// stattdessen „…“; danach kommt nichts mehr. Dieselben Regeln wie in der iPhone-App (KopfkapitalCore/Hints.swift).

const NUMBER = /\d+(?:\.\d{3})*(?:,\d+)?/g;

/**
 * Alle Zahlen eines Textes außer Brüchen („1/6 Jahr“) und Ordnungszahlen („der 31. zählt“): Stelle, Wert und Einheit (nur %
 * und €). Hundertstel zählen als Prozent: „8/100“ verrät 8 %.
 */
const numbers = (s) =>
  [...s.matchAll(NUMBER)]
    .map((m) => ({ at: m.index, to: m.index + m[0].length, v: Number(m[0].replace(/\./g, '').replace(',', '.')) }))
    .map((n) => ({ ...n, of100: /^\/100(?!\d)/.test(s.slice(n.to)) }))
    .filter((n) => s[n.at - 1] !== '/' && (n.of100 || !/^(\/|\.(\s|$))/.test(s.slice(n.to))))
    .map((n) => ({ ...n, u: n.of100 ? '%' : (/^\s?([%€])/.exec(s.slice(n.to))?.[1] ?? '') }));

/** Das richtige Ergebnis, wie es in den Schritten steht ('': unbekannt) */
function result(q) {
  if (q.type !== 'tf') return q.answerText;
  if (!q.correct) return q.answerText.split('richtig ist ')[1] ?? '';
  // Beim Plausibilitätscheck (kein expr) unbekannt wie bei „Stimmt nicht“: Sonst verriete die Zahl der Tipps die Antwort
  return q.claim ? q.claim.replace('Antwort: ', '') : q.expr ? (q.prompt.split(' = ')[1] ?? '') : '';
}

/** Welche Zahlen des Schritts das Ergebnis verraten */
function reveals(s, goal, task) {
  const hits = numbers(s).filter((n) => n.v === goal.v && (!n.u || n.u === goal.u));
  const eq = s.lastIndexOf('=');
  if (eq < 0) return hits;
  const right = hits.filter((n) => n.at > eq || n.of100);
  if (right.length) return right;
  // Links vom Gleichheitszeichen nur bei einer Umkehraufgabe: „6 · 3 = 18“ für 18 : 6, nicht „6 · 5 = 30“ als Zwischenschritt
  const goals = numbers(s.slice(eq));
  const given = task.filter((n) => n.v === goal.v).length;
  return hits.length > given && goals.some((g) => task.some((n) => n.v === g.v)) ? hits.slice(-1) : [];
}

/** Schritte, die sich vor dem Antworten zeigen lassen (leer: Es gibt keinen, der weiterhilft) */
export function hints(q) {
  const res = result(q);
  const goal = /^[≈−]?\s?\d[\d.,]*(?:\s[^\d]+)?$/.test(res) ? numbers(res)[0] : null;
  const text = `${q.story} ${q.prompt}`;
  // Bei „28 : 4 = 7 – stimmt das?“ gehört die Behauptung nicht zu den gegebenen Zahlen
  const task = numbers(q.type === 'tf' && !q.claim ? text.split(' = ')[0] : text);
  const out = [];
  for (const s of q.steps) {
    // Ergebnis in Worten oder als Bruch („Briefkurs“, „2/5“)
    if (res && !goal && s.includes(res)) return out;
    const hits = goal ? reveals(s, goal, task) : [];
    if (!hits.length) {
      out.push(s);
      continue;
    }
    const masked = hits.reduceRight((t, n) => `${t.slice(0, n.at)}…${t.slice(n.to)}`, s);
    // „6 · 8 = …“ steht schon in der Aufgabe, „= … %“ sagt gar nichts
    if (!text.includes(` ${masked}`.split(' = …')[0].trim())) out.push(masked);
    return out;
  }
  // Das Ergebnis war nicht zu erkennen: Der letzte Schritt könnte es verraten, ohne bekanntes Ergebnis jeder weitere
  return out.slice(0, Math.min(out.length - 1, res ? out.length : 1));
}
