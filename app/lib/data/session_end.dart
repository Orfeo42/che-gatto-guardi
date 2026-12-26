import 'package:dio/dio.dart';

import 'session_browser.dart';

const sessionProbePath = '/oauth2/auth';
const sessionReloadedAtKey = 'session-end.reloaded-at';
const sessionFragmentKey = 'session-end.fragment';
const sessionReloadInterval = Duration(seconds: 10);
const _unauthorized = 401;

/// On the web the app sits behind a login proxy, which answers 401 once the
/// session has ended: a reload of the page then leads to the login and back.
class SessionEndInterceptor extends Interceptor {
  SessionEndInterceptor(this._browser, this._probe);

  /// Null outside the web, where a 401 stays an error.
  final SessionBrowser? _browser;

  /// Must not have this interceptor, or a 401 of the probe would wait for itself.
  final Dio _probe;

  /// Shared by the calls that fail together.
  Future<bool>? _leaving;

  /// Goes back to the location the app had before the reload, which the login
  /// loses. To be called before the app reads its first route.
  void restoreLocation() {
    final browser = _browser;
    final fragment = browser?.read(sessionFragmentKey);
    if (browser == null || fragment == null) {
      return;
    }
    browser.remove(sessionFragmentKey);
    browser.restoreFragment(fragment);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final browser = _browser;
    if (browser == null || err.response?.statusCode != _unauthorized) {
      handler.next(err);
      return;
    }
    if (await (_leaving ??= _leaveIfSessionEnded(browser))) {
      // The call stays pending, so that no error shows while the page leaves.
      return;
    }
    _leaving = null;
    handler.next(err);
  }

  Future<bool> _leaveIfSessionEnded(SessionBrowser browser) async {
    try {
      await _probe.getUri<void>(
        browser.page.resolve(sessionProbePath),
        options: Options(headers: {'Cache-Control': 'no-cache'}),
      );
      return false;
    } on DioException catch (error) {
      if (error.response?.statusCode != _unauthorized) {
        return false;
      }
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final last = int.tryParse(browser.read(sessionReloadedAtKey) ?? '');
    if (last != null && now - last < sessionReloadInterval.inMilliseconds) {
      return false;
    }
    browser.write(sessionReloadedAtKey, '$now');
    browser.write(sessionFragmentKey, browser.fragment);
    browser.reload();
    return true;
  }
}
