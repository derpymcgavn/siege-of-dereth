"use strict";

const version = new URL(self.location.href).searchParams.get("v");
const prefix = "siege-game-";
const cacheName = prefix + version;
const core = ["index.wasm", "index.pck"].map(name => "/play/build/" + version + "/" + name);
const inFlight = new Map();

self.addEventListener("install", event => event.waitUntil(self.skipWaiting()));
self.addEventListener("activate", event => event.waitUntil((async () => {
  await Promise.all((await caches.keys()).filter(key => key.startsWith(prefix) && key !== cacheName)
    .map(key => caches.delete(key)));
  await self.clients.claim();
})()));

async function warm(path) {
  if (inFlight.has(path)) return inFlight.get(path);
  const download = (async () => {
    const cache = await caches.open(cacheName);
    if (await cache.match(path)) return;
    const response = await fetch(path);
    if (!response.ok || response.redirected) throw new Error("Game data unavailable");
    await cache.put(path, response);
  })();
  inFlight.set(path, download);
  try { await download; } finally { inFlight.delete(path); }
}

self.addEventListener("message", event => {
  if (event.data !== "preload" || !event.ports[0]) return;
  event.waitUntil(Promise.all(core.map(warm)).then(
    () => event.ports[0].postMessage(true),
    () => event.ports[0].postMessage(false)
  ));
});

self.addEventListener("fetch", event => {
  const request = event.request;
  const url = new URL(request.url);
  if (request.method !== "GET" || request.headers.has("range") || url.origin !== self.location.origin
      || url.search || !core.includes(url.pathname)) return;
  const load = (async () => {
    try {
      const cache = await caches.open(cacheName);
      if (inFlight.has(url.pathname)) await inFlight.get(url.pathname).catch(() => {});
      const existing = await cache.match(url.pathname);
      if (existing) return { response: existing };
      const response = await fetch(request);
      const saved = response.ok && !response.redirected ? cache.put(url.pathname, response.clone()) : null;
      return { response, saved };
    } catch {
      return { response: await fetch(request) };
    }
  })();
  event.respondWith(load.then(result => result.response));
  event.waitUntil(load.then(result => result.saved).catch(() => {}));
});
