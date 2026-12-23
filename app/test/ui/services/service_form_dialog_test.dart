import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/l10n/app_localizations.dart';
import 'package:che_gatto_guardi/ui/services/service_form_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../fake_repositories.dart';
import '../../fake_settings_repository.dart';

const _openLabel = 'open';
const _saveLabel = 'Save';
const _customBillingStepMinutes = 30;
const _enteredBillingStep = '20';
const _enteredBillingStepMinutes = 20;
const _stepLabel = 'Billing step (minutes)';
const _stepError = 'Enter a whole number from 1 to 1440';
const _amountError = 'Enter an amount like 12.50';
const _enteredPrice = '5,5';
const _enteredPriceMinor = 550;
const _zeroPrice = '0';
const _currentPrice = Money(amountMinor: 1234, currency: testCurrency);
const _currentPriceText = '12.34';
const _italianPriceText = '12,34';
const _priceLabel = 'Default price';
const _priceUnits = {
  ServicePricing.unit: '$testCurrency / appointment',
  ServicePricing.hourly: '$testCurrency / hour',
  ServicePricing.daily: '$testCurrency / day',
};

class _StepVariant {
  const _StepVariant(
    this.name,
    this.size,
    this.locale,
    this.stepLabel,
    this.priceText,
  );

  final String name;
  final Size size;
  final Locale locale;
  final String stepLabel;
  final String priceText;
}

const _phoneSize = Size(390, 1600);
const _desktopSize = Size(1280, 800);
const _stepVariants = [
  _StepVariant(
    'phone italian',
    _phoneSize,
    Locale('it'),
    'Passo di fatturazione (minuti)',
    _italianPriceText,
  ),
  _StepVariant(
    'phone english',
    _phoneSize,
    Locale('en'),
    _stepLabel,
    _currentPriceText,
  ),
  _StepVariant(
    'desktop italian',
    _desktopSize,
    Locale('it'),
    'Passo di fatturazione (minuti)',
    _italianPriceText,
  ),
  _StepVariant(
    'desktop english',
    _desktopSize,
    Locale('en'),
    _stepLabel,
    _currentPriceText,
  ),
];
const _pricingLabels = {
  ServicePricing.unit: 'Unit price',
  ServicePricing.hourly: 'Hourly price',
  ServicePricing.daily: 'Daily price',
};

Future<ServiceInput?> _saveForm(
  WidgetTester tester,
  Service? service, {
  ServicePricing? pricing,
  String? step,
  String? price,
}) async {
  ServiceInput? saved;
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => saved = await showServiceForm(
            context,
            currency: testCurrency,
            service: service,
          ),
          child: const Text(_openLabel),
        ),
      ),
    ),
  );
  await tester.tap(find.text(_openLabel));
  await tester.pumpAndSettle();
  if (service == null) {
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Name'),
      'Sitting',
    );
  }
  if (pricing != null) {
    await tester.tap(find.byType(DropdownButtonFormField<ServicePricing>));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_pricingLabels[pricing]!).last);
    await tester.pumpAndSettle();
  }
  if (step != null) {
    await tester.enterText(
      find.widgetWithText(TextFormField, _stepLabel),
      step,
    );
  }
  final entered = price ?? (service == null ? _enteredPrice : null);
  if (entered != null) {
    await tester.enterText(
      find.widgetWithText(TextFormField, _priceLabel),
      entered,
    );
  }
  await tester.tap(find.text(_saveLabel));
  await tester.pumpAndSettle();
  return saved;
}

void main() {
  testWidgets('editing a service sends its current billing step', (
    tester,
  ) async {
    const service = Service(
      id: serviceId,
      name: 'Walk',
      pricing: ServicePricing.hourly,
      billingStepMinutes: _customBillingStepMinutes,
      defaultPrice: _currentPrice,
    );

    final saved = await _saveForm(tester, service);

    expect(saved?.billingStepMinutes, _customBillingStepMinutes);
  });

  testWidgets('a new service sends the default billing step', (tester) async {
    final saved = await _saveForm(tester, null);

    expect(saved?.billingStepMinutes, newServiceBillingStepMinutes);
  });

  testWidgets('the step field is hidden for a unit-priced service', (
    tester,
  ) async {
    final saved = await _saveForm(tester, null);

    expect(find.text(_stepLabel), findsNothing);
    expect(saved?.pricing, ServicePricing.unit);
  });

  for (final variant in _stepVariants) {
    testWidgets('an hourly service shows its current step: ${variant.name}', (
      tester,
    ) async {
      tester.view.physicalSize = variant.size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const service = Service(
        id: serviceId,
        name: 'Walk',
        pricing: ServicePricing.hourly,
        billingStepMinutes: _customBillingStepMinutes,
        defaultPrice: _currentPrice,
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: variant.locale,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showServiceForm(
                context,
                currency: testCurrency,
                service: service,
              ),
              child: const Text(_openLabel),
            ),
          ),
        ),
      );
      await tester.tap(find.text(_openLabel));
      await tester.pumpAndSettle();

      expect(find.text(variant.stepLabel), findsOneWidget);
      expect(find.text('$_customBillingStepMinutes'), findsOneWidget);
      expect(find.text(variant.priceText), findsOneWidget);
    });
  }

  testWidgets('a new hourly service sends the entered step', (tester) async {
    final saved = await _saveForm(
      tester,
      null,
      pricing: ServicePricing.hourly,
      step: _enteredBillingStep,
    );

    expect(saved?.pricing, ServicePricing.hourly);
    expect(saved?.billingStepMinutes, _enteredBillingStepMinutes);
  });

  testWidgets('a new hourly service defaults to the default step', (
    tester,
  ) async {
    final saved = await _saveForm(tester, null, pricing: ServicePricing.hourly);

    expect(saved?.billingStepMinutes, newServiceBillingStepMinutes);
  });

  for (final invalid in ['0', '1441', 'abc', '']) {
    testWidgets('the step "$invalid" is rejected', (tester) async {
      final saved = await _saveForm(
        tester,
        null,
        pricing: ServicePricing.hourly,
        step: invalid,
      );

      expect(saved, isNull);
      expect(find.text(_stepError), findsOneWidget);
    });
  }

  testWidgets('a daily service keeps its current step', (tester) async {
    const service = Service(
      id: serviceId,
      name: 'Boarding',
      pricing: ServicePricing.daily,
      billingStepMinutes: _customBillingStepMinutes,
      defaultPrice: _currentPrice,
    );

    final saved = await _saveForm(tester, service);

    expect(find.text(_stepLabel), findsNothing);
    expect(saved?.billingStepMinutes, _customBillingStepMinutes);
  });

  testWidgets('the default price is saved in cents of the server currency', (
    tester,
  ) async {
    final saved = await _saveForm(tester, null);

    expect(saved?.defaultPrice.amountMinor, _enteredPriceMinor);
    expect(saved?.defaultPrice.currency, testCurrency);
  });

  testWidgets('a zero default price is accepted', (tester) async {
    final saved = await _saveForm(tester, null, price: _zeroPrice);

    expect(saved?.defaultPrice.amountMinor, 0);
  });

  for (final invalid in ['', '-1', 'abc', '1,234']) {
    testWidgets('the default price "$invalid" is rejected', (tester) async {
      final saved = await _saveForm(tester, null, price: invalid);

      expect(saved, isNull);
      expect(find.text(_amountError), findsOneWidget);
    });
  }

  for (final pricing in ServicePricing.values) {
    testWidgets('the price unit follows the pricing: ${pricing.name}', (
      tester,
    ) async {
      await _saveForm(tester, null, pricing: pricing, price: '');

      expect(find.text(_priceLabel), findsOneWidget);
      expect(find.text(_priceUnits[pricing]!), findsOneWidget);
    });
  }

  testWidgets('editing shows and keeps the current default price', (
    tester,
  ) async {
    const service = Service(
      id: serviceId,
      name: 'Walk',
      pricing: ServicePricing.unit,
      billingStepMinutes: _customBillingStepMinutes,
      defaultPrice: _currentPrice,
    );

    final saved = await _saveForm(tester, service);

    expect(saved?.defaultPrice, _currentPrice);
  });

  testWidgets('editing starts from the current price text', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showServiceForm(
              context,
              currency: testCurrency,
              service: const Service(
                id: serviceId,
                name: 'Walk',
                pricing: ServicePricing.unit,
                billingStepMinutes: _customBillingStepMinutes,
                defaultPrice: _currentPrice,
              ),
            ),
            child: const Text(_openLabel),
          ),
        ),
      ),
    );
    await tester.tap(find.text(_openLabel));
    await tester.pumpAndSettle();

    expect(find.text(_currentPriceText), findsOneWidget);
  });
}
