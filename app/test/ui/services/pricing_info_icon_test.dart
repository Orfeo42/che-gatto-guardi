import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/l10n/app_localizations.dart';
import 'package:che_gatto_guardi/ui/services/pricing_info_icon.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _step = 20;

Future<void> _showTooltip(
  WidgetTester tester,
  Locale locale,
  ServicePricing pricing, {
  int? stepMinutes,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      home: Scaffold(
        body: Center(
          child: PricingInfoIcon(pricing: pricing, stepMinutes: stepMinutes),
        ),
      ),
    ),
  );
  await tester.tap(find.byType(PricingInfoIcon));
  await tester.pumpAndSettle();
}

void main() {
  group('italian', () {
    const locale = Locale('it');

    testWidgets('unit pricing explains the quantity of one', (tester) async {
      await _showTooltip(tester, locale, ServicePricing.unit);

      expect(
        find.text(
          'Prezzo unitario: il prezzo si applica una volta per appuntamento, '
          'quantità 1',
        ),
        findsOneWidget,
      );
    });

    testWidgets('hourly pricing shows the service step', (tester) async {
      await _showTooltip(
        tester,
        locale,
        ServicePricing.hourly,
        stepMinutes: _step,
      );

      expect(
        find.text(
          'Prezzo orario: la durata viene arrotondata allo scatto del '
          'servizio ($_step min), mai meno di uno scatto',
        ),
        findsOneWidget,
      );
    });

    testWidgets('hourly pricing without a step omits it', (tester) async {
      await _showTooltip(tester, locale, ServicePricing.hourly);

      expect(
        find.text(
          'Prezzo orario: la durata viene arrotondata allo scatto del '
          'servizio, mai meno di uno scatto',
        ),
        findsOneWidget,
      );
    });

    testWidgets('daily pricing explains the day count', (tester) async {
      await _showTooltip(tester, locale, ServicePricing.daily);

      expect(
        find.text(
          'Prezzo giornaliero: i giorni sono la data di fine meno la data di '
          'inizio, mai meno di 1',
        ),
        findsOneWidget,
      );
    });
  });

  group('english', () {
    const locale = Locale('en');

    testWidgets('unit pricing explains the quantity of one', (tester) async {
      await _showTooltip(tester, locale, ServicePricing.unit);

      expect(
        find.text(
          'Unit price: the price applies once per appointment, quantity 1',
        ),
        findsOneWidget,
      );
    });

    testWidgets('hourly pricing shows the service step', (tester) async {
      await _showTooltip(
        tester,
        locale,
        ServicePricing.hourly,
        stepMinutes: _step,
      );

      expect(
        find.text(
          'Hourly price: the duration is rounded to the service step '
          '($_step min), never less than one step',
        ),
        findsOneWidget,
      );
    });

    testWidgets('hourly pricing without a step omits it', (tester) async {
      await _showTooltip(tester, locale, ServicePricing.hourly);

      expect(
        find.text(
          'Hourly price: the duration is rounded to the service step, never '
          'less than one step',
        ),
        findsOneWidget,
      );
    });

    testWidgets('daily pricing explains the day count', (tester) async {
      await _showTooltip(tester, locale, ServicePricing.daily);

      expect(
        find.text(
          'Daily price: the days are the end date minus the start date, never '
          'less than 1',
        ),
        findsOneWidget,
      );
    });
  });
}
