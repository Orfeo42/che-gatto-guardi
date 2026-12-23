import 'package:cgg_api/generated/exports.dart';
import 'package:intl/intl.dart';

const int minorUnitsPerMajor = 100;
const int maxFractionDigits = 2;
const int maxIntegerDigits = 13;
const int basisPointsPerUnit = 10000;

final _amountShape = RegExp(r'^(\d+)(?:[.,](\d{1,2}))?$');
final _dateFormat = DateFormat('yyyy-MM-dd');

String formatMoney(String locale, Money money) {
  final format = NumberFormat.simpleCurrency(
    locale: locale,
    name: money.currency,
  );
  return format.format(money.amountMinor / minorUnitsPerMajor);
}

String currencySymbol(String locale, String currency) =>
    NumberFormat.simpleCurrency(locale: locale, name: currency).currencySymbol;

int? parseAmountMinor(String text) {
  final match = _amountShape.firstMatch(text.trim());
  if (match == null) {
    return null;
  }
  final majorText = match.group(1)!;
  if (majorText.length > maxIntegerDigits) {
    return null;
  }
  final major = int.parse(majorText);
  final fraction = (match.group(2) ?? '').padRight(maxFractionDigits, '0');
  return major * minorUnitsPerMajor + int.parse(fraction);
}

String formatAmountInput(String locale, int amountMinor) {
  final separator = NumberFormat.decimalPattern(locale).symbols.DECIMAL_SEP;
  final fraction = (amountMinor % minorUnitsPerMajor).toString().padLeft(
    maxFractionDigits,
    '0',
  );
  return '${amountMinor ~/ minorUnitsPerMajor}$separator$fraction';
}

String formatApiDate(DateTime date) => _dateFormat.format(date);

String formatDisplayDate(String locale, String apiDate) =>
    DateFormat.yMd(locale).format(_dateFormat.parse(apiDate));

String formatPercent(String locale, int basisPoints) =>
    NumberFormat.decimalPercentPattern(
      locale: locale,
      decimalDigits: maxFractionDigits,
    ).format(basisPoints / basisPointsPerUnit);

String formatQuantity(String locale, String quantity) {
  final parsed = double.tryParse(quantity);
  if (parsed == null) {
    return quantity;
  }
  return (NumberFormat.decimalPattern(locale)
        ..minimumFractionDigits = 0
        ..maximumFractionDigits = maxFractionDigits)
      .format(parsed);
}
