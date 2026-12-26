export 'session_browser_io.dart'
    if (dart.library.js_interop) 'session_browser_web.dart';

/// The parts of the browser that the end of a session needs. A storage that
/// does not work reads as empty and drops what is written.
abstract interface class SessionBrowser {
  Uri get page;

  /// The `#…` part of the page, where the app keeps its location.
  String get fragment;

  String? read(String key);

  void write(String key, String value);

  void remove(String key);

  /// Puts [fragment] in the address of a page that has none.
  void restoreFragment(String fragment);

  void reload();
}
