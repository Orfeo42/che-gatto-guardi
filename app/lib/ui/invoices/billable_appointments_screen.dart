import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api_exception.dart';
import '../../data/customer_repository.dart';
import '../../data/invoice_repository.dart';
import '../../data/session_edits.dart';
import '../../l10n/app_localizations.dart';
import '../core/date_time_format.dart';
import '../core/failure_message.dart';
import '../core/layout.dart';
import '../core/load_status.dart';
import '../core/money.dart';
import '../core/page_body.dart';
import '../core/route_visibility.dart';
import 'billable_appointments_view_model.dart';
import 'invoice_paths.dart';
import 'invoice_step_page.dart';

class BillableAppointmentsScreen extends StatefulWidget {
  const BillableAppointmentsScreen({
    super.key,
    required this.customerId,
    required this.invoices,
    required this.customers,
    required this.edits,
  });

  final String customerId;
  final InvoiceRepository invoices;
  final CustomerRepository customers;
  final SessionEdits edits;

  @override
  State<BillableAppointmentsScreen> createState() =>
      _BillableAppointmentsScreenState();
}

class _BillableAppointmentsScreenState extends State<BillableAppointmentsScreen>
    with RouteVisibility {
  late final BillableAppointmentsViewModel _viewModel =
      BillableAppointmentsViewModel(
        widget.customerId,
        widget.invoices,
        widget.customers,
        edits: widget.edits,
      );
  bool _createdWhileHidden = false;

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

  @override
  void onVisibleAgain() {
    if (!_createdWhileHidden) {
      unawaited(_refresh());
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.go(invoicesPath);
      }
    });
  }

  Future<void> _refresh() async {
    await _viewModel.refresh();
    final failure = _viewModel.reloadFailure;
    if (mounted && failure != null) {
      showFailure(context, failure);
    }
  }

  Future<void> _create() async {
    final invoice = await _viewModel.create();
    if (invoice == null || !mounted) {
      return;
    }
    if (visible) {
      context.go(invoicePath(invoice.id));
      return;
    }
    _createdWhileHidden = true;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final loaded = _viewModel.status == LoadStatus.loaded;
        final hasWork = loaded && _viewModel.appointments.isNotEmpty;
        return InvoiceStepPage(
          title: _viewModel.customerName,
          subtitle: hasWork
              ? l10n.invoiceSelectedCount(
                  _viewModel.selectedCount,
                  _viewModel.appointments.length,
                )
              : '',
          body: _buildBody(context, l10n),
          footer: hasWork ? _buildFooter(context, l10n) : null,
          canLeave: !_viewModel.saving,
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, AppLocalizations l10n) {
    return switch (_viewModel.status) {
      LoadStatus.loading => const Center(child: CircularProgressIndicator()),
      LoadStatus.error => LoadErrorView(
        failure: _viewModel.failure,
        onRetry: _viewModel.load,
      ),
      LoadStatus.loaded =>
        _viewModel.appointments.isEmpty
            ? _buildNothingLeft(context, l10n)
            : ListView(
                padding: const EdgeInsets.only(bottom: gap),
                children: [
                  for (final month in _viewModel.months)
                    ..._buildMonth(context, l10n, month),
                ],
              ),
    };
  }

  Widget _buildNothingLeft(BuildContext context, AppLocalizations l10n) {
    final error = _viewModel.error;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(pagePadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: gap,
          children: [
            if (error != null) _buildError(context, _errorMessage(l10n, error)),
            Text(
              l10n.invoiceCustomerNothingToBill,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildMonth(
    BuildContext context,
    AppLocalizations l10n,
    BillableMonth month,
  ) {
    final locale = Localizations.localeOf(context).toString();
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(pagePadding, gap, pagePadding, 0),
        child: Semantics(
          header: true,
          child: Text(
            formatMonthHeading(locale, month.month, today: DateTime.now()),
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      ),
      for (final appointment in month.appointments) ...[
        _buildAppointment(context, locale, appointment),
        const Divider(height: 1, indent: pagePadding, endIndent: pagePadding),
      ],
    ];
  }

  Widget _buildAppointment(
    BuildContext context,
    String locale,
    BillableAppointment appointment,
  ) {
    final theme = Theme.of(context);
    final id = appointment.appointmentId;
    final day = formatShortDay(
      locale,
      DateTime.parse(appointment.serviceDate),
      today: DateTime.now(),
    );
    return CheckboxListTile(
      key: ValueKey(id),
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: const EdgeInsets.symmetric(horizontal: pagePadding),
      value: _viewModel.isSelected(id),
      onChanged: _viewModel.saving
          ? null
          : (selected) =>
                _viewModel.setSelected(id, selected: selected ?? false),
      title: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: day,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(text: ' · ${appointment.serviceName}'),
          ],
        ),
      ),
      subtitle: Text(appointment.dogNames.join(', ')),
      secondary: Text(
        formatMoney(locale, appointment.amount),
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildError(BuildContext context, String message) {
    return Semantics(
      liveRegion: true,
      child: Text(
        message,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    );
  }

  String _errorMessage(AppLocalizations l10n, ApiException error) {
    if (error.failure == ApiFailure.network) {
      return l10n.invoiceCreateUnconfirmed;
    }
    return error.code?.message(l10n) ?? error.failure.message(l10n);
  }

  Widget _buildFooter(BuildContext context, AppLocalizations l10n) {
    final textTheme = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toString();
    final total = _viewModel.selectedTotal;
    final error = _viewModel.error;
    final mixedCurrencies = total == null && _viewModel.selectedCount > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: pagePadding,
            vertical: gap,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: gap,
            children: [
              if (error != null)
                _buildError(context, _errorMessage(l10n, error)),
              if (mixedCurrencies)
                _buildError(
                  context,
                  ProblemCode.currencyMismatch.message(l10n),
                ),
              Row(
                spacing: gap,
                children: [
                  Expanded(
                    child: MergeSemantics(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (total != null) ...[
                            Text(l10n.invoiceTotal, style: textTheme.bodySmall),
                            Text(
                              formatMoney(locale, total),
                              style: textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  FilledButton(
                    onPressed: _viewModel.canCreate ? _create : null,
                    child: Text(l10n.invoiceCreateDraft),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
