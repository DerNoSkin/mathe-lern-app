// Service Worker: Die App startet immer aus dem Speicher und läuft auch ohne Internet.
// Eine neue Version wird als Ganzes geladen und gilt ab dem nächsten Start – nie alte und neue Dateien gemischt.
// STAMP und FILES schreibt tools/sw.mjs; nach jeder Änderung an der App laufen lassen (tests/pwa.test.mjs prüft es).
const STAMP = '576daf0c75';
const FILES = [
  './',
  'css/app.css',
  'icons/apple-touch-icon.png',
  'icons/icon-192.png',
  'icons/icon-512.png',
  'icons/icon-maskable-512.png',
  'icons/icon.svg',
  'js/app.js',
  'js/cloud.js',
  'js/curriculum/helpers.js',
  'js/curriculum/index.js',
  'js/curriculum/u01-grundlagen.js',
  'js/curriculum/u02-tricks.js',
  'js/curriculum/u03-euro.js',
  'js/curriculum/u04-dreisatz.js',
  'js/curriculum/u05-prozent.js',
  'js/curriculum/u06-prozentprofi.js',
  'js/curriculum/u07-zinsen.js',
  'js/curriculum/u08-zinsprofi.js',
  'js/curriculum/u09-anlegen.js',
  'js/curriculum/u10-devisen.js',
  'js/curriculum/u11-kredite.js',
  'js/curriculum/u12-bankpraxis.js',
  'js/custom.js',
  'js/engine.js',
  'js/hints.js',
  'js/i18n.js',
  'js/icons.js',
  'js/lang/en.js',
  'js/lang/pl.js',
  'js/lesson.js',
  'js/news.js',
  'js/quests.js',
  'js/saved.js',
  'js/search.js',
  'js/sound.js',
  'js/state.js',
  'js/stats.js',
  'js/store.js',
  'js/sync.js',
  'js/ui.js',
  'js/util.js',
  'js/views/card.js',
  'js/views/charts.js',
  'js/views/custom.js',
  'js/views/know.js',
  'js/views/lesson.js',
  'js/views/news.js',
  'js/views/onboarding.js',
  'js/views/path.js',
  'js/views/profile.js',
  'js/views/quests.js',
  'js/views/results.js',
  'js/views/resume.js',
  'js/views/stats.js',
  'js/views/sync.js',
  'js/views/train.js',
  'js/views/week.js',
  'js/week.js',
  'manifest.webmanifest',
];
const CACHE = `kopfkapital-${STAMP}`;

self.addEventListener('install', (e) => {
  // reload: am Zwischenspeicher des Browsers vorbei, sonst kämen bis zu 10 Minuten alte Dateien
  e.waitUntil(
    caches
      .open(CACHE)
      .then((c) => c.addAll(FILES.map((f) => new Request(f, { cache: 'reload' }))))
      .then(() => self.skipWaiting()),
  );
});

self.addEventListener('activate', (e) => {
  e.waitUntil(
    caches
      .keys()
      .then((keys) => Promise.all(keys.filter((k) => k.startsWith('kopfkapital-') && k !== CACHE).map((k) => caches.delete(k))))
      .then(() => self.clients.claim()),
  );
});

self.addEventListener('fetch', (e) => {
  const req = e.request;
  if (req.method !== 'GET' || new URL(req.url).origin !== self.location.origin) return;
  e.respondWith(
    caches.open(CACHE).then(async (c) => {
      const hit = await c.match(req, { ignoreSearch: true });
      if (hit) return hit;
      try {
        return await fetch(req);
      } catch {
        return (req.mode === 'navigate' && (await c.match('./'))) || Response.error();
      }
    }),
  );
});
