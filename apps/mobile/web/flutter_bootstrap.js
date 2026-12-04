{{flutter_js}}
{{flutter_build_config}}

// Dayflow's own service worker (sw.js, written by tool/pwa_postbuild.mjs and
// registered in index.html) replaces Flutter's deprecated one, so no
// serviceWorkerSettings here. CanvasKit is served from this origin (not the
// gstatic CDN) so the service worker can cache it and the app opens offline.
_flutter.loader.load({
  config: {
    canvasKitBaseUrl: 'canvaskit/',
  },
});
