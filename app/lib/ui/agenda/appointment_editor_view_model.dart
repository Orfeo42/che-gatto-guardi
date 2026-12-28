import 'dart:async';
import 'dart:convert';

import 'package:cgg_api/generated/exports.dart';
import 'package:flutter/foundation.dart';

import '../../data/address_repository.dart';
import '../../data/api_exception.dart';
import '../../data/appointment_repository.dart';
import '../../data/data_changes.dart';
import '../../data/service_repository.dart';
import '../../data/session_edits.dart';
import '../../data/user_repository.dart';
import '../core/calendar.dart';
import '../core/limits.dart';
import '../core/load_status.dart';
import '../core/money.dart';
import '../core/safe_change_notifier.dart';
import 'agenda_paths.dart';
import 'dog_picker_view_model.dart';

enum EditorError {
  startRequired,
  endRequired,
  endNotAfterStart,
  serviceRequired,
  assigneeRequired,
  noDogs,
  addressRequired,
  invalidAmount,
}

class EditorDog {
  EditorDog({
    required this.dogId,
    required this.dogName,
    required this.customerId,
    required this.customerName,
    required this.addresses,
    this.addressId,
    this.loadedPriceText = '',
    this.discountText = '',
    this.savedPricing,
    this.savedSource,
  }) : priceOverrideText = loadedPriceText;

  final String dogId;
  final String dogName;
  final String customerId;
  final String customerName;
  final List<CustomerAddress> addresses;
  String? addressId;
  AppointmentDogInputNewAddress? newAddress;
  final String loadedPriceText;
  String priceOverrideText;
  bool priceOverrideEdited = false;
  int priceOverrideRevision = 0;
  String discountText;
  final ServicePricing? savedPricing;
  final PriceSource? savedSource;

  bool get hasInvalidAmount => [
    priceOverrideText,
    discountText,
  ].any((text) => text.trim().isNotEmpty && parseAmountMinor(text) == null);
}

class AppointmentEditorViewModel extends ChangeNotifier
    with SafeChangeNotifier {
  AppointmentEditorViewModel(
    this.appointmentId,
    this._appointments,
    this._services,
    this._users,
    this._addresses, {
    required this.currency,
    required this.locale,
    DateTime? today,
    this._edits,
    this._dataChanges,
  }) : _date = dayStart(today ?? DateTime.now()),
       _endDate = dayStart(today ?? DateTime.now()) {
    // Taken at once, so that a failed load does not leave them in the storage,
    // where the next end of the session would delete them.
    _pending = _edits?.take(_editsName);
    _edits?.register(
      _editsName,
      _unsaved,
      address: appointmentId == null
          ? newAppointmentPath
          : appointmentEditPath(appointmentId!),
    );
  }

  final String? appointmentId;
  final String currency;
  final String locale;
  final AppointmentRepository _appointments;
  final ServiceRepository _services;
  final UserRepository _users;
  final AddressRepository _addresses;
  final SessionEdits? _edits;
  final DataChanges? _dataChanges;

  /// The values as loaded, to tell whether something is unsaved.
  String? _loadedValues;

  /// Values taken back after a login and not yet shown.
  Map<String, Object?>? _pending;
  bool _saved = false;

  LoadStatus _status = LoadStatus.loading;
  ApiFailure _failure = ApiFailure.server;
  List<Service> _serviceList = const [];
  List<User> _userList = const [];
  String? _serviceId;
  String? _savedServiceId;
  Map<String, AppointmentDog> _savedDogs = const {};
  AppointmentPreviewInput? _wantedPreview;
  AppointmentPreviewInput? _sentPreview;
  AppointmentPreviewInput? _answeredPreview;
  Map<String, AppointmentPreviewDog> _previews = const {};
  Timer? _previewTimer;
  String? _userId;
  DateTime _date;
  DateTime _endDate;
  Duration? _start;
  Duration? _end;
  final List<EditorDog> _dogs = [];
  EditorError? _error;
  bool _saving = false;

  LoadStatus get status => _status;
  ApiFailure get failure => _failure;
  bool get isEditing => appointmentId != null;
  List<Service> get services => _serviceList;
  List<User> get users => _userList;
  String? get serviceId => _serviceId;
  String? get userId => _userId;
  DateTime get date => _date;
  DateTime get endDate => _endDate;
  Duration? get start => _start;
  Duration? get end => _end;
  List<EditorDog> get dogs => List.unmodifiable(_dogs);
  Set<String> get dogIds => {for (final dog in _dogs) dog.dogId};
  EditorError? get error => _error;
  bool get saving => _saving;

  DateTime? get startAt => _combine(_date, _start);

  DateTime? get endAt => _combine(_endDate, _end);

  bool get endBeforeStart {
    final startAt = this.startAt;
    final endAt = this.endAt;
    return startAt != null && endAt != null && !endAt.isAfter(startAt);
  }

  String get _editsName => 'appointment:${appointmentId ?? 'new'}';

  bool hasSavedPrice(String dogId) {
    final source = _savedDogs[dogId]?.priceSource;
    return _serviceId == _savedServiceId &&
        source != null &&
        source != PriceSource.override;
  }

  ServicePricing? get selectedPricing => _serviceList
      .where((service) => service.id == _serviceId)
      .firstOrNull
      ?.pricing;

  bool get awaitingPreview =>
      _wantedPreview != null && _wantedPreview != _answeredPreview;

  AppointmentPreviewDog? preview(String dogId) => _previews[dogId];

  ServicePricing? unitPricing(EditorDog dog) {
    final applied = awaitingPreview || dog.hasInvalidAmount
        ? null
        : _previews[dog.dogId]?.applied;
    if (applied != null) {
      return applied.pricing;
    }
    final keepsSavedPricing =
        _serviceId == _savedServiceId &&
        (dog.priceOverrideText.trim().isNotEmpty ||
            dog.savedSource != PriceSource.override);
    return (keepsSavedPricing ? dog.savedPricing : null) ?? selectedPricing;
  }

  AppliedPrice? quotedPrice(String dogId) {
    final answered =
        _answeredPreview?.serviceId == _wantedPreview?.serviceId &&
            _answeredPreview?.startAt == _wantedPreview?.startAt
        ? _previews[dogId]?.withoutOverride
        : null;
    if (answered != null) {
      return answered;
    }
    final saved = _savedDogs[dogId];
    if (saved == null || !hasSavedPrice(dogId)) {
      return null;
    }
    return AppliedPrice(
      price: saved.price,
      priceSource: saved.priceSource,
      pricing: saved.pricing,
    );
  }

  Money? previewDiscount(String dogId) => _answeredPreview?.dogs
      .where((dog) => dog.dogId == dogId)
      .firstOrNull
      ?.discount;

  AppointmentPreviewInput? _previewInput() {
    final serviceId = _serviceId;
    if (serviceId == null || _dogs.isEmpty) {
      return null;
    }
    final startAt = this.startAt;
    return AppointmentPreviewInput(
      appointmentId: appointmentId,
      startAt: (startAt ?? _date).toUtc(),
      endAt: startAt == null || endBeforeStart ? null : endAt?.toUtc(),
      serviceId: serviceId,
      dogs: [for (final dog in _dogs) _previewDogInput(dog)],
    );
  }

  AppointmentPreviewDogInput _previewDogInput(EditorDog dog) {
    final override = parseAmountMinor(dog.priceOverrideText);
    final discount = parseAmountMinor(dog.discountText);
    return AppointmentPreviewDogInput(
      dogId: dog.dogId,
      priceOverride: override == null
          ? null
          : AppointmentPreviewDogInputPriceOverride(
              amountMinor: override,
              currency: currency,
            ),
      discount: discount == null
          ? null
          : Money(amountMinor: discount, currency: currency),
    );
  }

  void _refreshPreview({bool typing = false}) {
    final input = _previewInput();
    if (input == _wantedPreview) {
      return;
    }
    _wantedPreview = input;
    _previewTimer?.cancel();
    if (input == null) {
      _sentPreview = null;
      _answeredPreview = null;
      _previews = const {};
    } else if (input == _sentPreview) {
      return;
    } else if (typing) {
      _previewTimer = Timer(previewDebounce, () => _requestPreview(input));
    } else {
      unawaited(_requestPreview(input));
    }
  }

  Future<void> _requestPreview(AppointmentPreviewInput input) async {
    _sentPreview = input;
    var previews = const <String, AppointmentPreviewDog>{};
    try {
      final answer = await _appointments.preview(input);
      previews = {for (final dog in answer.dogs) dog.dogId: dog};
    } on ApiException {
      previews = const {};
    }
    if (input != _sentPreview) {
      return;
    }
    _answeredPreview = input;
    _previews = previews;
    notifyListeners();
  }

  @override
  void dispose() {
    _edits?.unregister(_editsName, _unsaved);
    _previewTimer?.cancel();
    super.dispose();
  }

  DateTime? _combine(DateTime date, Duration? time) {
    if (time == null) {
      return null;
    }
    return DateTime(
      date.year,
      date.month,
      date.day,
      time.inHours,
      time.inMinutes.remainder(Duration.minutesPerHour),
    );
  }

  Future<void> load() async {
    _status = LoadStatus.loading;
    notifyListeners();
    try {
      final services = await _services.list();
      final users = await _users.list();
      final me = appointmentId == null ? await _users.me() : null;
      final existing = appointmentId == null
          ? null
          : await _appointments.get(appointmentId!);
      final dogs = <EditorDog>[];
      if (existing != null) {
        final sorted = [...existing.dogs]
          ..sort((a, b) => a.stopOrder.compareTo(b.stopOrder));
        for (final dog in sorted) {
          final addresses = await _addresses.list(dog.customerId);
          dogs.add(
            EditorDog(
              dogId: dog.dogId,
              dogName: dog.dogName,
              customerId: dog.customerId,
              customerName: dog.customerName,
              addresses: [
                ...addresses,
                if (!addresses.any((address) => address.id == dog.address.id))
                  dog.address,
              ],
              addressId: dog.address.id,
              loadedPriceText: dog.priceSource == PriceSource.override
                  ? formatAmountInput(locale, dog.price.amountMinor)
                  : '',
              discountText: dog.discount.amountMinor == 0
                  ? ''
                  : formatAmountInput(locale, dog.discount.amountMinor),
              savedPricing: dog.pricing,
              savedSource: dog.priceSource,
            ),
          );
        }
      }
      _serviceList = services;
      _userList = users;
      _dogs
        ..removeWhere((added) => dogs.any((dog) => dog.dogId == added.dogId))
        ..insertAll(0, dogs);
      if (existing == null) {
        _userId = users.any((user) => user.id == me!.id) ? me!.id : null;
      } else {
        final startAt = existing.startAt.toLocal();
        final endAt = existing.endAt.toLocal();
        _serviceId = existing.serviceId;
        _savedServiceId = existing.serviceId;
        _savedDogs = {for (final dog in existing.dogs) dog.dogId: dog};
        _userId = existing.userId;
        _date = dayStart(startAt);
        _start = Duration(hours: startAt.hour, minutes: startAt.minute);
        _endDate = dayStart(endAt);
        _end = Duration(hours: endAt.hour, minutes: endAt.minute);
      }
      // Without the dogs added while loading, which are unsaved.
      _loadedValues = jsonEncode(_values(dogs));
      final pending = _pending;
      if (pending != null) {
        await _restore(pending);
        _pending = null;
      }
      _refreshPreview();
      _status = LoadStatus.loaded;
    } on ApiException catch (error) {
      _failure = error.failure;
      _status = LoadStatus.error;
    }
    notifyListeners();
  }

  Map<String, Object?>? _unsaved() {
    if (_saved) {
      return null;
    }
    if (_status != LoadStatus.loaded) {
      return _pending;
    }
    final values = _values(_dogs);
    return jsonEncode(values) == _loadedValues ? null : values;
  }

  Map<String, Object?> _values(List<EditorDog> dogs) => {
    'date': _date.toIso8601String(),
    'endDate': _endDate.toIso8601String(),
    'start': _start?.inMinutes,
    'end': _end?.inMinutes,
    'serviceId': _serviceId,
    'userId': _userId,
    'dogs': [
      for (final dog in dogs)
        {
          'dogId': dog.dogId,
          'dogName': dog.dogName,
          'customerId': dog.customerId,
          'customerName': dog.customerName,
          'addressId': dog.addressId,
          'newAddress': dog.newAddress == null
              ? null
              : {
                  'label': dog.newAddress!.label,
                  'street': dog.newAddress!.street,
                  'city': dog.newAddress!.city,
                  'zip': dog.newAddress!.zip,
                  'notes': dog.newAddress!.notes,
                },
          'price': dog.priceOverrideText,
          'priceEdited': dog.priceOverrideEdited,
          'discount': dog.discountText,
        },
    ],
  };

  /// Shows [values] as if the user had entered them. Values of another shape
  /// are dropped as a whole.
  Future<void> _restore(Map<String, Object?> values) async {
    if (values case {
      'date': final String dateText,
      'endDate': final String endDateText,
      'start': final int? start,
      'end': final int? end,
      'serviceId': final String? serviceId,
      'userId': final String? userId,
      'dogs': final List<Object?> items,
    }) {
      final date = DateTime.tryParse(dateText);
      final endDate = DateTime.tryParse(endDateText);
      if (date == null || endDate == null) {
        return;
      }
      final dogs = <EditorDog>[];
      for (final item in items) {
        if (item case {
          'dogId': final String dogId,
          'dogName': final String dogName,
          'customerId': final String customerId,
          'customerName': final String customerName,
          'addressId': final String? addressId,
          'newAddress': final Map<String, Object?>? newAddress,
          'price': final String price,
          'priceEdited': final bool priceEdited,
          'discount': final String discount,
        }) {
          final loaded = _dogs.where((dog) => dog.dogId == dogId).firstOrNull;
          final List<CustomerAddress> addresses;
          try {
            addresses = loaded?.addresses ?? await _addresses.list(customerId);
          } on ApiException catch (error) {
            if (error.failure != ApiFailure.notFound) {
              rethrow;
            }
            // The customer was deleted meanwhile: the rest is still wanted.
            continue;
          }
          final dog =
              EditorDog(
                  dogId: dogId,
                  dogName: dogName,
                  customerId: customerId,
                  customerName: customerName,
                  addresses: addresses,
                  addressId: addresses.any((address) => address.id == addressId)
                      ? addressId
                      : null,
                  loadedPriceText: loaded?.loadedPriceText ?? '',
                  discountText: discount,
                  savedPricing: _savedDogs[dogId]?.pricing,
                  savedSource: _savedDogs[dogId]?.priceSource,
                )
                ..priceOverrideText = price
                ..priceOverrideEdited = priceEdited;
          if (newAddress case {
            'label': final String label,
            'street': final String street,
            'city': final String city,
            'zip': final String zip,
            'notes': final String? notes,
          }) {
            dog.newAddress = AppointmentDogInputNewAddress(
              label: label,
              street: street,
              city: city,
              zip: zip,
              notes: notes,
            );
          }
          dogs.add(dog);
        } else {
          return;
        }
      }
      _date = dayStart(date);
      _endDate = dayStart(endDate);
      _start = start == null ? null : Duration(minutes: start);
      _end = end == null ? null : Duration(minutes: end);
      // A service or user deleted meanwhile would break its dropdown.
      _serviceId = _serviceList.any((service) => service.id == serviceId)
          ? serviceId
          : null;
      _userId = _userList.any((user) => user.id == userId) ? userId : null;
      // The dogs added while loading are kept, as in [load].
      _dogs
        ..removeWhere(
          (shown) =>
              _savedDogs.containsKey(shown.dogId) ||
              dogs.any((dog) => dog.dogId == shown.dogId),
        )
        ..insertAll(0, dogs);
    }
  }

  void setService(String? serviceId) {
    _serviceId = serviceId;
    for (final dog in _dogs.where((dog) => !dog.priceOverrideEdited)) {
      final text = serviceId == _savedServiceId ? dog.loadedPriceText : '';
      if (text != dog.priceOverrideText) {
        dog
          ..priceOverrideText = text
          ..priceOverrideRevision += 1;
      }
    }
    _refreshPreview();
    notifyListeners();
  }

  void setUser(String? userId) {
    _userId = userId;
    notifyListeners();
  }

  void setDate(DateTime date) {
    final newDate = dayStart(date);
    _endDate = addDays(_endDate, calendarDaysBetween(_date, newDate));
    _date = newDate;
    _refreshPreview();
    notifyListeners();
  }

  void setEndDate(DateTime date) {
    _endDate = dayStart(date);
    _refreshPreview();
    notifyListeners();
  }

  void setStart(Duration start) {
    _start = start;
    _refreshPreview();
    notifyListeners();
  }

  void setEnd(Duration end) {
    _end = end;
    _refreshPreview();
    notifyListeners();
  }

  void addDogs(List<PickedDog> picks) {
    for (final pick in picks) {
      if (!dogIds.contains(pick.result.dog.id)) {
        _dogs.add(_newDog(pick));
      }
    }
    _refreshPreview();
    notifyListeners();
  }

  EditorDog _newDog(PickedDog pick) {
    final dog = pick.result.dog;
    final addresses = pick.addresses;
    final defaultAddress = addresses.where((address) => address.isDefault);
    return EditorDog(
      dogId: dog.id,
      dogName: dog.name,
      customerId: dog.customerId,
      customerName: pick.result.customerName,
      addresses: addresses,
      addressId: (defaultAddress.firstOrNull ?? addresses.firstOrNull)?.id,
      savedPricing: _savedDogs[dog.id]?.pricing,
      savedSource: _savedDogs[dog.id]?.priceSource,
    );
  }

  void removeDog(int index) {
    _dogs.removeAt(index);
    _refreshPreview();
    notifyListeners();
  }

  void moveDog(int oldIndex, int newIndex) {
    _dogs.insert(newIndex, _dogs.removeAt(oldIndex));
    _refreshPreview();
    notifyListeners();
  }

  void selectAddress(int index, String addressId) {
    _dogs[index]
      ..addressId = addressId
      ..newAddress = null;
    notifyListeners();
  }

  void setNewAddress(int index, AppointmentDogInputNewAddress address) {
    _dogs[index]
      ..addressId = null
      ..newAddress = address;
    notifyListeners();
  }

  void setPriceOverrideText(int index, String text) {
    _dogs[index]
      ..priceOverrideText = text
      ..priceOverrideEdited = true;
    _refreshPreview(typing: true);
    notifyListeners();
  }

  void setDiscountText(int index, String text) {
    _dogs[index].discountText = text;
    _refreshPreview(typing: true);
    notifyListeners();
  }

  EditorError? validate() {
    final startAt = this.startAt;
    final endAt = this.endAt;
    if (startAt == null) {
      return EditorError.startRequired;
    }
    if (endAt == null) {
      return EditorError.endRequired;
    }
    if (endBeforeStart) {
      return EditorError.endNotAfterStart;
    }
    if (_serviceId == null) {
      return EditorError.serviceRequired;
    }
    if (_userId == null) {
      return EditorError.assigneeRequired;
    }
    if (_dogs.isEmpty) {
      return EditorError.noDogs;
    }
    for (final dog in _dogs) {
      if (dog.addressId == null && dog.newAddress == null) {
        return EditorError.addressRequired;
      }
      if (dog.hasInvalidAmount) {
        return EditorError.invalidAmount;
      }
    }
    return null;
  }

  AppointmentInput buildInput() {
    return AppointmentInput(
      startAt: startAt!.toUtc(),
      endAt: endAt!.toUtc(),
      serviceId: _serviceId!,
      userId: _userId!,
      dogs: [
        for (var index = 0; index < _dogs.length; index++)
          _dogInput(_dogs[index], index + 1),
      ],
    );
  }

  AppointmentDogInput _dogInput(EditorDog dog, int stopOrder) {
    final override = parseAmountMinor(dog.priceOverrideText);
    return AppointmentDogInput(
      dogId: dog.dogId,
      stopOrder: stopOrder,
      addressId: dog.newAddress == null ? dog.addressId : null,
      newAddress: dog.newAddress,
      priceOverride: override == null
          ? null
          : AppointmentDogInputPriceOverride(
              amountMinor: override,
              currency: currency,
            ),
      discount: Money(
        amountMinor: parseAmountMinor(dog.discountText) ?? 0,
        currency: currency,
      ),
    );
  }

  Future<bool> submit() async {
    _error = validate();
    notifyListeners();
    if (_error != null) {
      return false;
    }
    _saving = true;
    notifyListeners();
    try {
      final input = buildInput();
      if (appointmentId == null) {
        await _appointments.create(input);
      } else {
        await _appointments.update(appointmentId!, input);
      }
      _saved = true;
      _dataChanges?.announce(DataChange.appointmentSaved);
    } finally {
      _saving = false;
      notifyListeners();
    }
    return true;
  }
}
