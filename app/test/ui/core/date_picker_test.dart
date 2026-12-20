import 'package:che_gatto_guardi/ui/core/date_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _yearsAgo = 10;
const _yearsAhead = 10;
const _openLabel = 'open';

void main() {
  for (final offset in [-_yearsAgo, _yearsAhead]) {
    testWidgets('opens for a date $offset years from now', (tester) async {
      final now = DateTime.now();
      final initial = DateTime(now.year + offset, now.month, 1);
      DateTime? picked;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => picked = await pickDate(context, initial),
              child: const Text(_openLabel),
            ),
          ),
        ),
      );

      await tester.tap(find.text(_openLabel));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(DatePickerDialog), findsOneWidget);

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(picked, initial);
    });
  }
}
