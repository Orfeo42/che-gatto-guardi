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
import '../core/reload_on_return.dart';
import 'agenda_paths.dart';
import 'agenda_view_model.dart';
import 'appointment_status_label.dart';

class AgendaScreen extends StatefulWidget {
  const AgendaScreen({
    super.key,
    required this.appointments,
    required this.services,
    required this.users,
    required this.changes,
    required this.pageObserver,
  });

  final AppointmentRepository appointments;
  final ServiceRepository services;
  final UserRepository users;

  /// Appointments changed outside the app, by a notification button.
  final Stream<String> changes;
  final PageObserver pageObserver;

  @override
  State<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends State<AgendaScreen>
    with ReloadOnReturn<AgendaScreen> {
  late final AgendaViewModel _viewModel = AgendaViewModel(
    widget.appointments,
    widget.services,
    widget.users,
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

  void _open(String path) => unawaited(context.push<void>(path));

  @override
  PageObserver get pageObserver => widget.pageObserver;

  @override
  Future<void> reloadOnReturn() async {
    await _viewModel.refresh();
    final failure = _viewModel.reloadFailure;
    if (mounted && failure != null) {
      showFailure(context, failure);
    }
  }

  Future<void> _pickDate(DateTime? initial, bool isFrom) async {
    final picked = await pickDate(context, initial ?? DateTime.now());
    if (picked == null) {
      return;
    }
    await _viewModel.setListRange(
      isFrom ? picked : _viewModel.listFrom,
      isFrom ? _viewModel.listTo : picked,
    );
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
    final locale = Localizations.localeOf(context).toString();
    final mode = _viewModel.mode;
    return Padding(
      padding: const EdgeInsets.all(pagePadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SegmentedButton<AgendaMode>(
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
                value: AgendaMode.list,
                label: Text(l10n.agendaModeList),
              ),
            ],
            selected: {mode},
            onSelectionChanged: (selection) =>
                unawaited(_viewModel.setMode(selection.single)),
          ),
          const SizedBox(height: gap),
          if (mode == AgendaMode.list)
            _buildListFilters(context, l10n, locale)
          else
            Row(
              children: [
                IconButton(
                  tooltip: l10n.agendaPrevious,
                  onPressed: _viewModel.previous,
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    mode == AgendaMode.day
                        ? formatDayHeading(locale, _viewModel.rangeStart)
                        : formatDateRange(
                            locale,
                            _viewModel.rangeStart,
                            addDays(_viewModel.rangeEnd, -1),
                          ),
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
                  onPressed: _viewModel.today,
                  child: Text(l10n.agendaToday),
                ),
              ],
            ),
          const SizedBox(height: gap),
          DropdownButtonFormField<String?>(
            initialValue: _viewModel.userId,
            isExpanded: true,
            decoration: InputDecoration(labelText: l10n.agendaAssignee),
            items: [
              DropdownMenuItem(value: null, child: Text(l10n.agendaAllUsers)),
              for (final user in _viewModel.users)
                DropdownMenuItem(value: user.id, child: Text(user.name)),
            ],
            onChanged: (value) => unawaited(_viewModel.setUser(value)),
          ),
        ],
      ),
    );
  }

  Widget _buildListFilters(
    BuildContext context,
    AppLocalizations l10n,
    String locale,
  ) {
    final from = _viewModel.listFrom;
    final to = _viewModel.listTo;
    return Wrap(
      spacing: gap,
      runSpacing: gap,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        DropdownMenu<AgendaStatusFilter>(
          initialSelection: _viewModel.statusFilter,
          label: Text(l10n.agendaStatus),
          dropdownMenuEntries: [
            for (final filter in AgendaStatusFilter.values)
              DropdownMenuEntry(
                value: filter,
                label: _filterLabel(l10n, filter),
              ),
          ],
          onSelected: (filter) {
            if (filter != null) {
              unawaited(_viewModel.setStatusFilter(filter));
            }
          },
        ),
        OutlinedButton.icon(
          onPressed: () => _pickDate(from, true),
          icon: const Icon(Icons.calendar_today),
          label: Text(
            from == null
                ? l10n.agendaRangeFrom
                : '${l10n.agendaRangeFrom}: ${formatDay(locale, from)}',
          ),
        ),
        OutlinedButton.icon(
          onPressed: () => _pickDate(to, false),
          icon: const Icon(Icons.calendar_today),
          label: Text(
            to == null
                ? l10n.agendaRangeTo
                : '${l10n.agendaRangeTo}: ${formatDay(locale, to)}',
          ),
        ),
        if (from != null || to != null)
          TextButton(
            onPressed: () => _viewModel.setListRange(null, null),
            child: Text(l10n.agendaRangeClear),
          ),
      ],
    );
  }

  String _filterLabel(AppLocalizations l10n, AgendaStatusFilter filter) =>
      switch (filter) {
        AgendaStatusFilter.toMark => l10n.agendaFilterToMark,
        AgendaStatusFilter.scheduled => AppointmentStatus.scheduled.label(l10n),
        AgendaStatusFilter.done => AppointmentStatus.done.label(l10n),
        AgendaStatusFilter.cancelled => AppointmentStatus.cancelled.label(l10n),
        AgendaStatusFilter.noShow => AppointmentStatus.noShow.label(l10n),
        AgendaStatusFilter.all => l10n.agendaFilterAll,
      };

  Widget _buildBody(BuildContext context, AppLocalizations l10n) {
    return switch (_viewModel.status) {
      LoadStatus.loading => const Center(child: CircularProgressIndicator()),
      LoadStatus.error => LoadErrorView(
        failure: _viewModel.failure,
        onRetry: _viewModel.load,
      ),
      LoadStatus.loaded => _buildDays(context, l10n),
    };
  }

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
