import '../core/date_time_format.dart';
import '../core/money.dart';

String formatInvoicePeriod(String locale, String from, String to) =>
    '${formatDisplayDate(locale, from)}$rangeSeparator'
    '${formatDisplayDate(locale, to)}';
