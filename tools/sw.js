// The whole shell, kept on the device.
//
// Cache-first, deliberately: every file this app is made of is precached at install, so
// a launch with no network is a launch from disk and not a race the network can lose.
// Content and history never come through here — they are in IndexedDB, which the app
// reads directly — so this cache holds only the shell, and holds it whole.
//
// This file is the template. tools/precache.sh stamps VERSION and PRECACHE onto the
// front of it at build time and writes public/sw.js, so the worker's own bytes change
// whenever any asset does — which is the only thing a browser checks when deciding
// whether to install a new worker. Keeping the list in a file this one imported looked
// tidier and was wrong: the shell went stale for a whole extra navigation.

// Install is all-or-nothing: a partial shell would serve a stale app.js beside a fresh
// index.html, which is worse offline than not being installed at all.
self.addEventListener("install", (event) => {
  event.waitUntil(
    caches.open(VERSION).then((cache) => cache.addAll(PRECACHE)).then(() => self.skipWaiting())
  );
});

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches.keys()
      .then((names) => Promise.all(names.filter((name) => name !== VERSION).map((name) => caches.delete(name))))
      .then(() => self.clients.claim())
  );
});

self.addEventListener("fetch", (event) => {
  const request = event.request;
  if (request.method !== "GET") return; // generation is a POST to Cerebras — never ours to answer
  const url = new URL(request.url);
  if (url.origin !== self.location.origin) return;

  // A navigation to any address is the same shell: routes live in the hash, and a deep
  // link opened offline must not depend on the server that would have served "/".
  if (request.mode === "navigate") {
    event.respondWith(caches.match("index.html").then((hit) => hit || fetch(request)));
    return;
  }

  event.respondWith(caches.match(request).then((hit) => hit || fetch(request)));
});
