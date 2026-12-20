import 'package:flutter_test/flutter_test.dart';
import 'package:che_gatto_guardi/ui/core/app_theme.dart';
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
        final theme = Theme.of(context);
        expect(theme.brightness, brightness);
        expect(theme.textTheme.bodyMedium?.fontFamily, contains(themeFont));
        expect(theme.inputDecorationTheme.border, isA<OutlineInputBorder>());
      });
    }
  }
}
