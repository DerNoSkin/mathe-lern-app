// Was ist neu? Erscheint nach jedem Update einmal und steht im Profil zum Nachlesen.
// Neueste Version zuerst. Dieselbe Liste steht in News.swift; die iPhone-App (iOS: project.yml) kann eine Version zurückliegen.
export const NEWS = [
  {
    version: '2.3',
    date: '2026-12-27',
    items: [
      { icon: 'globe', tint: 'pri', title: 'Englisch und Polnisch', text: 'Kopfkapital spricht jetzt drei Sprachen. Umstellen kannst du im Profil unter „Sprache“.' },
    ],
  },
  {
    version: '2.2',
    date: '2026-12-24',
    items: [
      { icon: 'pie', tint: 'ok', title: 'Einheit 12: Bankpraxis', text: 'Rechne mit Fonds, Abgeltungsteuer, Skonto und Bilanzkennzahlen, wie in Beratung und Prüfung.' },
      { icon: 'target', tint: 'gold', title: 'Tagesaufgaben', text: 'Erledige jeden Tag drei kleine Aufgaben. Den Stand siehst du oben im Lernpfad.' },
      { icon: 'bulb', tint: 'pri', title: 'Tipps beim Rechnen', text: 'Steckst du fest? Die Glühbirne zeigt dir den nächsten Schritt, aber nie die Lösung.' },
      { icon: 'refresh', tint: 'ok', title: 'Weitermachen', text: 'Unterbrochen? Deine angefangene Lektion wartet im Lernpfad, bis du weitermachst.' },
      { icon: 'sliders', tint: 'pri', title: 'Eigenes Training', text: 'Bestimme Themen, Länge und Schwierigkeit selbst. Du findest es im Tab „Training“.' },
      { icon: 'calendar', tint: 'flame', title: 'Wochenrückblick', text: 'Montags siehst du, wie deine letzte Woche lief, verglichen mit der Woche davor.' },
      { icon: 'search', tint: 'gold', title: 'Suche und Formelsammlung', text: 'Finde im Tab „Wissen“ jedes Thema per Suche und alle Formeln auf einen Blick.' },
    ],
  },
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
