import 'dart:async';

import 'package:material_ui/material_ui.dart';

mixin ReloadOnReturn<T extends StatefulWidget> on State<T> {
  bool _covered = false;

  Future<void> reloadOnReturn();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.isCurrentOf(context) ?? true;
    if (current && _covered) {
      unawaited(reloadOnReturn());
    }
    _covered = !current;
  }
}
