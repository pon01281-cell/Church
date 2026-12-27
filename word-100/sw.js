self.addEventListener('install', function (e) { self.skipWaiting(); });
self.addEventListener('activate', function (e) { e.waitUntil(self.clients.claim()); });

self.addEventListener('push', function (e) {
  var d = {};
  try { d = e.data ? e.data.json() : {}; } catch (err) { d = { body: e.data ? e.data.text() : '' }; }
  var title = d.title || '말씀 100℃';
  var opts = {
    body: d.body || '오늘 말씀 100℃ 달성!',
    icon: 'icon-192.png',
    badge: 'icon-192.png',
    tag: 'word100-100c',
    data: { url: './' },
    vibrate: [80, 40, 80]
  };
  e.waitUntil(self.registration.showNotification(title, opts));
});

self.addEventListener('notificationclick', function (e) {
  e.notification.close();
  e.waitUntil(self.clients.matchAll({ type: 'window', includeUncontrolled: true }).then(function (list) {
    for (var i = 0; i < list.length; i++) {
      if (list[i].url.indexOf('/word-100/') >= 0) return list[i].focus();
    }
    if (self.clients.openWindow) return self.clients.openWindow('./');
  }));
});
