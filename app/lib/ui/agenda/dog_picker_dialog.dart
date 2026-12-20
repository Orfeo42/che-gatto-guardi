import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/customer_repository.dart';
import '../../data/dog_repository.dart';
import '../../l10n/app_localizations.dart';
import '../core/layout.dart';
import '../core/limits.dart';
import '../core/load_status.dart';
import '../core/page_body.dart';
import 'dog_picker_view_model.dart';

typedef PickedDog = ({Customer customer, Dog dog});

Future<PickedDog?> showDogPicker(
  BuildContext context, {
  required CustomerRepository customers,
  required DogRepository dogs,
  required Set<String> excludedDogIds,
}) {
  return showDialog<PickedDog>(
    context: context,
    builder: (context) => _DogPickerDialog(
      customers: customers,
      dogs: dogs,
      excludedDogIds: excludedDogIds,
    ),
  );
}

class _DogPickerDialog extends StatefulWidget {
  const _DogPickerDialog({
    required this.customers,
    required this.dogs,
    required this.excludedDogIds,
  });

  final CustomerRepository customers;
  final DogRepository dogs;
  final Set<String> excludedDogIds;

  @override
  State<_DogPickerDialog> createState() => _DogPickerDialogState();
}

class _DogPickerDialogState extends State<_DogPickerDialog> {
  late final DogPickerViewModel _viewModel = DogPickerViewModel(
    widget.customers,
    widget.dogs,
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
      title: Text(l10n.appointmentPickDog),
      content: SizedBox(
        width: contentMaxWidth,
        height: pickerHeight,
        child: ListenableBuilder(
          listenable: _viewModel,
          builder: (context, _) {
            final customer = _viewModel.customer;
            return Column(
              children: [
                if (customer == null)
                  TextField(
                    onChanged: _search,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: l10n.customersSearch,
                    ),
                  )
                else
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: IconButton(
                      tooltip: l10n.back,
                      onPressed: _viewModel.back,
                      icon: const Icon(Icons.arrow_back),
                    ),
                    title: Text(customer.name),
                  ),
                Expanded(child: _buildList(l10n, customer)),
              ],
            );
          },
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

  Widget _buildList(AppLocalizations l10n, Customer? customer) {
    return switch (_viewModel.status) {
      LoadStatus.loading => const Center(child: CircularProgressIndicator()),
      LoadStatus.error => LoadErrorView(
        failure: _viewModel.failure,
        onRetry: () => customer == null
            ? _viewModel.search('')
            : _viewModel.selectCustomer(customer),
      ),
      LoadStatus.loaded when customer == null =>
        _viewModel.customers.isEmpty
            ? Center(child: Text(l10n.customersEmpty))
            : ListView(
                children: [
                  for (final item in _viewModel.customers)
                    ListTile(
                      title: Text(item.name),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => unawaited(_viewModel.selectCustomer(item)),
                    ),
                ],
              ),
      LoadStatus.loaded =>
        _viewModel.dogs.isEmpty
            ? Center(child: Text(l10n.dogsEmpty))
            : ListView(
                children: [
                  for (final dog in _viewModel.dogs)
                    ListTile(
                      title: Text(dog.name),
                      subtitle: widget.excludedDogIds.contains(dog.id)
                          ? Text(l10n.appointmentDogAdded)
                          : null,
                      enabled: !widget.excludedDogIds.contains(dog.id),
                      onTap: () => Navigator.pop(context, (
                        customer: customer!,
                        dog: dog,
                      )),
                    ),
                ],
              ),
    };
  }
}
