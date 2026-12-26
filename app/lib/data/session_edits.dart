import 'dart:convert';

import 'session_browser.dart';

const _keyPrefix = 'session-end.edits:';

/// The unsaved values of an open screen as JSON data, null when it has none.
typedef SessionValues = Map<String, Object?>? Function();

/// Carries what the open screens have not saved across the login.
class SessionEdits {
  SessionEdits(this._browser);

  /// Null outside the web, where nothing is registered or stored.
  final SessionBrowser? _browser;

  final _screens = <String, SessionValues>{};

  void register(String name, SessionValues values) {
    if (_browser != null) {
      _screens[name] = values;
    }
  }

  void unregister(String name, SessionValues values) {
    if (_screens[name] == values) {
      _screens.remove(name);
    }
  }

  /// To be called only when the session has ended.
  void save() {
    final browser = _browser;
    if (browser == null) {
      return;
    }
    for (final MapEntry(key: name, value: read) in _screens.entries) {
      final values = read();
      if (values == null) {
        browser.remove(_key(browser.page, name));
      } else {
        browser.write(_key(browser.page, name), jsonEncode(values));
      }
    }
  }

  /// The stored values of [name], which are deleted.
  Map<String, Object?>? take(String name) {
    final browser = _browser;
    if (browser == null) {
      return null;
    }
    final key = _key(browser.page, name);
    final stored = browser.read(key);
    if (stored == null) {
      return null;
    }
    browser.remove(key);
    try {
      final values = jsonDecode(stored);
      return values is Map<String, Object?> ? values : null;
    } on FormatException {
      return null;
    }
  }

  String _key(Uri page, String name) =>
      '$_keyPrefix${page.path}?${page.query}:$name';
}
