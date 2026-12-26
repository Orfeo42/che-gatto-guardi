import 'dart:async';

import 'package:che_gatto_guardi/data/session_browser.dart';

class FakeSessionBrowser implements SessionBrowser {
  static const location = '#/customers/1';

  final storage = <String, String>{};
  final restored = <String>[];
  final kept = <String>[];
  int reloads = 0;

  /// Holds [whenVisible] until completed, as a hidden page does.
  Completer<void>? hidden;

  @override
  Uri get page => Uri.parse('http://localhost/$fragment');

  @override
  String fragment = location;

  @override
  String? read(String key) => storage[key];

  @override
  void write(String key, String value) => storage[key] = value;

  @override
  void remove(String key) => storage.remove(key);

  @override
  void replaceFragment(String fragment) => this.fragment = fragment;

  @override
  void restoreFragment(String fragment) {
    restored.add(fragment);
    if (this.fragment.isEmpty) {
      this.fragment = fragment;
    }
  }

  @override
  void keepFragment(String key) => kept.add(key);

  @override
  Future<void> whenVisible() async => hidden?.future;

  @override
  void reload() => reloads++;
}
