// Cache only an anonymous boot document and its static dependencies. Never store
// authenticated HTML, command responses, photos, or task data in Cache Storage.
const shell = 'kutodo-shell-' + location.search;
const assets = ['/app.css', '/fonts/Nunito.ttf', '/storage.js', '/import.js', '/profile.js', '/favicon.svg',
  '/favicon.ico', '/kutodo-horizontal-light.svg', '/kutodo-horizontal-dark.svg',
  '/manifest.webmanifest', '/apple-touch-icon.png', '/icon-192.png', '/icon-512.png', '/icon-maskable-512.png'];

async function installShell() {
  const response = await fetch('/', {credentials: 'omit', cache: 'no-store'});
  if (!response.ok) throw Error('Offline shell unavailable');
  const html = await response.text();
  if (!html.includes('class="auth"')) throw Error('Expected anonymous page');
  const scripts = [...html.matchAll(/<script\b[^>]*\bsrc="(\/[^"\s]+)"/g)].map(m => m[1]);
  const cache = await caches.open(shell);
  await cache.addAll([...new Set([...assets, ...scripts])].map(path =>
    new Request(path, {credentials: 'omit', cache: 'reload'})));
  await cache.put('/', new Response(html.replace('<head>', '<head><meta name="kutodo-offline">'),
    {headers: {'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-store'}}));
}

self.addEventListener('install', event => event.waitUntil(installShell().then(() => self.skipWaiting())));
self.addEventListener('activate', event => event.waitUntil((async () => {
  for (const name of await caches.keys()) {
    if (name.startsWith('kutodo-shell-') && name !== shell) await caches.delete(name);
  }
  await self.clients.claim();
})()));
self.addEventListener('fetch', event => {
  const req = event.request;
  const url = new URL(req.url);
  if (req.method !== 'GET' || url.origin !== location.origin) return;
  const home = req.mode === 'navigate' && url.pathname === '/';
  if (!home && !assets.includes(url.pathname) && req.destination !== 'script') return;
  event.respondWith((async () => {
    const cache = await caches.open(shell);
    try {
      const response = await fetch(req);
      if (response.status < 500) return response;
      return await cache.match(home ? '/' : req) || response;
    } catch {
      return await cache.match(home ? '/' : req) || Response.error();
    }
  })());
});
