import 'package:che_gatto_guardi/l10n/app_localizations.dart';
import 'package:che_gatto_guardi/ui/core/amount_field.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _label = 'Price';
const _unit = 'CHF / hour';
const _hint = '5.00';
const _typed = '7';
const _badAmount = 'abc';
const _amountError = 'Enter an amount like 12.50';
const _visible = 1.0;
const _hidden = 0.0;

double _opacityOf(WidgetTester tester, String text) => tester
    .widget<AnimatedOpacity>(
      find
          .ancestor(of: find.text(text), matching: find.byType(AnimatedOpacity))
          .first,
    )
    .opacity;

Future<GlobalKey<FormState>> _pumpField(
  WidgetTester tester, {
  bool required = false,
}) async {
  final formKey = GlobalKey<FormState>();
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: Material(
        child: Form(
          key: formKey,
          child: AmountField(
            label: _label,
            unit: _unit,
            hint: _hint,
            required: required,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return formKey;
}

void main() {
  testWidgets('empty and unfocused shows the hint and the unit', (
    tester,
  ) async {
    await _pumpField(tester);

    expect(find.text(_label), findsOneWidget);
    expect(_opacityOf(tester, _hint), _visible);
    expect(_opacityOf(tester, _unit), _visible);
  });

  testWidgets('a typed amount keeps the unit and hides the hint', (
    tester,
  ) async {
    await _pumpField(tester);

    await tester.enterText(find.byType(TextFormField), _typed);
    await tester.pumpAndSettle();

    expect(_opacityOf(tester, _hint), _hidden);
    expect(_opacityOf(tester, _unit), _visible);
  });

  testWidgets('an empty optional amount is valid', (tester) async {
    final formKey = await _pumpField(tester);

    expect(formKey.currentState!.validate(), isTrue);
  });

  testWidgets('an empty required amount is rejected', (tester) async {
    final formKey = await _pumpField(tester, required: true);

    expect(formKey.currentState!.validate(), isFalse);
    await tester.pumpAndSettle();
    expect(find.text(_amountError), findsOneWidget);
  });

  testWidgets('typing an invalid amount shows the error at once', (
    tester,
  ) async {
    await _pumpField(tester);

    await tester.enterText(find.byType(TextFormField), _badAmount);
    await tester.pumpAndSettle();

    expect(find.text(_amountError), findsOneWidget);
  });

  testWidgets('an amount that does not parse is rejected', (tester) async {
    final formKey = await _pumpField(tester);

    await tester.enterText(find.byType(TextFormField), _badAmount);

    expect(formKey.currentState!.validate(), isFalse);
  });
}
