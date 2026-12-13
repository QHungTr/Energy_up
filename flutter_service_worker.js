// Self-destructing service worker to clear legacy cached Flutter bundles
self.addEventListener('install', function () {
  self.skipWaiting();
});
self.addEventListener('activate', function (event) {
  event.waitUntil(
    caches.keys().then(function (keys) {
      return Promise.all(keys.map(function (k) { return caches.delete(k); }));
    }).then(function () {
      return self.registration.unregister();
    }).then(function () {
      return self.clients.matchAll({ type: 'window' });
    }).then(function (clients) {
      clients.forEach(function (c) {
        if (c && 'navigate' in c) {
          c.navigate(c.url).catch(function () {});
        }
      });
    }).catch(function () {})
  );
});