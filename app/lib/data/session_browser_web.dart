import 'package:web/web.dart';

import 'session_browser.dart';

SessionBrowser? createSessionBrowser() => const _WebSessionBrowser();

class _WebSessionBrowser implements SessionBrowser {
  const _WebSessionBrowser();

  @override
  Uri get page => Uri.base;

  @override
  String get fragment => window.location.hash;

  @override
  String? read(String key) {
    try {
      return window.sessionStorage.getItem(key);
    } on Object {
      return null;
    }
  }

  @override
  void write(String key, String value) {
    try {
      window.sessionStorage.setItem(key, value);
    } on Object {
      // A disabled or full storage must not stop the reload.
    }
  }

  @override
  void remove(String key) {
    try {
      window.sessionStorage.removeItem(key);
    } on Object {
      // Nothing was stored in a storage that does not work.
    }
  }

  @override
  void restoreFragment(String fragment) {
    final location = window.location;
    if (location.hash.isEmpty) {
      // With the path: a bare fragment would resolve against the base href.
      window.history.replaceState(
        window.history.state,
        '',
        '${location.pathname}${location.search}$fragment',
      );
    }
  }

  @override
  void reload() => window.location.reload();
}
