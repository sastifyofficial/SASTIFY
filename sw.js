const CACHE_NAME = 'sastify-shell-v1';
const APP_SHELL = ['/offline.html', '/app-icon.svg'];

self.addEventListener('install', event => {
  event.waitUntil(
    caches.open(CACHE_NAME)
      .then(cache => cache.addAll(APP_SHELL))
      .then(() => self.skipWaiting())
  );
});

self.addEventListener('activate', event => {
  event.waitUntil(
    caches.keys()
      .then(keys => Promise.all(keys.filter(key => key !== CACHE_NAME).map(key => caches.delete(key))))
      .then(() => self.clients.claim())
  );
});

self.addEventListener('fetch', event => {
  const request = event.request;
  const url = new URL(request.url);
  if (request.method !== 'GET' || url.origin !== self.location.origin) return;

  if (request.mode === 'navigate') {
    event.respondWith(
      fetch(request)
        .then(response => {
          if (response && response.ok) {
            const copy = response.clone();
            caches.open(CACHE_NAME).then(cache => cache.put(request, copy));
          }
          return response;
        })
        .catch(async () => (await caches.match(request)) || (await caches.match('/offline.html')))
    );
    return;
  }

  if (url.pathname === '/app-icon.svg' || url.pathname === '/offline.html') {
    event.respondWith(
      caches.match(request).then(cached => cached || fetch(request))
    );
  }
});

// Receive Web Push messages sent by the SASTIFY notification backend.
self.addEventListener('push', event => {
  let payload = {};
  try {
    payload = event.data ? event.data.json() : {};
  } catch (_) {
    payload = { body: event.data ? event.data.text() : '' };
  }

  const title = String(payload.title || 'SASTIFY').slice(0, 100);
  const options = {
    body: String(payload.body || 'You have a new notification.').slice(0, 240),
    icon: payload.icon || '/app-icon.svg',
    badge: payload.badge || '/app-icon.svg',
    tag: payload.tag || 'sastify-notification',
    data: { url: payload.url || '/', notificationId: payload.notification_id || null },
    renotify: Boolean(payload.renotify),
    timestamp: Number(payload.timestamp) || Date.now(),
    ...(payload.image ? { image: payload.image } : {})
  };

  event.waitUntil(self.registration.showNotification(title, options));
});

// Open the relevant SASTIFY page when a notification is tapped.
self.addEventListener('notificationclick', event => {
  event.notification.close();
  const target = new URL(
    event.notification.data && event.notification.data.url
      ? event.notification.data.url
      : '/',
    self.location.origin
  );

  if (target.origin !== self.location.origin) return;

  event.waitUntil((async () => {
    const windows = await self.clients.matchAll({
      type: 'window',
      includeUncontrolled: true
    });

    for (const client of windows) {
      if ('focus' in client) {
        if ('navigate' in client && client.url !== target.href) {
          await client.navigate(target.href);
        }
        return client.focus();
      }
    }

    if (self.clients.openWindow) return self.clients.openWindow(target.href);
  })());
});

