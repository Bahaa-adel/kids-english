const CACHE_NAME = 'kids-english-pwa-v3';

self.addEventListener('install', (event) => {
  event.waitUntil(
    (async () => {
      const cache = await caches.open(CACHE_NAME);
      try {
        const resp = await fetch('./precache_manifest.json', { cache: 'no-store' });
        if (resp.ok) {
          const files = await resp.json();
          // Cache in small batches so iOS Safari handles all assets smoothly.
          const batchSize = 12;
          for (let i = 0; i < files.length; i += batchSize) {
            const batch = files.slice(i, i + batchSize);
            await Promise.allSettled(
              batch.map((url) => cache.add(new Request(url, { cache: 'reload' })))
            );
          }
        }
      } catch (_) {
        // Fallback to caching the app shell if manifest fetch fails.
        await Promise.allSettled(
          ['./', './index.html', './manifest.json', './flutter_bootstrap.js', './main.dart.js']
            .map((url) => cache.add(url))
        );
      }
      await self.skipWaiting();
    })()
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      const keys = await caches.keys();
      await Promise.all(
        keys
          .filter((key) => key !== CACHE_NAME)
          .map((key) => caches.delete(key))
      );
      await self.clients.claim();
    })()
  );
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;
  // Let iOS/iPad Safari handle HTTP Range requests (e.g. MP3 audio) natively.
  if (req.headers.has('range')) return;

  const url = new URL(req.url);
  if (url.origin !== self.location.origin) return;

  event.respondWith(
    (async () => {
      const cache = await caches.open(CACHE_NAME);
      const cached = await cache.match(req, { ignoreSearch: true });
      if (cached) return cached;

      try {
        const networkResp = await fetch(req);
        if (networkResp && networkResp.status === 200) {
          cache.put(req, networkResp.clone());
        }
        return networkResp;
      } catch (_) {
        if (req.mode === 'navigate') {
          const fallback = await cache.match('./index.html');
          if (fallback) return fallback;
        }
        return new Response('Offline', { status: 503, statusText: 'Offline' });
      }
    })()
  );
});

