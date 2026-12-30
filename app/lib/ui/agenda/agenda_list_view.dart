import 'dart:math';

import 'package:cgg_api/generated/exports.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../core/calendar.dart';
import '../core/date_time_format.dart';
import '../core/layout.dart';
import 'agenda_view_model.dart';
import 'appointment_labels.dart';
import 'appointment_status_label.dart';

const double _dayColumnWidth = 48;
const double _dayNumberSize = 40;

class AgendaListView extends StatelessWidget {
  const AgendaListView({
    super.key,
    required this.viewModel,
    required this.onOpen,
  });

  final AgendaViewModel viewModel;
  final ValueChanged<Appointment> onOpen;

  @override
  Widget build(BuildContext context) {
    final days = viewModel.days;
    if (days.isEmpty) {
      return Center(child: Text(AppLocalizations.of(context).agendaEmpty));
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        pagePadding,
        0,
        pagePadding,
        fabClearance,
      ),
      itemCount: days.length,
      itemBuilder: (context, index) => _buildDay(
        context,
        days[index],
        index == 0 ? viewModel.today : days[index - 1].day,
      ),
    );
  }

  Widget _buildDay(BuildContext context, AgendaDay day, DateTime previous) {
    final locale = Localizations.localeOf(context).toString();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (monthStart(day.day) != monthStart(previous))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: gap),
            child: Text(
              formatMonth(locale, day.day),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DayBadge(day: day.day, isToday: day.day == viewModel.today),
            const SizedBox(width: gap),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final appointment in day.appointments)
                    _ListEntry(
                      appointment: appointment,
                      serviceName: viewModel.serviceName(appointment.serviceId),
                      userName: viewModel.hasSeveralUsers
                          ? viewModel.userName(appointment.userId)
                          : null,
                      onTap: () => onOpen(appointment),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: gap),
      ],
    );
  }
}

class _DayBadge extends StatelessWidget {
  const _DayBadge({required this.day, required this.isToday});

  final DateTime day;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final theme = Theme.of(context);
    final date = formatFullDay(locale, day);
    final numberSize = MediaQuery.textScalerOf(context).scale(_dayNumberSize);
    return Semantics(
      container: true,
      header: true,
      label: isToday ? '${l10n.agendaToday}, $date' : date,
      excludeSemantics: true,
      child: SizedBox(
        width: max(_dayColumnWidth, numberSize),
        child: Column(
          children: [
            Text(formatWeekday(locale, day), style: theme.textTheme.bodySmall),
            Container(
              width: numberSize,
              height: numberSize,
              alignment: Alignment.center,
              decoration: isToday
                  ? BoxDecoration(
                      color: theme.colorScheme.primary,
                      shape: BoxShape.circle,
                    )
                  : null,
              child: Text(
                '${day.day}',
                style: theme.textTheme.titleLarge?.copyWith(
                  color: isToday ? theme.colorScheme.onPrimary : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ListEntry extends StatelessWidget {
  const _ListEntry({
    required this.appointment,
    required this.serviceName,
    required this.userName,
    required this.onTap,
  });

  final Appointment appointment;
  final String serviceName;
  final String? userName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final textTheme = Theme.of(context).textTheme;
    final userName = this.userName;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(dialogFieldGap),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: formatAppointmentPeriod(locale, appointment),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    TextSpan(text: ' · $serviceName'),
                  ],
                ),
                style: textTheme.bodyLarge,
              ),
              Text(
                dogsByCustomerLabel(l10n, appointment),
                style: textTheme.bodyMedium,
              ),
              if (userName != null) Text(userName, style: textTheme.bodySmall),
              if (appointment.status != AppointmentStatus.scheduled)
                Text(
                  appointment.status.label(l10n),
                  style: textTheme.labelLarge,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
