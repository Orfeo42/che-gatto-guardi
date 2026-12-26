import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/api_exception.dart';
import '../../data/appointment_repository.dart';
import '../../data/data_changes.dart';
import '../../data/service_repository.dart';
import '../../data/user_repository.dart';
import '../../l10n/app_localizations.dart';
import '../core/confirm_dialog.dart';
import '../core/date_time_format.dart';
import '../core/failure_message.dart';
import '../core/layout.dart';
import '../core/load_status.dart';
import '../core/money.dart';
import '../core/page_body.dart';
import '../core/price_source_label.dart';
import '../core/reload_on_return.dart';
import 'agenda_paths.dart';
import 'appointment_detail_view_model.dart';
import 'appointment_status_label.dart';

class AppointmentDetailScreen extends StatefulWidget {
  const AppointmentDetailScreen({
    super.key,
    required this.appointmentId,
    required this.appointments,
    required this.services,
    required this.users,
    required this.changes,
    required this.dataChanges,
    required this.pageObserver,
  });

  final String appointmentId;
  final AppointmentRepository appointments;
  final ServiceRepository services;
  final UserRepository users;

  /// Appointments changed outside the app, by a notification button.
  final Stream<String> changes;
  final DataChanges dataChanges;
  final PageObserver pageObserver;

  @override
  State<AppointmentDetailScreen> createState() =>
      _AppointmentDetailScreenState();
}

class _AppointmentDetailScreenState extends State<AppointmentDetailScreen>
    with ReloadOnReturn<AppointmentDetailScreen> {
  late final AppointmentDetailViewModel _viewModel = AppointmentDetailViewModel(
    widget.appointmentId,
    widget.appointments,
    widget.services,
    widget.users,
    dataChanges: widget.dataChanges,
  );
  late final StreamSubscription<String> _changes;
  late final StreamSubscription<DataChange> _writes;

  @override
  void initState() {
    super.initState();
    unawaited(_viewModel.load());
    _changes = widget.changes
        .where((id) => id == widget.appointmentId)
        .listen((_) => unawaited(_viewModel.refresh()));
    // Its own marking already shows the result.
    _writes = widget.dataChanges.stream
        .where((change) => change == DataChange.appointmentSaved)
        .listen((_) => unawaited(_viewModel.refresh()));
  }

  @override
  void dispose() {
    unawaited(_changes.cancel());
    unawaited(_writes.cancel());
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      showFailure(context, error.failure, code: error.code);
    }
  }

  void _edit() =>
      unawaited(context.push<void>(appointmentEditPath(widget.appointmentId)));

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

  Future<void> _cancel() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await confirmAction(
      context,
      message: l10n.appointmentCancelConfirm,
      confirmLabel: l10n.appointmentCancel,
    );
    if (confirmed) {
      await _run(_viewModel.cancel);
    }
  }

  Future<void> _openRoute() async {
    final url = Uri.parse(_viewModel.appointment!.routeUrl);
    final opened = await launchUrl(url, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).appointmentRouteError),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => switch (_viewModel.status) {
        LoadStatus.loading => const Center(child: CircularProgressIndicator()),
        LoadStatus.error => LoadErrorView(
          failure: _viewModel.failure,
          onRetry: _viewModel.load,
        ),
        LoadStatus.loaded => _buildLoaded(context),
      },
    );
  }

  Widget _buildLoaded(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final textTheme = Theme.of(context).textTheme;
    final appointment = _viewModel.appointment!;
    final scheduled = appointment.status == AppointmentStatus.scheduled;
    final started = _viewModel.started;
    return PageBody(
      children: [
        Row(
          children: [
            IconButton(
              tooltip: l10n.back,
              onPressed: context.pop,
              icon: const Icon(Icons.arrow_back),
            ),
            Expanded(
              child: Text(
                _viewModel.serviceName,
                style: textTheme.headlineSmall,
              ),
            ),
            if (scheduled)
              IconButton(
                tooltip: l10n.edit,
                onPressed: _edit,
                icon: const Icon(Icons.edit),
              ),
          ],
        ),
        ListTile(
          leading: const Icon(Icons.schedule),
          title: Text(formatDayHeading(locale, appointment.startAt.toLocal())),
          subtitle: Text(
            formatTimeRange(locale, appointment.startAt, appointment.endAt),
          ),
          trailing: Chip(label: Text(appointment.status.label(l10n))),
        ),
        ListTile(
          leading: const Icon(Icons.person),
          title: Text(_viewModel.userName),
        ),
        const SizedBox(height: gap),
        Text(l10n.appointmentStops, style: textTheme.titleLarge),
        for (final dog in _viewModel.dogs) _buildStop(l10n, locale, dog),
        const SizedBox(height: sectionGap),
        Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            OutlinedButton.icon(
              onPressed: _openRoute,
              icon: const Icon(Icons.map),
              label: Text(l10n.appointmentOpenRoute),
            ),
            if (scheduled) ...[
              FilledButton(
                onPressed: started ? () => _run(_viewModel.done) : null,
                child: Text(l10n.appointmentDone),
              ),
              OutlinedButton(
                onPressed: started ? () => _run(_viewModel.noShow) : null,
                child: Text(l10n.appointmentNoShow),
              ),
              OutlinedButton(
                onPressed: _cancel,
                child: Text(l10n.appointmentCancel),
              ),
            ] else
              FilledButton(
                onPressed: () => _run(_viewModel.reopen),
                child: Text(l10n.appointmentReopen),
              ),
          ],
        ),
        if (scheduled && !started) ...[
          const SizedBox(height: gap),
          Text(l10n.appointmentNotStartedHint),
        ],
      ],
    );
  }

  Widget _buildStop(AppLocalizations l10n, String locale, AppointmentDog dog) {
    final address = dog.address;
    final price = l10n.pricePerUnit(
      dog.pricing.name,
      formatMoney(locale, dog.price),
    );
    return ListTile(
      leading: CircleAvatar(child: Text('${dog.stopOrder}')),
      title: Text(l10n.appointmentDogLabel(dog.dogName, dog.customerName)),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${address.label}: ${address.street}, ${address.city}'),
          Text(
            '${l10n.appointmentPriceLine(price)}'
            ' · ${dog.priceSource.label(l10n)}',
          ),
          if (dog.discount.amountMinor > 0)
            Text(
              l10n.appointmentDiscountLine(formatMoney(locale, dog.discount)),
            ),
        ],
      ),
    );
  }
}
