import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/customer_repository.dart';
import '../../l10n/app_localizations.dart';
import '../core/layout.dart';
import '../core/limits.dart';
import '../core/load_status.dart';
import '../core/page_body.dart';
import 'customer_picker_view_model.dart';

Future<Customer?> showCustomerPicker(
  BuildContext context, {
  required CustomerRepository customers,
}) {
  return showDialog<Customer>(
    context: context,
    builder: (context) => _CustomerPickerDialog(customers: customers),
  );
}

class _CustomerPickerDialog extends StatefulWidget {
  const _CustomerPickerDialog({required this.customers});

  final CustomerRepository customers;

  @override
  State<_CustomerPickerDialog> createState() => _CustomerPickerDialogState();
}

class _CustomerPickerDialogState extends State<_CustomerPickerDialog> {
  late final CustomerPickerViewModel _viewModel = CustomerPickerViewModel(
    widget.customers,
  );
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    unawaited(_viewModel.search(''));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _viewModel.dispose();
    super.dispose();
  }

  void _search(String text) {
    _debounce?.cancel();
    _debounce = Timer(
      searchDebounce,
      () => unawaited(_viewModel.search(text.trim())),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.invoiceChooseCustomer),
      content: SizedBox(
        width: contentMaxWidth,
        height: pickerHeight,
        child: Column(
          children: [
            TextField(
              onChanged: _search,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: l10n.customersSearch,
              ),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: _viewModel,
                builder: (context, _) => switch (_viewModel.status) {
                  LoadStatus.loading => const Center(
                    child: CircularProgressIndicator(),
                  ),
                  LoadStatus.error => LoadErrorView(
                    failure: _viewModel.failure,
                    onRetry: () => _viewModel.search(''),
                  ),
                  LoadStatus.loaded =>
                    _viewModel.customers.isEmpty
                        ? Center(child: Text(l10n.customersEmpty))
                        : ListView(
                            children: [
                              for (final customer in _viewModel.customers)
                                ListTile(
                                  title: Text(customer.name),
                                  onTap: () => Navigator.pop(context, customer),
                                ),
                            ],
                          ),
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
      ],
    );
  }
}
