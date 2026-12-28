import 'dart:convert';

import 'session_browser.dart';

const _key = 'session-end.edits';

/// The unsaved values of an open screen as JSON data, null when it has none.
typedef SessionValues = Map<String, Object?>? Function();

/// Carries what the open screens have not saved across the login.
class SessionEdits {
  SessionEdits(this._browser);

  /// Null outside the web, where nothing is registered or stored.
  final SessionBrowser? _browser;

  final _screens =
      <String, ({SessionValues values, String? address, bool returnTo})>{};

  /// What [takeStored] found and no screen has taken yet.
  final _stored = <String, ({Map<String, Object?> values, String? address})>{};

  /// The values of a screen with an [address] are dropped unless the page is at
  /// it after the login. With [returnTo] the login returns there.
  void register(
    String name,
    SessionValues values, {
    String? address,
    bool returnTo = true,
  }) {
    if (_browser != null) {
      _screens[name] = (values: values, address: address, returnTo: returnTo);
    }
  }

  void unregister(String name, SessionValues values) {
    if (_screens[name]?.values == values) {
      _screens.remove(name);
    }
  }

  /// To be called only when the session has ended. Returns the address the login
  /// is to return to, of a screen with unsaved values.
  String? save() {
    final browser = _browser;
    if (browser == null) {
      return null;
    }
    final entries = {..._stored};
    String? returnTo;
    for (final MapEntry(key: name, value: screen) in _screens.entries) {
      final values = screen.values();
      if (values == null) {
        entries.remove(name);
      } else {
        entries[name] = (values: values, address: screen.address);
        if (screen.returnTo) {
          returnTo ??= screen.address;
        }
      }
    }
    if (entries.isNotEmpty) {
      browser.write(
        _key,
        jsonEncode({
          for (final MapEntry(key: name, value: entry) in entries.entries)
            name: {'address': entry.address, 'values': entry.values},
        }),
      );
    }
    return returnTo;
  }

  /// Empties the storage into memory, so that nothing shows up in a later load.
  /// Values with an address are dropped unless the page is at it. To be called
  /// once, when the address has been restored.
  void takeStored() {
    final browser = _browser;
    final stored = browser?.read(_key);
    if (browser == null || stored == null) {
      return;
    }
    browser.remove(_key);
    final Object? entries;
    try {
      entries = jsonDecode(stored);
    } on FormatException {
      return;
    }
    if (entries is! Map<String, Object?>) {
      return;
    }
    for (final MapEntry(key: name, value: entry) in entries.entries) {
      if (entry
          case {
            'address': final String? address,
            'values': final Map<String, Object?> values,
          }
          when address == null || '#$address' == browser.fragment) {
        _stored[name] = (values: values, address: address);
      }
    }
  }

  /// The values stored for [name], only once.
  Map<String, Object?>? take(String name) => _stored.remove(name)?.values;
}
