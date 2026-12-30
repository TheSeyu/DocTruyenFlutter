// Mạng trước, bộ nhớ đệm sau: khi mất mạng vẫn mở được ứng dụng và truyện đã tải.
const CACHE = 'raiku-flutter-shell';
const EXTRA = ['./', 'assets/assets/images/not_found.svg', 'assets/assets/images/sakura.png',
  'assets/assets/images/avatar_login.webp', 'assets/assets/images/app_icon.png',
  'assets/assets/images/girl.png'].map((p) => new URL(p, self.registration.scope).href);
const cacheable = (url) => url.origin === location.origin &&
  !url.pathname.startsWith('/api/') && !url.pathname.startsWith('/media/');
self.addEventListener('install', (e) => e.waitUntil(
  caches.open(CACHE).then((c) => c.addAll(EXTRA)).then(() => self.skipWaiting())));
self.addEventListener('activate', (e) => e.waitUntil(self.clients.claim()));
self.addEventListener('message', (e) => e.waitUntil(caches.open(CACHE).then((c) => Promise.all(
  [...new Set(e.data)].filter((u) => cacheable(new URL(u))).map(async (u) => {
    if (!(await c.match(u))) await c.add(u).catch(() => {});
  })))));
self.addEventListener('fetch', (e) => {
  const url = new URL(e.request.url);
  if (e.request.method !== 'GET' || !cacheable(url)) return;
  const page = e.request.mode === 'navigate';
  const key = page ? EXTRA[0] : e.request;
  e.respondWith(fetch(e.request).then((res) => {
    if (res.ok) {
      const copy = res.clone();
      e.waitUntil(caches.open(CACHE).then((c) => c.put(key, copy)));
    }
    return res;
  }).catch(async () => (await (await caches.open(CACHE)).match(key)) || Response.error()));
});
