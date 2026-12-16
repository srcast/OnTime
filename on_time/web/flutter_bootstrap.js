{{flutter_js}}
{{flutter_build_config}}

// no serviceWorkerSettings: Flutter's service worker is deprecated (it removes itself),
// the app has its own -> sw.js, registered in index.html
_flutter.loader.load();
