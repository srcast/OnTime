// offline support. Network first: online it always gets the published version,
// the saved copy is only used without network (so an update is never stuck)
const CACHE = "ontime";

// loaded by the database worker or only when needed -> the page doesn't list them
const EXTRA = [
  "./",
  "manifest.json",
  "sqlite3.wasm",
  "drift_worker.js",
  "assets/assets/translations/pt-PT.json",
  "assets/assets/translations/en.json",
  "assets/assets/translations/fr.json",
];

self.addEventListener("install", () => self.skipWaiting());

self.addEventListener("activate", (event) => event.waitUntil(self.clients.claim()));

// the page sends what it loaded (on the first visit it was not yet controlled by this worker)
self.addEventListener("message", (event) => {
  event.waitUntil(
    caches.open(CACHE).then((cache) =>
      Promise.all(
        [...EXTRA, ...event.data].map(async (url) => {
          try {
            const response = await fetch(url);
            if (response.ok) await cache.put(url, response);
          } catch (_) {
            // no network -> keeps what was saved before
          }
        }),
      ),
    ),
  );
});

self.addEventListener("fetch", (event) => {
  const request = event.request;
  if (request.method !== "GET" || !request.url.startsWith("http")) return;

  event.respondWith(
    (async () => {
      const cache = await caches.open(CACHE);
      try {
        // no-cache -> asks the server if the file changed, never trusts the browser's copy
        const response = await fetch(request.url, { cache: "no-cache" });
        if (response.ok) await cache.put(request.url, response.clone());
        return response;
      } catch (error) {
        const saved = await cache.match(request.url);
        if (saved) return saved;
        throw error;
      }
    })(),
  );
});
