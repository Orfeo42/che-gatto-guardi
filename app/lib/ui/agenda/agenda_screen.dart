import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/appointment_repository.dart';
import '../../data/service_repository.dart';
import '../../data/user_repository.dart';
import '../../l10n/app_localizations.dart';
import '../core/calendar.dart';
import '../core/date_picker.dart';
import '../core/date_time_format.dart';
import '../core/failure_message.dart';
import '../core/layout.dart';
import '../core/load_status.dart';
import '../core/page_body.dart';
import 'agenda_filters.dart';
import 'agenda_list_view.dart';
import 'agenda_month_view.dart';
import 'agenda_paths.dart';
import 'agenda_view_model.dart';
import 'appointment_status_label.dart';

const Color _bannerLightColor = Color(0xFFF5DBA6);
const Color _bannerLightText = Color(0xFF3A2A00);
const Color _bannerDarkColor = Color(0xFF5C4300);
const Color _bannerDarkText = Color(0xFFFFE2A8);

class AgendaScreen extends StatefulWidget {
  const AgendaScreen({
    super.key,
    required this.appointments,
    required this.services,
    required this.users,
    required this.changes,
    this.now = DateTime.now,
  });

  final AppointmentRepository appointments;
  final ServiceRepository services;
  final UserRepository users;
  final DateTime Function() now;

  /// Appointments changed outside the app, by a notification button.
  final Stream<String> changes;

  @override
  State<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends State<AgendaScreen> {
  late final AgendaViewModel _viewModel = AgendaViewModel(
    widget.appointments,
    widget.services,
    widget.users,
    now: widget.now,
  );
  late final StreamSubscription<String> _changes;

  @override
  void initState() {
    super.initState();
    unawaited(_viewModel.load());
    _changes = widget.changes.listen((_) => unawaited(_viewModel.refresh()));
  }

  @override
  void dispose() {
    unawaited(_changes.cancel());
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _open(String path) async {
    await context.push(path);
    if (!mounted) {
      return;
    }
    await _viewModel.refresh();
    final failure = _viewModel.reloadFailure;
    if (mounted && failure != null) {
      showFailure(context, failure);
    }
  }

  Future<void> _pickStart() async {
    final picked = await pickDate(context, _viewModel.listFrom);
    if (picked != null) {
      await _viewModel.setListFrom(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton(
        tooltip: l10n.appointmentNew,
        onPressed: () => _open(newAppointmentPath),
        child: const Icon(Icons.add),
      ),
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) => Material(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: contentMaxWidth),
              child: Column(
                children: [
                  _buildControls(context, l10n),
                  Expanded(child: _buildBody(context, l10n)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildControls(BuildContext context, AppLocalizations l10n) {
    final mode = _viewModel.mode;
    return Padding(
      padding: const EdgeInsets.all(pagePadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<AgendaMode>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: AgendaMode.day,
                label: Text(l10n.agendaModeDay),
              ),
              ButtonSegment(
                value: AgendaMode.week,
                label: Text(l10n.agendaModeWeek),
              ),
              ButtonSegment(
                value: AgendaMode.month,
                label: Text(l10n.agendaModeMonth),
              ),
              ButtonSegment(
                value: AgendaMode.list,
                label: Text(l10n.agendaModeList),
              ),
            ],
            selected: {mode},
            onSelectionChanged: (selection) =>
                unawaited(_viewModel.setMode(selection.single)),
          ),
          const SizedBox(height: gap),
          ...switch (mode) {
            AgendaMode.day || AgendaMode.week => [
              _buildPeriodNavigation(context, l10n),
              const SizedBox(height: gap),
              AssigneeField(viewModel: _viewModel),
            ],
            AgendaMode.month => [_buildPeriodNavigation(context, l10n)],
            AgendaMode.list => _buildListControls(context, l10n),
          },
        ],
      ),
    );
  }

  String _periodTitle(String locale) => switch (_viewModel.mode) {
    AgendaMode.day => formatDayHeading(locale, _viewModel.rangeStart),
    AgendaMode.month => formatMonth(locale, _viewModel.rangeStart),
    AgendaMode.week || AgendaMode.list => formatDateRange(
      locale,
      _viewModel.rangeStart,
      addDays(_viewModel.rangeEnd, -1),
    ),
  };

  Widget _buildPeriodNavigation(BuildContext context, AppLocalizations l10n) {
    final locale = Localizations.localeOf(context).toString();
    return Row(
      children: [
        IconButton(
          tooltip: l10n.agendaPrevious,
          onPressed: _viewModel.previous,
          icon: const Icon(Icons.chevron_left),
        ),
        Expanded(
          child: Text(
            _periodTitle(locale),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        IconButton(
          tooltip: l10n.agendaNext,
          onPressed: _viewModel.next,
          icon: const Icon(Icons.chevron_right),
        ),
        TextButton(
          onPressed: _viewModel.goToToday,
          child: Text(l10n.agendaToday),
        ),
        if (_viewModel.mode == AgendaMode.month)
          FiltersIconButton(viewModel: _viewModel),
      ],
    );
  }

  List<Widget> _buildListControls(BuildContext context, AppLocalizations l10n) {
    if (_viewModel.showingPending) {
      return [
        _PendingBanner(
          icon: Icons.arrow_back,
          text: l10n.agendaPendingBack,
          onTap: _viewModel.hidePending,
        ),
        const SizedBox(height: gap),
        Align(
          alignment: Alignment.centerRight,
          child: FiltersButton(viewModel: _viewModel),
        ),
      ];
    }
    final count = _viewModel.pendingCount;
    return [
      _buildListStart(context, l10n),
      if (_viewModel.status == LoadStatus.loaded && count > 0) ...[
        const SizedBox(height: gap),
        _PendingBanner(
          icon: Icons.error_outline,
          text: l10n.agendaPendingBanner(count),
          onTap: _viewModel.showPending,
        ),
      ],
    ];
  }

  Widget _buildListStart(BuildContext context, AppLocalizations l10n) {
    final locale = Localizations.localeOf(context).toString();
    final from = _viewModel.listFrom;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: gap,
      runSpacing: gap,
      children: [
        Wrap(
          spacing: gap,
          children: [
            OutlinedButton.icon(
              onPressed: _pickStart,
              icon: const Icon(Icons.calendar_today),
              label: Text(
                _viewModel.listStartsToday
                    ? l10n.agendaFromToday(formatShortDay(locale, from))
                    : l10n.agendaFromDate(formatDay(locale, from)),
              ),
            ),
            if (!_viewModel.listStartsToday)
              TextButton(
                onPressed: () => _viewModel.setListFrom(null),
                child: Text(l10n.agendaToday),
              ),
          ],
        ),
        FiltersButton(viewModel: _viewModel),
      ],
    );
  }

  Widget _buildBody(BuildContext context, AppLocalizations l10n) {
    return switch (_viewModel.status) {
      LoadStatus.loading => const Center(child: CircularProgressIndicator()),
      LoadStatus.error => LoadErrorView(
        failure: _viewModel.failure,
        onRetry: _viewModel.load,
      ),
      LoadStatus.loaded => _buildLoaded(context, l10n),
    };
  }

  Widget _buildLoaded(BuildContext context, AppLocalizations l10n) {
    return switch (_viewModel.mode) {
      AgendaMode.day || AgendaMode.week => _buildDays(context, l10n),
      AgendaMode.month => AgendaMonthView(
        viewModel: _viewModel,
        onOpen: _openAppointment,
        onCreate: (day) => _open(newAppointmentPathOn(day)),
      ),
      AgendaMode.list => AgendaListView(
        viewModel: _viewModel,
        onOpen: _openAppointment,
      ),
    };
  }

  void _openAppointment(Appointment appointment) =>
      unawaited(_open(appointmentPath(appointment.id)));

  Widget _buildDays(BuildContext context, AppLocalizations l10n) {
    final days = _viewModel.days;
    if (days.isEmpty) {
      return Center(child: Text(l10n.agendaEmpty));
    }
    final locale = Localizations.localeOf(context).toString();
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: pagePadding),
      children: [
        for (final day in days) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: gap),
            child: Text(
              formatDayHeading(locale, day.day),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          for (final appointment in day.appointments)
            _AppointmentTile(
              appointment: appointment,
              serviceName: _viewModel.serviceName(appointment.serviceId),
              userName: _viewModel.userName(appointment.userId),
              onTap: () => _open(appointmentPath(appointment.id)),
            ),
        ],
        const SizedBox(height: fabClearance),
      ],
    );
  }
}

class _PendingBanner extends StatelessWidget {
  const _PendingBanner({
    required this.icon,
    required this.text,
    required this.onTap,
  });

  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foreground = isDark ? _bannerDarkText : _bannerLightText;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      color: isDark ? _bannerDarkColor : _bannerLightColor,
      child: ListTile(
        onTap: onTap,
        textColor: foreground,
        iconColor: foreground,
        leading: Icon(icon),
        title: Text(text),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

class _AppointmentTile extends StatelessWidget {
  const _AppointmentTile({
    required this.appointment,
    required this.serviceName,
    required this.userName,
    required this.onTap,
  });

  final Appointment appointment;
  final String serviceName;
  final String userName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final dogs = [...appointment.dogs]
      ..sort((a, b) => a.stopOrder.compareTo(b.stopOrder));
    return Card(
      child: ListTile(
        onTap: onTap,
        title: Text(
          '${formatTimeRange(locale, appointment.startAt, appointment.endAt)}'
          ' · $serviceName',
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final dog in dogs)
              Text(l10n.appointmentDogLabel(dog.dogName, dog.customerName)),
            Text(userName),
          ],
        ),
        trailing: Chip(label: Text(appointment.status.label(l10n))),
      ),
    );
  }
}
