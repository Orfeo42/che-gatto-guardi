import 'package:che_gatto_guardi/l10n/app_localizations.dart';
import 'package:che_gatto_guardi/ui/core/validators.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _limit = 200;
const _emoji = '\u{1F415}';

void main() {
  late AppLocalizations l10n;

  setUp(() async {
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  test('required counts characters, not UTF-16 units', () {
    expect(validateRequired(l10n, _emoji * _limit, _limit), isNull);
    expect(validateRequired(l10n, _emoji * (_limit + 1), _limit), isNotNull);
  });

  test('optional counts characters, not UTF-16 units', () {
    expect(validateOptional(l10n, _emoji * _limit, _limit), isNull);
    expect(validateOptional(l10n, _emoji * (_limit + 1), _limit), isNotNull);
  });
}
