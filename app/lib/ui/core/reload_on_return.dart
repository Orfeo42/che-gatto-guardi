import 'dart:async';

import 'package:material_ui/material_ui.dart';

typedef PageObserver = RouteObserver<PageRoute<void>>;

mixin ReloadOnReturn<T extends StatefulWidget> on State<T>
    implements RouteAware {
  PageObserver get pageObserver;

  Future<void> reloadOnReturn();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of<void>(context);
    if (route is PageRoute<void>) {
      pageObserver.subscribe(this, route);
    }
  }

  @override
  void dispose() {
    pageObserver.unsubscribe(this);
    super.dispose();
  }

  @override
  void didPopNext() => unawaited(reloadOnReturn());

  @override
  void didPush() {}

  @override
  void didPushNext() {}

  @override
  void didPop() {}
}
