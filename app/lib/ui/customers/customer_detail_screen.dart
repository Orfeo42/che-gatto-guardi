import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/address_repository.dart';
import '../../data/api_exception.dart';
import '../../data/customer_repository.dart';
import '../../data/data_changes.dart';
import '../../data/dog_repository.dart';
import '../../l10n/app_localizations.dart';
import '../core/confirm_dialog.dart';
import '../core/failure_message.dart';
import '../core/layout.dart';
import '../core/load_status.dart';
import '../core/page_body.dart';
import '../dogs/dog_form_dialog.dart';
import '../dogs/dog_photo.dart';
import 'address_form_dialog.dart';
import 'customer_detail_view_model.dart';
import 'customer_form_dialog.dart';

enum _AddressAction { edit, makeDefault, delete }

class CustomerDetailScreen extends StatefulWidget {
  const CustomerDetailScreen({
    super.key,
    required this.customerId,
    required this.customers,
    required this.addresses,
    required this.dogs,
    required this.dataChanges,
  });

  final String customerId;
  final CustomerRepository customers;
  final AddressRepository addresses;
  final DogRepository dogs;
  final DataChanges dataChanges;

  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends State<CustomerDetailScreen> {
  late final CustomerDetailViewModel _viewModel = CustomerDetailViewModel(
    widget.customerId,
    widget.customers,
    widget.addresses,
    widget.dogs,
    dataChanges: widget.dataChanges,
  );

  late final StreamSubscription<DataChange> _writes;

  /// Counts the writes, to not load again on return what one already loaded.
  int _written = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_viewModel.load());
    _writes = widget.dataChanges.stream
        .where((change) => change == DataChange.dog)
        .listen((_) {
          _written++;
          unawaited(_reload());
        });
  }

  @override
  void dispose() {
    unawaited(_writes.cancel());
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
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

  Future<void> _edit() async {
    final input = await showCustomerForm(
      context,
      customer: _viewModel.customer,
    );
    if (input != null) {
      await _run(() => _viewModel.updateCustomer(input));
    }
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await confirmDelete(
      context,
      l10n.deleteConfirm(_viewModel.customer!.name),
    );
    if (!confirmed) {
      return;
    }
    await _run(() async {
      await _viewModel.deleteCustomer();
      if (mounted) {
        context.pop();
      }
    });
  }

  Future<void> _saveAddress(CustomerAddress? address) async {
    final input = await showAddressForm(context, address: address);
    if (input != null) {
      await _run(() => _viewModel.saveAddress(address, input));
    }
  }

  Future<void> _addressAction(
    CustomerAddress address,
    _AddressAction action,
  ) async {
    switch (action) {
      case _AddressAction.edit:
        await _saveAddress(address);
      case _AddressAction.makeDefault:
        await _run(() => _viewModel.makeDefault(address));
      case _AddressAction.delete:
        final confirmed = await confirmDelete(
          context,
          AppLocalizations.of(context).deleteConfirm(address.label),
        );
        if (confirmed) {
          await _run(() => _viewModel.deleteAddress(address));
        }
    }
  }

  Future<void> _addDog() async {
    final input = await showDogForm(context);
    if (input == null) {
      return;
    }
    await _run(() async {
      final dog = await _viewModel.createDog(input);
      await _openDog(dog.id);
    });
  }

  Future<void> _openDog(String dogId) async {
    final written = _written;
    await context.push('/customers/${widget.customerId}/dogs/$dogId');
    if (mounted && written == _written) {
      await _reload();
    }
  }

  Future<void> _reload() async {
    await _viewModel.refresh();
    final reloadFailure = _viewModel.reloadFailure;
    if (mounted && reloadFailure != null) {
      showFailure(context, reloadFailure);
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
    final customer = _viewModel.customer!;
    final addresses = _addressesSection(l10n);
    final dogs = _dogsSection(l10n);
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
                customer.name,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            IconButton(
              tooltip: l10n.edit,
              onPressed: _edit,
              icon: const Icon(Icons.edit),
            ),
            IconButton(
              tooltip: l10n.delete,
              onPressed: _delete,
              icon: const Icon(Icons.delete),
            ),
          ],
        ),
        if (customer.phone != null)
          ListTile(
            leading: const Icon(Icons.phone),
            title: Text(customer.phone!),
          ),
        if (customer.email != null)
          ListTile(
            leading: const Icon(Icons.email),
            title: Text(customer.email!),
          ),
        if (customer.notes != null)
          ListTile(
            leading: const Icon(Icons.notes),
            title: Text(customer.notes!),
          ),
        const SizedBox(height: sectionGap),
        if (MediaQuery.sizeOf(context).width >= wideDetailBreakpoint)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: addresses),
              const SizedBox(width: sectionGap),
              Expanded(child: dogs),
            ],
          )
        else ...[
          addresses,
          const SizedBox(height: sectionGap),
          dogs,
        ],
      ],
    );
  }

  Widget _addressesSection(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: l10n.addressesSection,
          onAdd: () => _saveAddress(null),
        ),
        if (_viewModel.addresses.isEmpty) Text(l10n.addressesEmpty),
        for (final address in _viewModel.addresses)
          ListTile(
            title: Row(
              children: [
                Flexible(child: Text(address.label)),
                if (address.isDefault) ...[
                  const SizedBox(width: gap),
                  Chip(label: Text(l10n.defaultAddress)),
                ],
              ],
            ),
            subtitle: Text('${address.street}, ${address.zip} ${address.city}'),
            trailing: PopupMenuButton<_AddressAction>(
              onSelected: (action) => _addressAction(address, action),
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: _AddressAction.edit,
                  child: Text(l10n.edit),
                ),
                if (!address.isDefault)
                  PopupMenuItem(
                    value: _AddressAction.makeDefault,
                    child: Text(l10n.makeDefault),
                  ),
                if (!address.isDefault || _viewModel.addresses.length == 1)
                  PopupMenuItem(
                    value: _AddressAction.delete,
                    child: Text(l10n.delete),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _dogsSection(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: l10n.dogsSection, onAdd: _addDog),
        if (_viewModel.dogs.isEmpty) Text(l10n.dogsEmpty),
        for (final dog in _viewModel.dogs)
          ListTile(
            leading: DogPhoto(url: dog.photoUrl, size: thumbnailSize),
            title: Text(dog.name),
            subtitle: dog.breed == null ? null : Text(dog.breed!),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _openDog(dog.id),
          ),
      ],
    );
  }
}
