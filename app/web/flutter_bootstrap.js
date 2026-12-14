{{flutter_js}}
{{flutter_build_config}}

// CanvasKit is loaded from this site (not from Google's CDN), so the offline copy below has everything the app needs.
_flutter.loader.load({
  config: { canvasKitBaseUrl: 'canvaskit/' },
});

// Offline: sw.js (made by tools/make_sw.mjs after each web build) keeps the app's files on the phone.
if ('serviceWorker' in navigator) {
  window.addEventListener('load', () => navigator.serviceWorker.register('sw.js').catch(() => {}));
}
