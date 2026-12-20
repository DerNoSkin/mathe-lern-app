// Service Worker: App offline verfügbar machen (zuerst aus dem Speicher, im Hintergrund aktualisieren).
const CACHE = 'kopfkapital-v1';
const FILES = [
  './',
  'index.html',
  'manifest.webmanifest',
  'css/app.css',
  'css/font.css',
  'fonts/space-grotesk-latin.woff2',
  'icons/apple-touch-icon.png',
  'icons/icon-192.png',
  'icons/icon-512.png',
  'js/app.js',
  'js/engine.js',
  'js/icons.js',
  'js/sound.js',
  'js/state.js',
  'js/util.js',
  'js/curriculum/index.js',
  'js/curriculum/helpers.js',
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
];

self.addEventListener('install', (e) => {
  e.waitUntil(
    caches
      .open(CACHE)
      .then((c) => c.addAll(FILES))
      .then(() => self.skipWaiting()),
  );
});

self.addEventListener('activate', (e) => {
  e.waitUntil(
    caches
      .keys()
      .then((keys) => Promise.all(keys.filter((k) => k !== CACHE).map((k) => caches.delete(k))))
      .then(() => self.clients.claim()),
  );
});

self.addEventListener('fetch', (e) => {
  const req = e.request;
  if (req.method !== 'GET' || new URL(req.url).origin !== self.location.origin) return;
  e.respondWith(
    caches.open(CACHE).then(async (c) => {
      const hit = await c.match(req, { ignoreSearch: true });
      const net = fetch(req)
        .then((res) => {
          if (res.ok) c.put(req, res.clone());
          return res;
        })
        .catch(() => null);
      if (hit) {
        e.waitUntil(net);
        return hit;
      }
      const res = await net;
      if (res) return res;
      if (req.mode === 'navigate') return (await c.match('index.html')) || Response.error();
      return Response.error();
    }),
  );
});
