// Writes build/web/sw.js after `flutter build web`: the offline copy of the site for iPhone and the browser.
// The app's files are saved on the phone when the service worker installs; after that the site opens without
// internet. With internet the newest files are always taken first, so updates arrive at once.
// Usage: node tools/make_sw.mjs [build/web]
import { createHash } from 'node:crypto';
import { readdirSync, readFileSync, statSync, writeFileSync } from 'node:fs';
import { join, relative, sep } from 'node:path';

const root = process.argv[2] ?? 'build/web';

// Not precached: debug symbols and source maps, Flutter's old worker, and renderer builds that iPhone does not use
// (they are still cached the first time a browser loads them).
const skip = (p) =>
  /\.(symbols|map)$/.test(p) ||
  /^\./.test(p) ||
  p.includes('/.') ||
  ['flutter_service_worker.js', 'sw.js', 'version.json'].includes(p) ||
  /^canvaskit\/(chromium|webparagraph|skwasm|wimp)/.test(p);

const files = [];
const walk = (dir) => {
  for (const name of readdirSync(dir)) {
    const full = join(dir, name);
    if (statSync(full).isDirectory()) walk(full);
    else files.push(relative(root, full).split(sep).join('/'));
  }
};
walk(root);
const keep = files.filter((p) => !skip(p)).sort();
// Chrome, Edge and other Chromium browsers load their own CanvasKit build; Safari (iPhone) does not need it.
const chromium = files.filter((p) => /^canvaskit\/chromium\/.*\.(js|wasm)$/.test(p)).sort();

const hash = createHash('sha256');
for (const p of [...keep, ...chromium]) hash.update(p).update(readFileSync(join(root, p)));
const version = hash.digest('hex').slice(0, 12);

const sw = `// Made by tools/make_sw.mjs — do not edit. Offline copy of Arithmetix, version ${version}.
const CACHE = 'arx-${version}';
const FILES = ${JSON.stringify(['./', ...keep.filter((p) => p !== 'index.html')], null, 0)};
const CHROMIUM = ${JSON.stringify(chromium)};
// navigator.userAgentData exists only in Chromium browsers
const ALL = self.navigator && 'userAgentData' in self.navigator ? [...FILES, ...CHROMIUM] : FILES;

self.addEventListener('install', (e) => {
  e.waitUntil(caches.open(CACHE).then((c) => c.addAll(ALL)).then(() => self.skipWaiting()));
});

self.addEventListener('activate', (e) => {
  e.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(keys.filter((k) => k.startsWith('arx-') && k !== CACHE).map((k) => caches.delete(k))))
      .then(() => self.clients.claim()),
  );
});

// Network first (fresh files when online), the saved copy when offline. Only this site's own files:
// the league, sign-in and update checks always go to the network.
self.addEventListener('fetch', (e) => {
  const req = e.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);
  if (url.origin !== location.origin || url.pathname.startsWith('/_vercel/')) return;
  e.respondWith(
    caches.open(CACHE).then(async (c) => {
      try {
        const res = await fetch(req);
        if (res.ok && res.type === 'basic') c.put(req, res.clone());
        return res;
      } catch (err) {
        const hit = await c.match(req, { ignoreSearch: true });
        if (hit) return hit;
        if (req.mode === 'navigate') return (await c.match('./')) || Response.error();
        throw err;
      }
    }),
  );
});
`;
writeFileSync(join(root, 'sw.js'), sw);
const mb = keep.reduce((a, p) => a + statSync(join(root, p)).size, 0) / 1e6;
console.log(`sw.js: version ${version}, ${keep.length + 1} files precached, ${mb.toFixed(1)} MB`);
