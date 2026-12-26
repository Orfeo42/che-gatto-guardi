import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/l10n/app_localizations.dart';
import 'package:che_gatto_guardi/l10n/app_localizations_en.dart';
import 'package:che_gatto_guardi/l10n/app_localizations_it.dart';
import 'package:che_gatto_guardi/ui/core/failure_message.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final languages = <String, AppLocalizations>{
    'it': AppLocalizationsIt(),
    'en': AppLocalizationsEn(),
  };

  for (final entry in languages.entries) {
    test('every problem code has its own ${entry.key} message', () {
      final messages = {
        for (final code in ProblemCode.values) code.message(entry.value),
      };

      expect(messages, hasLength(ProblemCode.values.length));
      expect(messages.every((message) => message.isNotEmpty), isTrue);
    });

    test('a problem code message differs from the generic failure ones', () {
      final generic = {
        for (final failure in ApiFailure.values) failure.message(entry.value),
      };

      expect(
        ProblemCode.appointmentNotBillable.message(entry.value),
        isNot(isIn(generic)),
      );
    });
  }
}
