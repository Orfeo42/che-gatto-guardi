import 'package:dio/dio.dart';

import 'session_browser.dart';
import 'session_edits.dart';

const sessionProbePath = '/oauth2/auth';
const sessionReloadedAtKey = 'session-end.reloaded-at';
const sessionFragmentKey = 'session-end.fragment';
const sessionReloadInterval = Duration(seconds: 10);
const _unauthorized = 401;

enum _Session {
  /// The page is leaving for the login.
  leaving,

  /// The proxy accepts the session, so the call can be sent again.
  valid,

  /// Nothing to do about the 401.
  unknown,
}

/// On the web the app sits behind a login proxy, which answers 401 once the
/// session has ended: a reload of the page then leads to the login and back.
class SessionEndInterceptor extends Interceptor {
  SessionEndInterceptor(this._browser, this._probe)
    : edits = SessionEdits(_browser);

  /// The unsaved values written before leaving.
  final SessionEdits edits;

  /// Null outside the web, where a 401 stays an error.
  final SessionBrowser? _browser;

  /// Must not have this interceptor, or a 401 of the probe would wait for itself.
  final Dio _probe;

  /// Shared by the calls that fail together.
  Future<_Session>? _probing;

  /// Goes back to the location the app had before the login, which loses it,
  /// takes the stored values and keeps the location for the next time. To be
  /// called before the app reads its first route.
  void restoreLocation() {
    final browser = _browser;
    if (browser == null) {
      return;
    }
    final fragment = browser.read(sessionFragmentKey);
    if (fragment != null) {
      browser.remove(sessionFragmentKey);
      browser.restoreFragment(fragment);
    }
    edits.takeStored();
    browser.keepFragment(sessionFragmentKey);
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
    final session = await (_probing ??= _checkSession(browser));
    if (session == _Session.leaving) {
      // The call stays pending, so that no error shows while the page leaves.
      return;
    }
    _probing = null;
    if (session == _Session.unknown) {
      handler.next(err);
      return;
    }
    // The 401 came from the proxy, so the call never reached the API.
    final request = err.requestOptions;
    final data = request.data;
    try {
      // Through the probe client, which does not come back here.
      handler.resolve(
        await _probe.fetch<dynamic>(
          // A multipart body can be sent only once.
          data is FormData ? request.copyWith(data: data.clone()) : request,
        ),
      );
    } on DioException catch (error) {
      handler.next(error);
    }
  }

  Future<_Session> _checkSession(SessionBrowser browser) async {
    // A tab nobody looks at must not go to the login.
    await browser.whenVisible();
    try {
      await _probe.getUri<void>(
        browser.page.resolve(sessionProbePath),
        options: Options(headers: {'Cache-Control': 'no-cache'}),
      );
      return _Session.valid;
    } on DioException catch (error) {
      if (error.response?.statusCode != _unauthorized) {
        return _Session.unknown;
      }
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final last = int.tryParse(browser.read(sessionReloadedAtKey) ?? '');
    if (last != null && now - last < sessionReloadInterval.inMilliseconds) {
      return _Session.unknown;
    }
    browser.write(sessionReloadedAtKey, '$now');
    final editor = edits.save();
    if (editor != null) {
      // Also of the page itself: a login without a form keeps the fragment.
      browser.replaceFragment('#$editor');
    }
    browser.write(sessionFragmentKey, browser.fragment);
    browser.reload();
    return _Session.leaving;
  }
}
