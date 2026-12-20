import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../app_test.dart';

const wideAndNarrowSizes = [narrowSize, wideSize];

void main() {
  for (final brightness in Brightness.values) {
    for (final size in wideAndNarrowSizes) {
      testWidgets('builds in ${brightness.name} mode at $size', (tester) async {
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

        await pumpApp(tester, size: size);

        expect(tester.takeException(), isNull);
        final context = tester.element(find.byType(Scaffold).first);
        expect(Theme.of(context).brightness, brightness);
      });
    }
  }
}
