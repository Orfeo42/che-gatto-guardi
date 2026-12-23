{{flutter_js}}
{{flutter_build_config}}

// Without settings for Flutter's old service worker: its cleanup would remove
// the worker of the push notifications and reload the open pages.
_flutter.loader.load();
