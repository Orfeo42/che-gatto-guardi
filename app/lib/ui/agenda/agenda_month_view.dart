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

const double _cellHeight = 48;
const double _numberLineHeight = 24;
const double _dotSize = 6;
const double _dotSpacing = 2;
const double _todayBorderWidth = 2;
const int _maxDots = 3;

class AgendaMonthView extends StatelessWidget {
  const AgendaMonthView({
    super.key,
    required this.viewModel,
    required this.onOpen,
    required this.onCreate,
  });

  final AgendaViewModel viewModel;
  final ValueChanged<Appointment> onOpen;
  final ValueChanged<DateTime> onCreate;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toString();
    final selected = viewModel.date;
    final appointments = viewModel.appointmentsOn(selected);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        pagePadding,
        0,
        pagePadding,
        fabClearance,
      ),
      children: [
        _buildWeekdays(context, locale),
        ..._buildWeeks(),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: gap),
          child: Text(
            formatShortDayHeading(locale, selected),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        if (viewModel.markedCountOn(selected) == 0)
          _buildEmptyDay(context, selected, appointments.isEmpty),
        for (final appointment in appointments)
          _MonthEntry(
            appointment: appointment,
            serviceName: viewModel.serviceName(appointment.serviceId),
            onTap: () => onOpen(appointment),
          ),
      ],
    );
  }

  Widget _buildWeekdays(BuildContext context, String locale) {
    final monday = weekStart(viewModel.date);
    return ExcludeSemantics(
      child: Row(
        children: [
          for (var offset = 0; offset < daysPerWeek; offset++)
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  formatWeekday(locale, addDays(monday, offset)),
                  maxLines: 1,
                  softWrap: false,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _buildWeeks() {
    final days = viewModel.monthDays;
    final cells = <DateTime?>[
      for (var blank = DateTime.monday; blank < days.first.weekday; blank++)
        null,
      ...days,
    ];
    return [
      for (var first = 0; first < cells.length; first += daysPerWeek)
        Row(
          children: [
            for (var index = first; index < first + daysPerWeek; index++)
              Expanded(child: _buildCell(cells.elementAtOrNull(index))),
          ],
        ),
    ];
  }

  Widget _buildCell(DateTime? day) {
    if (day == null) {
      return const SizedBox.shrink();
    }
    return _DayCell(
      day: day,
      count: viewModel.markedCountOn(day),
      isToday: day == viewModel.today,
      isSelected: day == viewModel.date,
      onTap: () => viewModel.selectDay(day),
    );
  }

  Widget _buildEmptyDay(BuildContext context, DateTime day, bool hasNone) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        if (hasNone) ...[Text(l10n.agendaEmpty), const SizedBox(height: gap)],
        OutlinedButton.icon(
          onPressed: () => onCreate(day),
          icon: const Icon(Icons.add),
          label: Text(l10n.agendaCreateHere),
        ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.count,
    required this.isToday,
    required this.isSelected,
    required this.onTap,
  });

  final DateTime day;
  final int count;
  final bool isToday;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final foreground = isSelected ? colors.onPrimary : colors.onSurface;
    final radius = BorderRadius.circular(dialogFieldGap);
    return Semantics(
      container: true,
      button: true,
      selected: isSelected,
      label: [
        formatFullDay(locale, day),
        if (isToday) l10n.agendaToday,
        l10n.agendaDayCount(count),
      ].join(', '),
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          height: max(
            _cellHeight,
            MediaQuery.textScalerOf(context).scale(_numberLineHeight) +
                _dotSize +
                _todayBorderWidth * 2,
          ),
          decoration: BoxDecoration(
            color: isSelected ? colors.primary : null,
            borderRadius: radius,
            border: isToday
                ? Border.all(color: colors.primary, width: _todayBorderWidth)
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${day.day}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: foreground,
                  fontWeight: isToday ? FontWeight.bold : null,
                ),
              ),
              _buildDots(isSelected ? colors.onPrimary : colors.primary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDots(Color color) {
    return SizedBox(
      height: _dotSize,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: _dotSpacing,
        children: [
          for (var dot = 0; dot < min(count, _maxDots); dot++)
            Container(
              width: _dotSize,
              height: _dotSize,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
        ],
      ),
    );
  }
}

class _MonthEntry extends StatelessWidget {
  const _MonthEntry({
    required this.appointment,
    required this.serviceName,
    required this.onTap,
  });

  final Appointment appointment;
  final String serviceName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final status = Chip(label: Text(appointment.status.label(l10n)));
    final stacksStatus = usesLargeText(context);
    final details = Row(
      children: [
        _buildTimes(context),
        const SizedBox(width: dialogFieldGap),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(serviceName, style: textTheme.titleSmall),
              Text(dogsByCustomerLabel(l10n, appointment)),
            ],
          ),
        ),
        if (!stacksStatus) ...[const SizedBox(width: gap), status],
      ],
    );
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(dialogFieldGap),
          child: stacksStatus
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [details, status],
                )
              : details,
        ),
      ),
    );
  }

  Widget _buildTimes(BuildContext context) {
    final locale = Localizations.localeOf(context).toString();
    final textTheme = Theme.of(context).textTheme;
    final showsDates = spansDays(appointment);
    return Column(
      children: [
        for (final time in [appointment.startAt, appointment.endAt]) ...[
          Text(formatTime(locale, time), style: textTheme.titleSmall),
          if (showsDates)
            Text(formatShortDay(locale, time), style: textTheme.bodySmall),
        ],
      ],
    );
  }
}
