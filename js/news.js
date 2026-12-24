// Was ist neu? Erscheint nach jedem Update einmal und steht im Profil zum Nachlesen.
// Neueste Version zuerst. Dieselbe Liste steht in News.swift; beide Apps tragen dieselbe Versionsnummer (iOS: project.yml).
export const NEWS = [
  {
    version: '2.1',
    date: '2026-12-24',
    items: [
      { icon: 'sparkles', tint: 'pri', title: 'Alles Neue auf einen Blick', text: 'Nach jedem Update zeigt dir Kopfkapital hier einmal, was dazugekommen ist.' },
      { icon: 'grad', tint: 'gold', title: 'Probeprüfung', text: '20 gemischte Aufgaben aus allem, was du gelernt hast – am Ende mit Punkten und Note.' },
      { icon: 'bulb', tint: 'ok', title: 'Fehler ansehen', text: 'Lies nach jeder Lektion deine falschen Aufgaben mit Lösung und Rechenweg nach.' },
      { icon: 'shield', tint: 'flame', title: 'Serienschutz', text: 'Für 7 Lerntage in Folge bekommst du einen Schutz. Verpasst du einen Tag, bleibt deine Serie bestehen.' },
    ],
  },
];

/** Version der App (steht im Profil) */
export const VERSION = NEWS[0].version;

/** Alles, was seit der zuletzt gesehenen Version neu ist. Unbekannt (älter als diese Liste): nur die neueste Version. */
export function newsSince(seen) {
  const k = NEWS.findIndex((r) => r.version === seen);
  return NEWS.slice(0, k < 0 ? 1 : k);
}
