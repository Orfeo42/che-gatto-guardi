import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api_exception.dart';
import '../../data/service_repository.dart';
import '../../l10n/app_localizations.dart';
import '../core/confirm_dialog.dart';
import '../core/failure_message.dart';
import '../core/layout.dart';
import '../core/load_status.dart';
import '../core/money.dart';
import '../core/page_body.dart';
import 'pricing_info_icon.dart';
import 'service_form_dialog.dart';
import 'service_list_view_model.dart';
import 'service_pricing_label.dart';

class ServiceListScreen extends StatefulWidget {
  const ServiceListScreen({
    super.key,
    required this.repository,
    required this.currency,
  });

  final ServiceRepository repository;
  final String currency;

  @override
  State<ServiceListScreen> createState() => _ServiceListScreenState();
}

class _ServiceListScreenState extends State<ServiceListScreen> {
  late final ServiceListViewModel _viewModel = ServiceListViewModel(
    widget.repository,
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

  Future<void> _save(Service? service) async {
    final input = await showServiceForm(
      context,
      currency: widget.currency,
      service: service,
    );
    if (input == null) {
      return;
    }
    try {
      await _viewModel.save(service, input);
    } on ApiException catch (error) {
      if (mounted) {
        showFailure(context, error.failure, code: error.code);
      }
      return;
    }
    final reloadFailure = _viewModel.reloadFailure;
    if (mounted && reloadFailure != null) {
      showFailure(context, reloadFailure);
    }
  }

  Future<void> _delete(Service service) async {
    final confirmed = await confirmDelete(
      context,
      AppLocalizations.of(context).deleteConfirm(service.name),
    );
    if (!confirmed) {
      return;
    }
    try {
      await _viewModel.delete(service);
    } on ApiException catch (error) {
      if (mounted) {
        showFailure(context, error.failure, code: error.code);
      }
      return;
    }
    final reloadFailure = _viewModel.reloadFailure;
    if (mounted && reloadFailure != null) {
      showFailure(context, reloadFailure);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => switch (_viewModel.status) {
        LoadStatus.loading => const Center(child: CircularProgressIndicator()),
        LoadStatus.error => LoadErrorView(
          failure: _viewModel.failure,
          onRetry: _viewModel.load,
        ),
        LoadStatus.loaded => PageBody(
          children: [
            SectionHeader(
              title: l10n.destinationServices,
              onAdd: () => _save(null),
            ),
            if (_viewModel.services.isEmpty) Text(l10n.servicesEmpty),
            for (final service in _viewModel.services)
              ListTile(
                title: Text(service.name),
                subtitle: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: gap,
                  children: [
                    Text(service.pricing.label(l10n)),
                    PricingInfoIcon(
                      pricing: service.pricing,
                      stepMinutes: service.billingStepMinutes,
                    ),
                    Text(
                      l10n.pricePerUnit(
                        service.pricing.name,
                        formatMoney(locale, service.defaultPrice),
                      ),
                    ),
                  ],
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: l10n.edit,
                      onPressed: () => _save(service),
                      icon: const Icon(Icons.edit),
                    ),
                    IconButton(
                      tooltip: l10n.delete,
                      onPressed: () => _delete(service),
                      icon: const Icon(Icons.delete),
                    ),
                  ],
                ),
              ),
          ],
        ),
      },
    );
  }
}
