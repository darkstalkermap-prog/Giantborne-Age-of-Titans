// WEBMT (docs/systems/WEBMT.md): the cross-origin isolation service worker for a host that cannot send the
// headers itself (GitHub Pages). The threaded engine (index.mt.*) needs SharedArrayBuffer, which a browser
// only gives a page that is cross-origin isolated: served with
//   Cross-Origin-Opener-Policy: same-origin
//   Cross-Origin-Embedder-Policy: require-corp
// web/launcher.html registers this worker only where it is the top page on a host listed in its
// COI_HOSTS (GitHub Pages), never inside the claude.ai Artifact viewer's frame. Once the worker controls
// the page, it adds the two headers to every same-origin response (the page, its scripts, the engine's
// workers), and the launcher reloads once so that the page itself arrives with them.
//
// Cross-origin requests made without CORS (the web fonts' stylesheet) would be blocked by require-corp, so
// they are asked again with CORS and no credentials (the font host answers CORS); if that fails the
// request goes out as it came, and at worst the page draws its fallback fonts.
//
// Nothing is cached: every request still goes to the network as before.
'use strict';

self.addEventListener('install', function () {
  self.skipWaiting();
});

self.addEventListener('activate', function (event) {
  event.waitUntil(self.clients.claim());
});

function isolated(response) {
  // Opaque and error responses cannot be given headers; they pass as they are.
  if (!response || response.status === 0 || response.type === 'opaque' || response.type === 'opaqueredirect') {
    return response;
  }
  const headers = new Headers(response.headers);
  headers.set('Cross-Origin-Opener-Policy', 'same-origin');
  headers.set('Cross-Origin-Embedder-Policy', 'require-corp');
  headers.set('Cross-Origin-Resource-Policy', 'same-origin');
  return new Response(response.body, { status: response.status, statusText: response.statusText, headers: headers });
}

self.addEventListener('fetch', function (event) {
  const request = event.request;
  // A request the browser may only answer from its cache (devtools) is left alone.
  if (request.cache === 'only-if-cached' && request.mode !== 'same-origin') return;
  let url;
  try {
    url = new URL(request.url);
  } catch (e) {
    return;
  }
  if (url.origin === self.location.origin) {
    event.respondWith(fetch(request).then(isolated));
    return;
  }
  if (request.mode === 'no-cors') {
    event.respondWith(fetch(new Request(request, { mode: 'cors', credentials: 'omit' })).catch(function () {
      return fetch(request);
    }));
  }
  // Other cross-origin requests (CORS already) need nothing.
});
