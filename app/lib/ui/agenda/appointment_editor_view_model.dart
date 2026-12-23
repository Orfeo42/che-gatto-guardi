import 'package:cgg_api/generated/exports.dart';
import 'package:flutter/foundation.dart';

import '../../data/address_repository.dart';
import '../../data/api_exception.dart';
import '../../data/appointment_repository.dart';
import '../../data/service_repository.dart';
import '../../data/user_repository.dart';
import '../core/calendar.dart';
import '../core/load_status.dart';
import '../core/money.dart';
import '../core/safe_change_notifier.dart';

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
    DateTime? today,
  }) : _date = dayStart(today ?? DateTime.now()),
       _endDate = dayStart(today ?? DateTime.now());

  final String? appointmentId;
  final String currency;
  final AppointmentRepository _appointments;
  final ServiceRepository _services;
  final UserRepository _users;
  final AddressRepository _addresses;

  LoadStatus _status = LoadStatus.loading;
  ApiFailure _failure = ApiFailure.server;
  List<Service> _serviceList = const [];
  List<User> _userList = const [];
  String? _serviceId;
  String? _savedServiceId;
  Map<String, AppointmentDog> _savedDogs = const {};
  Map<String, ServicePricing> _savedPricings = const {};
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
  EditorError? get error => _error;
  bool get saving => _saving;

  DateTime? get startAt => _combine(_date, _start);

  DateTime? get endAt => _combine(_endDate, _end);

  AppointmentDog? savedDog(String dogId) =>
      _serviceId == _savedServiceId ? _savedDogs[dogId] : null;

  ServicePricing? amountPricing(String dogId) =>
      (_serviceId == _savedServiceId ? _savedPricings[dogId] : null) ??
      _serviceList
          .where((service) => service.id == _serviceId)
          .firstOrNull
          ?.pricing;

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
                  ? formatAmountInput(dog.price.amountMinor)
                  : '',
              discountText: dog.discount.amountMinor == 0
                  ? ''
                  : formatAmountInput(dog.discount.amountMinor),
            ),
          );
        }
      }
      _serviceList = services;
      _userList = users;
      _dogs
        ..clear()
        ..addAll(dogs);
      if (existing == null) {
        _userId = users.any((user) => user.id == me!.id) ? me!.id : null;
      } else {
        final startAt = existing.startAt.toLocal();
        final endAt = existing.endAt.toLocal();
        _serviceId = existing.serviceId;
        _savedServiceId = existing.serviceId;
        _savedPricings = {
          for (final dog in existing.dogs) dog.dogId: dog.pricing,
        };
        _savedDogs = {
          for (final dog in existing.dogs)
            if (dog.priceSource != PriceSource.override) dog.dogId: dog,
        };
        _userId = existing.userId;
        _date = dayStart(startAt);
        _start = Duration(hours: startAt.hour, minutes: startAt.minute);
        _endDate = dayStart(endAt);
        _end = Duration(hours: endAt.hour, minutes: endAt.minute);
      }
      _status = LoadStatus.loaded;
    } on ApiException catch (error) {
      _failure = error.failure;
      _status = LoadStatus.error;
    }
    notifyListeners();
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
    notifyListeners();
  }

  void setEndDate(DateTime date) {
    _endDate = dayStart(date);
    notifyListeners();
  }

  void setStart(Duration start) {
    _start = start;
    notifyListeners();
  }

  void setEnd(Duration end) {
    _end = end;
    notifyListeners();
  }

  Future<void> addDog(Customer customer, Dog dog) async {
    if (_dogs.any((existing) => existing.dogId == dog.id)) {
      return;
    }
    final addresses = await _addresses.list(customer.id);
    if (_dogs.any((existing) => existing.dogId == dog.id)) {
      return;
    }
    final defaultAddress = addresses.where((address) => address.isDefault);
    _dogs.add(
      EditorDog(
        dogId: dog.id,
        dogName: dog.name,
        customerId: customer.id,
        customerName: customer.name,
        addresses: addresses,
        addressId: (defaultAddress.firstOrNull ?? addresses.firstOrNull)?.id,
      ),
    );
    notifyListeners();
  }

  void removeDog(int index) {
    _dogs.removeAt(index);
    notifyListeners();
  }

  void moveDog(int oldIndex, int newIndex) {
    _dogs.insert(newIndex, _dogs.removeAt(oldIndex));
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
    notifyListeners();
  }

  void setDiscountText(int index, String text) {
    _dogs[index].discountText = text;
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
    if (!endAt.isAfter(startAt)) {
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
      final override = dog.priceOverrideText.trim();
      final discount = dog.discountText.trim();
      if ((override.isNotEmpty && parseAmountMinor(override) == null) ||
          (discount.isNotEmpty && parseAmountMinor(discount) == null)) {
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
    } finally {
      _saving = false;
      notifyListeners();
    }
    return true;
  }
}
