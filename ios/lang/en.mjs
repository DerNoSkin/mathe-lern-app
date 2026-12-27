// Texte, die nur die iPhone-App sagt. Alles andere steht in js/lang/en.js. Prüfen mit: node tools/ios-lang.mjs
export default {
  free: [],
  text: {
    // ---------- Reminders: Mitteilungen ----------
    'Zeit fürs Kopfrechnen': 'Time for mental arithmetic',
    'Kurze Runde?': 'Quick practice?',
    'Kopfkapital': 'Kopfkapital',
    'Fünf Minuten Kopfrechnen – dein Kopfkapital wartet.': 'Five minutes of mental arithmetic – your Kopfkapital is waiting.',
    'Prozente, Zinsen, Devisen: Eine kurze Lektion hält dich fit.': 'Percentages, interest, foreign exchange: one short lesson keeps you sharp.',
    'Taler freut sich auf eine Runde mit dir!': 'Taler is looking forward to practising with you!',
    'Ein paar Aufgaben am Tag machen den Unterschied.': 'A few questions a day make all the difference.',
    'Dreisatz oder Zinsrechnung? Heute ist ein guter Tag zum Üben.': 'Proportion or interest? Today is a good day to practise.',
    'Bleib im Kopf beweglich – eine Lektion dauert nur ein paar Minuten.': 'Keep your mind agile – a lesson takes just a few minutes.',
    'Kleine Übung, große Wirkung: Rechne heute eine Lektion.': 'A little practice goes a long way: do a lesson today.',
    'Dein Tagesziel wartet. Los geht’s!': 'Your daily goal is waiting. Let’s go!',
    'Kopfkapital braucht deinen Mac': 'Kopfkapital needs your Mac',
    'Die Installation ist abgelaufen. Spiel die App am Mac neu auf – dein Fortschritt bleibt erhalten.': 'The installation has expired. Install the app again from your Mac – you’ll keep your progress.',
    'Kopfkapital läuft heute ab': 'Kopfkapital expires today',
    'Kopfkapital läuft morgen ab': 'Kopfkapital expires tomorrow',
    'Schließ dein iPhone an den Mac an und spiel die App neu auf – dein Fortschritt bleibt erhalten.': 'Connect your iPhone to your Mac and install the app again – you’ll keep your progress.',
    'Fast geschafft!': 'Almost there!',
    'Noch # XP bis zu deinem Tagesziel – eine kurze Lektion genügt.': '{1} XP left to reach your daily goal – one short lesson is all it takes.',
    'Bleib dran!': 'Keep it up!',
    '# Tage in Folge': '{1} {1:day|days} in a row',
    'Gestern ging’s los – lerne heute weiter, damit deine Serie wächst.': 'You got started yesterday – study again today to grow your streak.',
    'Halte deine Serie! Ein paar Minuten Kopfrechnen genügen.': 'Keep your streak alive! A few minutes of mental arithmetic will do it.',
    'Deine Serie: # Tage': 'Your streak: {1} {1:day|days}',
    'Mach heute weiter, damit sie wächst!': 'Keep going today to make it grow!',
    'Lange nicht gesehen': 'Long time no see',
    'Taler vermisst dich! Eine kurze Lektion bringt dich wieder in Schwung.': 'Taler misses you! One short lesson will get you back into the swing of things.',

    // ---------- Reminders: Laufzeit der Installation (Profil), %a = „14:05“ ----------
    'Installation abgelaufen': 'Installation expired',
    'Läuft heute um %a ab': 'Expires today at %a',
    'Läuft morgen um %a ab': 'Expires tomorrow at %a',
    'Läuft in # Tagen ab': 'Expires in {1} {1:day|days}',

    // ---------- CardView (nur VoiceOver) ----------
    'Beispiel: %a': 'Example: %a',
    'Schritt #: %a': 'Step {1}: %a',

    // ---------- CustomTrainingView, KnowView (VoiceOver; „Zins“: Suchtext der Vorführ-Szene) ----------
    'aufgeklappt': 'expanded',
    'zugeklappt': 'collapsed',
    'Zuklappen': 'Tap to collapse',
    'Aufklappen': 'Tap to expand',
    'Zins': 'interest',

    // ---------- KopfkapitalApp ----------
    'Die App läuft heute ab – siehe Profil': 'The app expires today – see Profile',
    'Die App läuft morgen ab – siehe Profil': 'The app expires tomorrow – see Profile',
    'Lernserie: # Tage': 'Streak: {1} {1:day|days}',

    // ---------- LearnView (nur VoiceOver) ----------
    'Einheit #: %a': 'Unit {1}: %a',
    'aktuell': 'current',

    // ---------- LessonView (nur VoiceOver) ----------
    '# Prozent': '{1} per cent',
    'Punkte: #': 'Points: {1}',
    'leer': 'empty',
    'richtig': 'correct',
    'falsch': 'wrong',
    'Erst eine Antwort eingeben': 'Enter an answer first',

    // ---------- OnboardingView ----------
    'Ich habe schon einen Sicherungscode': 'I already have a backup code',

    // ---------- ProfileView ----------
    'Abgleich mit der Web-App': 'Sync with the web app',
    'Installation': 'Installation',
    'Alle Lektionen, XP, Serien und Erfolge werden gelöscht – auch die Kopie, die eine Neuinstallation übersteht, und der Stand in der Web-App. Das lässt sich nicht rückgängig machen.': 'All lessons, XP, streaks and achievements will be deleted – including the copy that survives a reinstall and your progress in the web app. This can’t be undone.',
    'Alle Lektionen, XP, Serien und Erfolge werden gelöscht – auch die Kopie, die eine Neuinstallation übersteht. Das lässt sich nicht rückgängig machen.': 'All lessons, XP, streaks and achievements will be deleted – including the copy that survives a reinstall. This can’t be undone.',
    'Mitteilungen sind aus': 'Notifications are off',
    'Einstellungen öffnen': 'Open Settings',
    'Erlaube Mitteilungen für Kopfkapital in den iPhone-Einstellungen, damit die Erinnerung ankommt.': 'To get your reminder, allow notifications for Kopfkapital in your iPhone’s Settings.',
    'Tägliche Erinnerung': 'Daily reminder',
    'Uhrzeit': 'Time',
    'Erinnerung um %a': 'Reminder set for %a',
    'Dein Fortschritt wird auf diesem iPhone gespeichert. Auch wenn du die App löschst und hier neu installierst, ist er normalerweise wieder da.': 'Your progress is stored on this iPhone. Even if you delete the app and reinstall it here, your progress will normally come back.',
    'Mein Sicherungscode für Kopfkapital': 'My Kopfkapital backup code',
    'Gültig bis %a. Danach startet die App erst wieder, wenn du sie vom Mac neu aufspielst – einfach darüber, ohne sie vorher zu löschen. Dein Fortschritt bleibt dabei erhalten.': 'Valid until %a. After that, the app won’t open until you install it again from your Mac – straight over the old one, without deleting it first. You’ll keep your progress.',
    'Tag': 'Day',

    // ---------- QuestsView ----------
    'Fertig': 'Done',

    // ---------- StatsView (bis auf „Ø %a pro Aufgabe“ nur VoiceOver) ----------
    'Minuten': 'Minutes',
    'Antwortzeit': 'Answer time',
    'Basis': 'Baseline',
    'besser geworden': 'better than before',
    'schwächer geworden': 'weaker than before',
    'gleich geblieben': 'same as before',
    'Ø %a pro Aufgabe': '%a per question',

    // ---------- Store ----------
    'Willkommen zurück – dein Fortschritt ist wieder da': 'Welcome back – your progress has been restored',

    // ---------- SyncView ----------
    'Dein Fortschritt bleibt auf diesem iPhone. Er wird nur nicht mehr mit der Web-App abgeglichen.': 'Your progress stays on this iPhone. It just won’t sync with the web app any more.',
    'Lerne hier und in der Web-App mit demselben Lernstand. Einmal einrichten, danach läuft es von selbst.': 'Learn here and in the web app with the same progress. Set it up once and it runs by itself.',
    'Schlüssel kopiert – füge ihn in der Web-App ein': 'Token copied – paste it into the web app',
    'Hast du den Abgleich in der Web-App schon eingerichtet? Dann kopiere dort im Profil den Schlüssel. Sonst erstelle ihn bei GitHub: „gist“ ist schon angekreuzt. Wähle bei „Expiration“ „No expiration“ und tippe unten auf „Generate token“.': 'Already set up sync in the web app? Then copy the token from your profile there. If not, create one on GitHub: “gist” is already ticked. Under “Expiration”, choose “No expiration”, then tap “Generate token” at the bottom.',
    'Der Schlüssel bleibt auf diesem iPhone. Der Lernstand liegt als nicht gelistete Datei bei GitHub: Man findet sie nicht über die Suche, aber wer den genauen Link hat, könnte sie lesen. Sie enthält nur deinen Lernfortschritt.': 'The token stays on this iPhone. Your progress is stored on GitHub as an unlisted file: it can’t be found by searching, but anyone with the exact link could read it. It contains only your learning progress.',

    // ---------- TrainView (nur VoiceOver) ----------
    '%a, zuletzt # Prozent richtig': '%a, {1} per cent correct recently',
    '%a, noch keine Antworten': '%a, no answers yet',
    'Zum Üben antippen': 'Tap to practise',
  },
};
