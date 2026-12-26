import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/address_repository.dart';
import '../../data/api_exception.dart';
import '../../data/appointment_repository.dart';
import '../../data/customer_repository.dart';
import '../../data/dog_repository.dart';
import '../../data/service_repository.dart';
import '../../data/user_repository.dart';
import '../../l10n/app_localizations.dart';
import '../core/amount_field.dart';
import '../core/failure_message.dart';
import '../core/layout.dart';
import '../core/limits.dart';
import '../core/load_status.dart';
import '../core/money.dart';
import '../core/page_body.dart';
import '../core/price_source_label.dart';
import '../core/date_picker.dart';
import '../core/date_time_format.dart';
import '../customers/address_form_dialog.dart';
import 'appointment_editor_view_model.dart';
import 'dog_picker_dialog.dart';

const int _defaultStartHour = 9;
const String _newAddressKey = 'new-address';
const String _chosenAddressKey = 'chosen-address';

class AppointmentEditorScreen extends StatefulWidget {
  const AppointmentEditorScreen({
    super.key,
    required this.appointmentId,
    required this.appointments,
    required this.services,
    required this.users,
    required this.addresses,
    required this.customers,
    required this.dogs,
    required this.currency,
    this.initialDate,
  });

  final String? appointmentId;
  final DateTime? initialDate;
  final AppointmentRepository appointments;
  final ServiceRepository services;
  final UserRepository users;
  final AddressRepository addresses;
  final CustomerRepository customers;
  final DogRepository dogs;
  final String currency;

  @override
  State<AppointmentEditorScreen> createState() =>
      _AppointmentEditorScreenState();
}

class _AppointmentEditorScreenState extends State<AppointmentEditorScreen> {
  late final AppointmentEditorViewModel _viewModel;
  bool _viewModelCreated = false;
  final _formKey = GlobalKey<FormState>();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_viewModelCreated) {
      return;
    }
    _viewModelCreated = true;
    _viewModel = AppointmentEditorViewModel(
      widget.appointmentId,
      widget.appointments,
      widget.services,
      widget.users,
      widget.addresses,
      currency: widget.currency,
      locale: Localizations.localeOf(context).toString(),
      today: widget.initialDate,
    );
    unawaited(_viewModel.load());
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } on ApiException catch (error) {
      if (mounted) {
        showFailure(context, error.failure, code: error.code);
      }
    }
  }

  Future<void> _pickDate(
    DateTime initial,
    void Function(DateTime) apply,
  ) async {
    final picked = await pickDate(context, initial);
    if (picked != null) {
      apply(picked);
    }
  }

  Future<void> _pickTime(
    Duration? initial,
    void Function(Duration) apply,
  ) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _timeOfDay(
        initial ?? const Duration(hours: _defaultStartHour),
      ),
    );
    if (picked != null) {
      apply(Duration(hours: picked.hour, minutes: picked.minute));
    }
  }

  Future<void> _addDog() async {
    final picked = await showDogPicker(
      context,
      customers: widget.customers,
      dogs: widget.dogs,
      excludedDogIds: {for (final dog in _viewModel.dogs) dog.dogId},
    );
    if (picked != null) {
      await _guard(() => _viewModel.addDog(picked.customer, picked.dog));
    }
  }

  Future<void> _chooseAddress(int index, String key) async {
    if (key == _chosenAddressKey) {
      return;
    }
    if (key != _newAddressKey) {
      _viewModel.selectAddress(index, key);
      return;
    }
    final input = await showAddressForm(context, askDefault: false);
    if (input != null) {
      _viewModel.setNewAddress(
        index,
        AppointmentDogInputNewAddress(
          label: input.label,
          street: input.street,
          city: input.city,
          zip: input.zip,
          notes: input.notes,
        ),
      );
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    await _guard(() async {
      final saved = await _viewModel.submit();
      if (saved && mounted) {
        context.pop();
      }
    });
  }

  TimeOfDay _timeOfDay(Duration time) => TimeOfDay(
    hour: time.inHours,
    minute: time.inMinutes.remainder(Duration.minutesPerHour),
  );

  String _errorText(AppLocalizations l10n, EditorError error) =>
      switch (error) {
        EditorError.startRequired ||
        EditorError.endRequired ||
        EditorError.serviceRequired ||
        EditorError.assigneeRequired => l10n.errorRequired,
        EditorError.endNotAfterStart => l10n.errorEndBeforeStart,
        EditorError.noDogs => l10n.errorNoDogs,
        EditorError.addressRequired => l10n.errorAddressRequired,
        EditorError.invalidAmount => l10n.errorAmount,
      };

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
        LoadStatus.loaded => _buildForm(context),
      },
    );
  }

  Widget _buildForm(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final start = _viewModel.start;
    final end = _viewModel.end;
    final error = _viewModel.error;
    final noServices = _viewModel.services.isEmpty;
    return PageBody(
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                      _viewModel.isEditing
                          ? l10n.appointmentEdit
                          : l10n.appointmentNew,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: gap),
              Row(
                children: [
                  Expanded(
                    child: _readOnlyField(
                      label: l10n.appointmentStartDate,
                      text: formatDay(locale, _viewModel.date),
                      icon: Icons.calendar_today,
                      onTap: () =>
                          _pickDate(_viewModel.date, _viewModel.setDate),
                    ),
                  ),
                  const SizedBox(width: gap),
                  Expanded(
                    child: _readOnlyField(
                      label: l10n.appointmentStart,
                      text: start == null
                          ? ''
                          : _timeOfDay(start).format(context),
                      icon: Icons.schedule,
                      onTap: () => _pickTime(start, _viewModel.setStart),
                      required: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: dialogFieldGap),
              Row(
                children: [
                  Expanded(
                    child: _readOnlyField(
                      label: l10n.appointmentEndDate,
                      text: formatDay(locale, _viewModel.endDate),
                      icon: Icons.calendar_today,
                      onTap: () =>
                          _pickDate(_viewModel.endDate, _viewModel.setEndDate),
                    ),
                  ),
                  const SizedBox(width: gap),
                  Expanded(
                    child: _readOnlyField(
                      label: l10n.appointmentEnd,
                      text: end == null ? '' : _timeOfDay(end).format(context),
                      icon: Icons.schedule,
                      onTap: () => _pickTime(end, _viewModel.setEnd),
                      required: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: dialogFieldGap),
              if (noServices)
                Text(l10n.priceNoServices)
              else
                DropdownButtonFormField<String>(
                  initialValue: _viewModel.serviceId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: l10n.appointmentService,
                  ),
                  items: [
                    for (final service in _viewModel.services)
                      DropdownMenuItem(
                        value: service.id,
                        child: Text(service.name),
                      ),
                  ],
                  onChanged: _viewModel.setService,
                  validator: (value) =>
                      value == null ? l10n.errorRequired : null,
                ),
              const SizedBox(height: dialogFieldGap),
              DropdownButtonFormField<String>(
                initialValue: _viewModel.userId,
                isExpanded: true,
                decoration: InputDecoration(labelText: l10n.agendaAssignee),
                items: [
                  for (final user in _viewModel.users)
                    DropdownMenuItem(value: user.id, child: Text(user.name)),
                ],
                onChanged: _viewModel.setUser,
                validator: (value) => value == null ? l10n.errorRequired : null,
              ),
              const SizedBox(height: sectionGap),
              SectionHeader(title: l10n.dogsSection, onAdd: _addDog),
              ReorderableListView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                onReorderItem: _viewModel.moveDog,
                children: [
                  for (var index = 0; index < _viewModel.dogs.length; index++)
                    _buildDogRow(l10n, locale, index),
                ],
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: gap),
                  child: Text(
                    _errorText(l10n, error),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: sectionGap),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: noServices || _viewModel.saving ? null : _save,
                  child: Text(l10n.save),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _readOnlyField({
    required String label,
    required String text,
    required IconData icon,
    required VoidCallback onTap,
    bool required = false,
  }) {
    final l10n = AppLocalizations.of(context);
    return TextFormField(
      key: ValueKey('$label-$text'),
      initialValue: text,
      readOnly: true,
      decoration: InputDecoration(labelText: label, suffixIcon: Icon(icon)),
      onTap: onTap,
      validator: required
          ? (value) => (value ?? '').isEmpty ? l10n.errorRequired : null
          : null,
    );
  }

  ({String? hint, String? unit, String helper}) _priceTexts(
    AppLocalizations l10n,
    String locale,
    EditorDog dog,
  ) {
    final quoted = _viewModel.quotedPrice(dog.dogId);
    final pricing = _viewModel.unitPricing(dog);
    return (
      hint: quoted == null
          ? null
          : formatAmountInput(locale, quoted.price.amountMinor),
      unit: pricing == null
          ? null
          : l10n.pricePerUnit(
              pricing.name,
              currencySymbol(locale, widget.currency),
            ),
      helper: switch (quoted) {
        _ when _viewModel.serviceId == null =>
          l10n.appointmentChooseServiceHelper,
        null => l10n.appointmentPriceLookupHelper,
        _ when dog.priceOverrideText.trim().isNotEmpty =>
          l10n.appointmentPriceInsteadHelper(
            l10n.pricePerUnit(
              quoted.pricing.name,
              formatMoney(locale, quoted.price),
            ),
          ),
        _ when _viewModel.hasSavedPrice(dog.dogId) =>
          l10n.appointmentSavedPriceHelper(quoted.priceSource.label(l10n)),
        _ => quoted.priceSource.label(l10n),
      },
    );
  }

  Widget _buildDogRow(AppLocalizations l10n, String locale, int index) {
    final dog = _viewModel.dogs[index];
    final newAddress = dog.newAddress;
    final selected = newAddress != null ? _chosenAddressKey : dog.addressId;
    final symbol = currencySymbol(locale, widget.currency);
    final priceTexts = _priceTexts(l10n, locale, dog);
    return Card(
      key: ValueKey(dog.dogId),
      child: Padding(
        padding: const EdgeInsets.all(gap),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ReorderableDragStartListener(
                  index: index,
                  child: Tooltip(
                    message: l10n.appointmentReorderDog,
                    child: const Icon(Icons.drag_handle),
                  ),
                ),
                const SizedBox(width: gap),
                Expanded(
                  child: Text(
                    l10n.appointmentDogLabel(dog.dogName, dog.customerName),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: l10n.appointmentRemoveDog,
                  onPressed: () => _viewModel.removeDog(index),
                  icon: const Icon(Icons.delete),
                ),
              ],
            ),
            InputDecorator(
              decoration: InputDecoration(labelText: l10n.appointmentAddress),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  isExpanded: true,
                  isDense: true,
                  value: selected,
                  items: [
                    for (final address in dog.addresses)
                      DropdownMenuItem(
                        value: address.id,
                        child: Text(
                          '${address.label}: ${address.street}, ${address.city}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    if (newAddress != null)
                      DropdownMenuItem(
                        value: _chosenAddressKey,
                        child: Text(
                          l10n.appointmentNewAddressChosen(newAddress.label),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    DropdownMenuItem(
                      value: _newAddressKey,
                      child: Text(l10n.addressNew),
                    ),
                  ],
                  onChanged: (key) => _chooseAddress(index, key!),
                ),
              ),
            ),
            const SizedBox(height: dialogFieldGap),
            LayoutBuilder(
              builder: (context, constraints) {
                final price = AmountField(
                  key: ValueKey(
                    'price-${dog.dogId}-${dog.priceOverrideRevision}',
                  ),
                  initialValue: dog.priceOverrideText,
                  label: l10n.appointmentPriceField,
                  unit: priceTexts.unit,
                  hint: priceTexts.hint,
                  helper: priceTexts.helper,
                  onChanged: (text) =>
                      _viewModel.setPriceOverrideText(index, text),
                );
                final discount = AmountField(
                  initialValue: dog.discountText,
                  label: l10n.appointmentDiscountField,
                  unit: symbol,
                  onChanged: (text) => _viewModel.setDiscountText(index, text),
                );
                if (constraints.maxWidth < amountRowBreakpoint) {
                  return Column(
                    children: [
                      price,
                      const SizedBox(height: dialogFieldGap),
                      discount,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: price),
                    const SizedBox(width: gap),
                    Expanded(child: discount),
                  ],
                );
              },
            ),
            _DogTotal(
              dog: dog,
              preview: _viewModel.preview(dog.dogId),
              discount: _viewModel.previewDiscount(dog.dogId),
              awaiting: _viewModel.awaitingPreview,
              endBeforeStart: _viewModel.endBeforeStart,
            ),
          ],
        ),
      ),
    );
  }
}

class _DogTotal extends StatelessWidget {
  const _DogTotal({
    required this.dog,
    required this.preview,
    required this.discount,
    required this.awaiting,
    required this.endBeforeStart,
  });

  final EditorDog dog;
  final AppointmentPreviewDog? preview;
  final Money? discount;
  final bool awaiting;
  final bool endBeforeStart;

  ({String calculation, String total, bool isError}) _lines(
    AppLocalizations l10n,
    String locale,
  ) {
    if (dog.hasInvalidAmount) {
      return (calculation: '', total: '', isError: false);
    }
    if (endBeforeStart) {
      return (calculation: '', total: l10n.errorEndBeforeStart, isError: true);
    }
    final applied = preview?.applied;
    final billing = preview?.billing;
    if (applied == null || billing == null) {
      return (
        calculation: '',
        total: awaiting
            ? l10n.appointmentTotalLoading
            : l10n.appointmentTotalPending,
        isError: false,
      );
    }
    final quantity = l10n.invoiceRowQuantity(
      formatQuantity(locale, billing.qty.value),
      applied.pricing.name,
      formatMoney(locale, applied.price),
    );
    final subtracted = discount;
    final calculation = subtracted == null || subtracted.amountMinor == 0
        ? quantity
        : '$quantity − ${formatMoney(locale, subtracted)}';
    final total = billing.total;
    if (total == null) {
      return (
        calculation: calculation,
        total: l10n.problemDiscountExceedsAmount,
        isError: true,
      );
    }
    return (
      calculation: calculation,
      total: l10n.appointmentTotalLine(
        formatMoney(
          locale,
          Money(amountMinor: total.amountMinor, currency: total.currency),
        ),
      ),
      isError: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (preview == null && !awaiting) {
      return const SizedBox.shrink();
    }
    final lines = _lines(
      AppLocalizations.of(context),
      Localizations.localeOf(context).toString(),
    );
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: gap),
      child: Opacity(
        key: ValueKey('total-${dog.dogId}'),
        opacity: awaiting && lines.calculation.isNotEmpty ? staleOpacity : 1,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(lines.calculation),
            Text(
              lines.total,
              textAlign: TextAlign.end,
              style: theme.textTheme.titleMedium?.copyWith(
                color: lines.isError ? theme.colorScheme.error : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
