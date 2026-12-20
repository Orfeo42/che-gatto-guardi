import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/api_exception.dart';
import '../../data/appointment_repository.dart';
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
  });

  final String appointmentId;
  final AppointmentRepository appointments;
  final ServiceRepository services;
  final UserRepository users;

  @override
  State<AppointmentDetailScreen> createState() =>
      _AppointmentDetailScreenState();
}

class _AppointmentDetailScreenState extends State<AppointmentDetailScreen> {
  late final AppointmentDetailViewModel _viewModel = AppointmentDetailViewModel(
    widget.appointmentId,
    widget.appointments,
    widget.services,
    widget.users,
  );

  @override
  void initState() {
    super.initState();
    unawaited(_viewModel.load());
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _run(
    Future<void> Function() action, {
    String? conflictMessage,
  }) async {
    try {
      await action();
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      if (error.failure == ApiFailure.conflict && conflictMessage != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(conflictMessage)));
      } else {
        showFailure(context, error.failure);
      }
    }
  }

  Future<void> _edit() async {
    await context.push(appointmentEditPath(widget.appointmentId));
    if (!mounted) {
      return;
    }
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
                onPressed: started
                    ? () => _run(
                        _viewModel.done,
                        conflictMessage: l10n.appointmentNotStarted,
                      )
                    : null,
                child: Text(l10n.appointmentDone),
              ),
              OutlinedButton(
                onPressed: started
                    ? () => _run(
                        _viewModel.noShow,
                        conflictMessage: l10n.appointmentNotStarted,
                      )
                    : null,
                child: Text(l10n.appointmentNoShow),
              ),
              OutlinedButton(
                onPressed: _cancel,
                child: Text(l10n.appointmentCancel),
              ),
            ] else
              FilledButton(
                onPressed: () => _run(
                  _viewModel.reopen,
                  conflictMessage: l10n.appointmentInvoiced,
                ),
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
    final override = dog.priceOverride;
    return ListTile(
      leading: CircleAvatar(child: Text('${dog.stopOrder}')),
      title: Text(l10n.appointmentDogLabel(dog.dogName, dog.customerName)),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${address.label}: ${address.street}, ${address.city}'),
          if (override != null)
            Text(
              l10n.appointmentPriceOverrideLine(
                formatMoney(
                  locale,
                  Money(
                    amountMinor: override.amountMinor,
                    currency: override.currency,
                  ),
                ),
              ),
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
