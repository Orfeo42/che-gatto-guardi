import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/l10n/app_localizations.dart';
import 'package:che_gatto_guardi/ui/services/service_form_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../fake_repositories.dart';

const _openLabel = 'open';
const _saveLabel = 'Save';
const _customBillingStepMinutes = 30;

Future<ServiceInput?> _saveForm(WidgetTester tester, Service? service) async {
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
    await tester.enterText(find.byType(TextFormField), 'Sitting');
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
}
