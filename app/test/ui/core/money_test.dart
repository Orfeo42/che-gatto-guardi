import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/ui/core/money.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

const _cents = 1250;
const _basisPoints = 1250;
const _largestAmount = '9999999999999.99';
const _largestAmountMinor = 999999999999999;
const _oversizedAmount = '99999999999999999999';
const _tooManyDigits = '10000000000000';
const _millionMinor = 100000000;
const _separators = {'it': ',', 'en': '.'};

void main() {
  setUpAll(() => initializeDateFormatting());

  group('parseAmountMinor', () {
    final cases = {
      '12': 1200,
      '12.5': _cents,
      '12,50': _cents,
      '0.05': 5,
      ' 7 ': 700,
    };
    for (final entry in cases.entries) {
      test('"${entry.key}" is ${entry.value}', () {
        expect(parseAmountMinor(entry.key), entry.value);
      });
    }

    for (final text in ['', 'abc', '-1', '1.234', '1.', '.5', '1,2,3']) {
      test('"$text" is rejected', () {
        expect(parseAmountMinor(text), isNull);
      });
    }
  });

  test('amount beyond the digit cap is rejected, not thrown', () {
    expect(parseAmountMinor(_oversizedAmount), isNull);
    expect(parseAmountMinor(_tooManyDigits), isNull);
  });

  test('largest accepted amount parses exactly', () {
    expect(parseAmountMinor(_largestAmount), _largestAmountMinor);
  });

  for (final entry in _separators.entries) {
    group('formatAmountInput in ${entry.key}', () {
      for (final amount in [0, 5, _cents, _millionMinor, _largestAmountMinor]) {
        test('$amount parses back', () {
          final text = formatAmountInput(entry.key, amount);

          expect(parseAmountMinor(text), amount);
        });
      }

      test('has two decimals and no grouping', () {
        expect(
          formatAmountInput(entry.key, _millionMinor),
          '1000000${entry.value}00',
        );
        expect(
          formatAmountInput(entry.key, _largestAmountMinor),
          _largestAmount.replaceFirst('.', entry.value),
        );
      });
    });
  }

  test('formatMoney uses the locale', () {
    const money = Money(amountMinor: _cents, currency: 'EUR');

    expect(formatMoney('en', money), contains('12.50'));
    expect(formatMoney('it', money), contains('12,50'));
  });

  test('dates round trip between API and display', () {
    expect(formatApiDate(DateTime(2026, 1, 5)), '2026-01-05');
    expect(formatDisplayDate('en', '2026-01-05'), '1/5/2026');
    expect(formatDisplayDate('it', '2026-01-05'), '05/01/2026');
  });

  test('formatPercent shows basis points as a percentage', () {
    expect(formatPercent('en', _basisPoints), '12.50%');
    expect(formatPercent('it', _basisPoints), '12,50%');
    expect(formatPercent('en', 0), '0.00%');
  });
}
