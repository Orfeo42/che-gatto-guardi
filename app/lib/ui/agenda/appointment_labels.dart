import 'package:cgg_api/generated/exports.dart';

import '../../l10n/app_localizations.dart';
import '../core/calendar.dart';
import '../core/date_time_format.dart';

String dogsByCustomerLabel(AppLocalizations l10n, Appointment appointment) {
  final dogs = [...appointment.dogs]
    ..sort((a, b) => a.stopOrder.compareTo(b.stopOrder));
  final names = <String, List<String>>{};
  final customers = <String, String>{};
  for (final dog in dogs) {
    names.putIfAbsent(dog.customerId, () => []).add(dog.dogName);
    customers[dog.customerId] = dog.customerName;
  }
  return [
    for (final entry in names.entries)
      l10n.appointmentDogLabel(entry.value.join(', '), customers[entry.key]!),
  ].join(', ');
}

bool spansDays(Appointment appointment) {
  final lastInstant = appointment.endAt.toLocal().subtract(
    const Duration(microseconds: 1),
  );
  return dayStart(appointment.startAt.toLocal()) != dayStart(lastInstant);
}

String formatAppointmentPeriod(String locale, Appointment appointment) {
  final startAt = appointment.startAt;
  final endAt = appointment.endAt;
  if (!spansDays(appointment)) {
    return formatTimeRange(locale, startAt, endAt);
  }
  return '${formatShortDay(locale, startAt)} ${formatTime(locale, startAt)}'
      '$rangeSeparator'
      '${formatShortDay(locale, endAt)} ${formatTime(locale, endAt)}';
}
