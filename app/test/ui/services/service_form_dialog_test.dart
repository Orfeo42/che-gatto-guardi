import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/l10n/app_localizations.dart';
import 'package:che_gatto_guardi/ui/services/service_form_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../fake_repositories.dart';

const _openLabel = 'open';
const _saveLabel = 'Save';
const _customBillingStepMinutes = 30;
const _enteredBillingStep = '20';
const _enteredBillingStepMinutes = 20;
const _stepLabel = 'Billing step (minutes)';
const _stepError = 'Enter a whole number from 1 to 1440';

class _StepVariant {
  const _StepVariant(this.name, this.size, this.locale, this.stepLabel);

  final String name;
  final Size size;
  final Locale locale;
  final String stepLabel;
}

const _phoneSize = Size(390, 1600);
const _desktopSize = Size(1280, 800);
const _stepVariants = [
  _StepVariant(
    'phone italian',
    _phoneSize,
    Locale('it'),
    'Passo di fatturazione (minuti)',
  ),
  _StepVariant('phone english', _phoneSize, Locale('en'), _stepLabel),
  _StepVariant(
    'desktop italian',
    _desktopSize,
    Locale('it'),
    'Passo di fatturazione (minuti)',
  ),
  _StepVariant('desktop english', _desktopSize, Locale('en'), _stepLabel),
];
const _unitLabels = {
  ServiceUnit.visit: 'Visit',
  ServiceUnit.hour: 'Hour',
  ServiceUnit.night: 'Night',
};

Future<ServiceInput?> _saveForm(
  WidgetTester tester,
  Service? service, {
  ServiceUnit? unit,
  String? step,
}) async {
  ServiceInput? saved;
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async =>
              saved = await showServiceForm(context, service: service),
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
  if (unit != null) {
    await tester.tap(find.byType(DropdownButtonFormField<ServiceUnit>));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_unitLabels[unit]!).last);
    await tester.pumpAndSettle();
  }
  if (step != null) {
    await tester.enterText(
      find.widgetWithText(TextFormField, _stepLabel),
      step,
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
      unit: ServiceUnit.hour,
      billingStepMinutes: _customBillingStepMinutes,
    );

    final saved = await _saveForm(tester, service);

    expect(saved?.billingStepMinutes, _customBillingStepMinutes);
  });

  testWidgets('a new service sends the default billing step', (tester) async {
    final saved = await _saveForm(tester, null);

    expect(saved?.billingStepMinutes, newServiceBillingStepMinutes);
  });

  testWidgets('the step field is hidden for a visit service', (tester) async {
    final saved = await _saveForm(tester, null);

    expect(find.text(_stepLabel), findsNothing);
    expect(saved?.unit, ServiceUnit.visit);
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
        unit: ServiceUnit.hour,
        billingStepMinutes: _customBillingStepMinutes,
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: variant.locale,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showServiceForm(context, service: service),
              child: const Text(_openLabel),
            ),
          ),
        ),
      );
      await tester.tap(find.text(_openLabel));
      await tester.pumpAndSettle();

      expect(find.text(variant.stepLabel), findsOneWidget);
      expect(find.text('$_customBillingStepMinutes'), findsOneWidget);
    });
  }

  testWidgets('a new hourly service sends the entered step', (tester) async {
    final saved = await _saveForm(
      tester,
      null,
      unit: ServiceUnit.hour,
      step: _enteredBillingStep,
    );

    expect(saved?.unit, ServiceUnit.hour);
    expect(saved?.billingStepMinutes, _enteredBillingStepMinutes);
  });

  testWidgets('a new hourly service defaults to the default step', (
    tester,
  ) async {
    final saved = await _saveForm(tester, null, unit: ServiceUnit.hour);

    expect(saved?.billingStepMinutes, newServiceBillingStepMinutes);
  });

  for (final invalid in ['0', '1441', 'abc', '']) {
    testWidgets('the step "$invalid" is rejected', (tester) async {
      final saved = await _saveForm(
        tester,
        null,
        unit: ServiceUnit.hour,
        step: invalid,
      );

      expect(saved, isNull);
      expect(find.text(_stepError), findsOneWidget);
    });
  }

  testWidgets('a night service keeps its current step', (tester) async {
    const service = Service(
      id: serviceId,
      name: 'Boarding',
      unit: ServiceUnit.night,
      billingStepMinutes: _customBillingStepMinutes,
    );

    final saved = await _saveForm(tester, service);

    expect(find.text(_stepLabel), findsNothing);
    expect(saved?.billingStepMinutes, _customBillingStepMinutes);
  });
}
