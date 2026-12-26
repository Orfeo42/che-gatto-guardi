import 'package:material_ui/material_ui.dart';

mixin RouteVisibility<T extends StatefulWidget> on State<T> {
  bool _visible = true;

  bool get visible => _visible;

  void onVisibleAgain();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final tabShown = TickerMode.valuesOf(context).enabled;
    final onTop = ModalRoute.isCurrentOf(context) ?? true;
    final wasVisible = _visible;
    _visible = tabShown && onTop;
    if (_visible && !wasVisible) {
      onVisibleAgain();
    }
  }
}
