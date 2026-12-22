// A running game keeps its in-memory state. New launches use the latest complete pack.
const prefix = 'dice-poker:' + self.registration.scope + ':';
const release = prefix + '__VERSION__';
const integrity = __FILES__;
const files = Object.keys(integrity);
const urls = new Set(files.map(name => new URL(name, self.registration.scope).href));

self.addEventListener('install', event => {
    event.waitUntil((async () => {
        const cache = await caches.open(release);
        // Reject the entire update if a CDN serves a mix of two builds.
        await cache.addAll(files.map(name => new Request(name, {
            cache: 'no-cache', integrity: integrity[name]
        })));
        await self.skipWaiting();
    })());
});

self.addEventListener('activate', event => {
    event.waitUntil((async () => {
        for (const key of await caches.keys()) {
            if (key.startsWith(prefix) && key !== release) await caches.delete(key);
        }
        await self.clients.claim();
    })());
});

self.addEventListener('fetch', event => {
    if (event.request.method !== 'GET') return;
    const url = new URL(event.request.url);
    url.search = '';
    if (url.href === self.registration.scope) url.pathname += 'index.html';
    if (!urls.has(url.href)) return;
    event.respondWith(caches.open(release).then(async cache =>
        (await cache.match(url.href)) || fetch(event.request)
    ));
});
