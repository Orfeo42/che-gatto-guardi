import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/locale.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('follows the device language', () {
    expect(resolveDeviceLocale(const [Locale('en', 'GB')]), DeviceLocale.en);
    expect(resolveDeviceLocale(const [Locale('it', 'CH')]), DeviceLocale.it);
  });

  test('gives the texts in the device language', () {
    final english = resolveLocalizations(const [Locale('en', 'GB')]);
    final italian = resolveLocalizations(const [Locale('it', 'CH')]);

    expect(english.notificationsSaving, startsWith('Saving'));
    expect(italian.notificationsSaving, startsWith('Salvataggio'));
  });

  test('falls back to Italian for an unsupported language', () {
    expect(resolveDeviceLocale(const [Locale('fr')]), DeviceLocale.it);
  });
}
