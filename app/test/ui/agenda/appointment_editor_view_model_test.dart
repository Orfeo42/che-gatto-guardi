import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/data/session_edits.dart';
import 'package:che_gatto_guardi/ui/agenda/appointment_editor_view_model.dart';
import 'package:che_gatto_guardi/ui/agenda/dog_picker_view_model.dart';
import 'package:che_gatto_guardi/ui/core/calendar.dart';
import 'package:che_gatto_guardi/ui/core/limits.dart';
import 'package:che_gatto_guardi/ui/core/load_status.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_repositories.dart';
import '../../fake_session_browser.dart';
import '../../fake_settings_repository.dart';
import '../../fake_user_repository.dart';

final _day = DateTime(2026, 12, 23);
const _startTime = Duration(hours: 9, minutes: 30);
const _endTime = Duration(hours: 10, minutes: 45);
const _oneHour = Duration(hours: 1);
const _overnightLength = Duration(hours: 14);
const _overnightStartTime = Duration(hours: 20);
final _overnightStart = _day.add(_overnightStartTime);
const _earlierTime = Duration(hours: 8);
const _boardingDays = 2;
const _boardingStartTime = Duration(hours: 18);
const _boardingEndTime = Duration(hours: 10);
const _shiftDays = 3;
final _beforeSpringForward = DateTime(2027, 3, 27, 20);
final _afterSpringForward = DateTime(2027, 3, 29, 10);
const _priceText = '18,50';
const _priceMinor = 1850;
const _discountText = '2.5';
const _discountMinor = 250;
const _badAmount = 'abc';
const _firstStopOrder = 1;
const _secondStopOrder = 2;
const _requestsAfterSecondDog = 2;
const _secondDogId = 'dog-2';
const _secondCustomerId = 'customer-2';
const _secondDog = Dog(
  id: _secondDogId,
  customerId: _secondCustomerId,
  name: 'Luna',
  breed: null,
  notes: null,
  photoUrl: null,
);
const _secondResult = DogSearchResult(
  dog: _secondDog,
  customerName: 'Anna Verdi',
);
const _secondAddress = CustomerAddress(
  id: 'address-3',
  customerId: _secondCustomerId,
  label: 'Villa',
  street: 'Via Mare 4',
  city: 'Genova',
  zip: '16100',
  notes: null,
  isDefault: true,
);
const PickedDog _pickedOne = (
  result: dogOneResult,
  addresses: [defaultAddress, otherAddress],
);
const PickedDog _pickedSecond = (
  result: _secondResult,
  addresses: [_secondAddress],
);
const PickedDog _pickedWithoutPhoto = (
  result: dogWithoutPhotoResult,
  addresses: [defaultAddress, otherAddress],
);
const _newAddress = AppointmentDogInputNewAddress(
  label: 'Park',
  street: 'Via Verde 3',
  city: 'Roma',
  zip: '00100',
);

/// Fails only for the second customer.
class _GoneCustomerAddresses extends FakeAddressRepository {
  @override
  Future<List<CustomerAddress>> list(String customerId) async {
    if (customerId == _secondCustomerId) {
      throw ApiException(failure!);
    }
    return addresses;
  }
}

void main() {
  late FakeAppointmentRepository appointments;
  late FakeServiceRepository services;
  late FakeUserRepository users;
  late FakeAddressRepository addresses;

  AppointmentEditorViewModel creating() => AppointmentEditorViewModel(
    null,
    appointments,
    services,
    users,
    addresses,
    currency: testCurrency,
    locale: 'en',
    today: _day,
    edits: SessionEdits(null),
  );

  AppointmentEditorViewModel editing(String id) => AppointmentEditorViewModel(
    id,
    appointments,
    services,
    users,
    addresses,
    currency: testCurrency,
    locale: 'en',
    today: _day,
    edits: SessionEdits(null),
  );

  setUp(() {
    appointments = FakeAppointmentRepository();
    services = FakeServiceRepository();
    users = FakeUserRepository();
    addresses = FakeAddressRepository();
  });

  Future<AppointmentEditorViewModel> filled() async {
    final viewModel = creating();
    await viewModel.load();
    viewModel
      ..setStart(_startTime)
      ..setEnd(_endTime)
      ..setService(serviceId);
    viewModel.addDogs([_pickedOne]);
    return viewModel;
  }

  group('across a login', () {
    late FakeSessionBrowser browser;
    late SessionEdits edits;

    setUp(() {
      browser = FakeSessionBrowser();
      edits = SessionEdits(browser);
    });

    /// Loads the page again, at the address the login returns to.
    void reload([String? id]) {
      browser.fragment = id == null ? '#/agenda/new' : '#/agenda/$id/edit';
      edits = SessionEdits(browser)..takeStored();
    }

    AppointmentEditorViewModel build([String? id]) =>
        AppointmentEditorViewModel(
          id,
          appointments,
          services,
          users,
          addresses,
          currency: testCurrency,
          locale: 'en',
          today: _day,
          edits: edits,
        );

    Future<AppointmentEditorViewModel> open([String? id]) async {
      final viewModel = build(id);
      await viewModel.load();
      return viewModel;
    }

    test('everything entered in a new appointment comes back', () async {
      final before = await open();
      before
        ..setDate(_afterSpringForward)
        ..setEndDate(_afterSpringForward)
        ..setStart(_startTime)
        ..setEnd(_endTime)
        ..setService(serviceId)
        ..setUser(otherUser.id);
      before.addDogs([_pickedOne, _pickedSecond]);
      before
        ..moveDog(1, 0)
        ..setNewAddress(0, _newAddress)
        ..selectAddress(1, otherAddress.id)
        ..setPriceOverrideText(1, _priceText)
        ..setDiscountText(1, _discountText);
      edits.save();
      final input = before.buildInput();
      before.dispose();
      reload();

      final after = await open();

      expect(after.buildInput(), input);
      expect(browser.storage, isEmpty);
      // Still unsaved, so a second end of the session stores them again.
      edits.save();
      expect(browser.storage, hasLength(1));
      after.dispose();
    });

    test('an unchanged or saved appointment stores nothing', () async {
      final viewModel = await open();
      edits.save();
      expect(browser.storage, isEmpty);

      viewModel
        ..setStart(_startTime)
        ..setEnd(_endTime)
        ..setService(serviceId);
      viewModel.addDogs([_pickedOne]);
      expect(await viewModel.submit(), isTrue);
      edits.save();

      expect(browser.storage, isEmpty);
      viewModel.dispose();
    });

    test('the edits of an existing appointment come back', () async {
      appointments.appointments = [
        buildAppointment(startAt: _day.add(_startTime)),
      ];
      final id = appointments.appointments.single.id;
      final before = await open(id);
      edits.save();
      expect(browser.storage, isEmpty);
      before.setDiscountText(0, _discountText);
      edits.save();
      before.dispose();
      reload(id);

      final after = await open(id);

      expect(after.dogs.single.discountText, _discountText);
      after.dispose();
    });

    test('a failed first load does not lose them to a second end', () async {
      final before = await open();
      before.setStart(_startTime);
      edits.save();
      before.dispose();
      reload();

      services.listFailure = ApiFailure.network;
      final viewModel = await open();
      expect(viewModel.status, LoadStatus.error);
      edits.save();

      expect(browser.storage.values.single, contains('"start"'));
      services.listFailure = null;
      await viewModel.load();
      expect(viewModel.start, _startTime);
      viewModel.dispose();
    });

    test('a service and a user deleted meanwhile are left out', () async {
      final before = await open();
      before
        ..setStart(_startTime)
        ..setService(serviceId)
        ..setUser(otherUser.id);
      edits.save();
      before.dispose();
      reload();
      services.services = [boardingService];
      users.users = [localUser];

      final after = await open();

      expect(after.status, LoadStatus.loaded);
      expect(after.serviceId, isNull);
      expect(after.userId, isNull);
      expect(after.start, _startTime);
      after.dispose();
    });

    test('a dog of a deleted customer is left out of the draft', () async {
      final before = await open();
      before.setStart(_startTime);
      before.addDogs([_pickedOne, _pickedSecond]);
      edits.save();
      before.dispose();
      reload();

      final gone = _GoneCustomerAddresses()..failure = ApiFailure.network;
      addresses = gone;
      final after = await open();
      expect(after.status, LoadStatus.error);
      gone.failure = ApiFailure.notFound;
      await after.load();

      expect(after.status, LoadStatus.loaded);
      expect(after.start, _startTime);
      expect(after.dogs.map((dog) => dog.dogId), [dogOne.id]);
      after.dispose();
    });

    test('a dog added while the appointment loads is unsaved', () async {
      appointments.appointments = [
        buildAppointment(startAt: _day.add(_startTime)),
      ];
      final id = appointments.appointments.single.id;
      final gate = Completer<void>();
      addresses.listGate = gate;
      final viewModel = build(id);
      final loading = viewModel.load();
      await pumpEventQueue();

      viewModel.addDogs([_pickedSecond]);
      gate.complete();
      await loading;
      edits.save();

      expect(browser.storage.values.single, contains(_secondDogId));
      viewModel.dispose();
    });

    test('a dog added while the draft comes back is kept', () async {
      final before = await open();
      before
        ..setStart(_startTime)
        ..addDogs([_pickedOne]);
      edits.save();
      before.dispose();
      reload();
      final gate = Completer<void>();
      addresses.listGate = gate;
      final after = build();
      final loading = after.load();
      await pumpEventQueue();

      after.addDogs([_pickedSecond, _pickedOne]);
      gate.complete();
      await loading;

      expect(after.start, _startTime);
      expect(after.dogs.map((dog) => dog.dogId), [dogOne.id, _secondDogId]);
      after.dispose();
    });

    test('a dog removed from the draft does not come back', () async {
      appointments.appointments = [
        buildAppointment(startAt: _day.add(_startTime)),
      ];
      final id = appointments.appointments.single.id;
      final before = await open(id);
      before
        ..addDogs([_pickedSecond])
        ..removeDog(0);
      edits.save();
      before.dispose();
      reload(id);

      final after = await open(id);

      expect(after.dogs.map((dog) => dog.dogId), [_secondDogId]);
      after.dispose();
    });

    test('stored values of another shape are dropped', () async {
      final before = await open();
      before.setStart(_startTime);
      edits.save();
      before.dispose();
      final key = browser.storage.keys.single;
      browser.storage[key] = browser.storage[key]!.replaceFirst(
        '"dogs":[]',
        '"dogs":[{"dogId":1}]',
      );

      reload();

      final after = await open();

      expect(after.status, LoadStatus.loaded);
      expect(after.start, isNull);
      expect(browser.storage, isEmpty);
      after.dispose();
    });
  });

  group('create', () {
    test(
      'load defaults the assignee to the current user and the day',
      () async {
        final viewModel = creating();
        await viewModel.load();

        expect(viewModel.status, LoadStatus.loaded);
        expect(viewModel.userId, fakeUserId);
        expect(viewModel.date, _day);
        expect(viewModel.services, [walkService, boardingService]);
        expect(viewModel.users, [localUser, otherUser]);
        expect(viewModel.dogs, isEmpty);
        expect(viewModel.isEditing, isFalse);
      },
    );

    test('a failing load is an error', () async {
      services.listFailure = ApiFailure.network;
      final viewModel = creating();

      await viewModel.load();

      expect(viewModel.status, LoadStatus.error);
      expect(viewModel.failure, ApiFailure.network);
    });

    test('addDogs preselects the default address', () async {
      final viewModel = await filled();

      final dog = viewModel.dogs.single;
      expect(dog.dogName, 'Rex');
      expect(dog.customerName, 'Mario Rossi');
      expect(dog.addresses, [defaultAddress, otherAddress]);
      expect(dog.addressId, defaultAddress.id);
    });

    test('the same dog is not added twice', () async {
      final viewModel = await filled();

      viewModel.addDogs([_pickedOne]);

      expect(viewModel.dogs, hasLength(1));
    });

    test('a dog repeated in the same pick is added once', () async {
      final viewModel = creating();
      await viewModel.load();

      viewModel.addDogs([_pickedSecond, _pickedSecond]);

      expect(viewModel.dogs, hasLength(1));
    });

    test('the default address wins also when it is not the first', () async {
      final viewModel = creating();
      await viewModel.load();

      viewModel.addDogs([
        (result: dogOneResult, addresses: [otherAddress, defaultAddress]),
      ]);

      expect(viewModel.dogs.single.addressId, defaultAddress.id);
    });

    test('without a default address the first one is selected', () async {
      final viewModel = creating();
      await viewModel.load();

      viewModel.addDogs([
        (
          result: dogOneResult,
          addresses: [otherAddress, defaultAddress.copyWith(isDefault: false)],
        ),
      ]);

      expect(viewModel.dogs.single.addressId, otherAddress.id);
    });

    test('a customer without addresses has no address selected', () async {
      final viewModel = creating();
      await viewModel.load();

      viewModel.addDogs([(result: dogOneResult, addresses: const [])]);

      expect(viewModel.dogs.single.addressId, isNull);
    });

    test('dogs of different customers get each their own address', () async {
      final viewModel = creating();
      await viewModel.load();

      viewModel.addDogs([_pickedSecond, _pickedOne]);

      expect(viewModel.dogIds, {_secondDogId, dogId});
      expect(
        [for (final dog in viewModel.dogs) dog.customerName],
        ['Anna Verdi', 'Mario Rossi'],
      );
      expect(
        [for (final dog in viewModel.dogs) dog.addressId],
        [_secondAddress.id, defaultAddress.id],
      );
    });

    test(
      'buildInput sends UTC times, stop order and the chosen address',
      () async {
        final viewModel = await filled();
        viewModel.addDogs([_pickedSecond]);
        viewModel
          ..setPriceOverrideText(0, _priceText)
          ..setDiscountText(0, _discountText)
          ..selectAddress(1, otherAddress.id);

        expect(viewModel.validate(), isNull);
        final input = viewModel.buildInput();

        expect(input.startAt, _day.add(_startTime).toUtc());
        expect(input.endAt, _day.add(_endTime).toUtc());
        expect(input.startAt.isUtc, isTrue);
        expect(input.serviceId, serviceId);
        expect(input.userId, fakeUserId);
        final first = input.dogs[0];
        expect(first.dogId, dogId);
        expect(first.stopOrder, _firstStopOrder);
        expect(first.addressId, defaultAddress.id);
        expect(first.newAddress, isNull);
        expect(first.priceOverride?.amountMinor, _priceMinor);
        expect(first.priceOverride?.currency, testCurrency);
        expect(first.discount?.amountMinor, _discountMinor);
        final second = input.dogs[1];
        expect(second.stopOrder, _secondStopOrder);
        expect(second.addressId, otherAddress.id);
        expect(second.priceOverride, isNull);
        expect(second.discount?.amountMinor, 0);
      },
    );

    test(
      'a new address is sent as new_address without an address id',
      () async {
        final viewModel = await filled();

        viewModel.setNewAddress(0, _newAddress);
        final dog = viewModel.buildInput().dogs.single;

        expect(dog.newAddress, _newAddress);
        expect(dog.addressId, isNull);
        expect(viewModel.validate(), isNull);
      },
    );

    test('selecting an existing address drops the new one', () async {
      final viewModel = await filled();
      viewModel.setNewAddress(0, _newAddress);

      viewModel.selectAddress(0, otherAddress.id);

      expect(viewModel.dogs.single.newAddress, isNull);
      expect(viewModel.buildInput().dogs.single.addressId, otherAddress.id);
    });

    test('moving a dog changes the stop order', () async {
      final viewModel = await filled();
      viewModel.addDogs([_pickedSecond]);

      viewModel.moveDog(0, 1);
      final dogs = viewModel.buildInput().dogs;

      expect([for (final dog in dogs) dog.dogId], [_secondDogId, dogId]);
      expect(
        [for (final dog in dogs) dog.stopOrder],
        [_firstStopOrder, _secondStopOrder],
      );
    });

    test('removing a dog renumbers the rest', () async {
      final viewModel = await filled();
      viewModel.addDogs([_pickedSecond]);

      viewModel.removeDog(0);

      final dog = viewModel.buildInput().dogs.single;
      expect(dog.dogId, _secondDogId);
      expect(dog.stopOrder, _firstStopOrder);
    });
  });

  test('a dog added while the appointment loads is kept', () async {
    appointments.appointments = [
      buildAppointment(startAt: _day.add(_startTime)),
    ];
    final gate = Completer<void>();
    addresses.listGate = gate;
    final viewModel = editing('appointment-1');
    final loading = viewModel.load();
    await pumpEventQueue();

    viewModel.addDogs([_pickedSecond, _pickedOne]);
    gate.complete();
    await loading;

    expect(
      [for (final dog in viewModel.dogs) dog.dogId],
      [dogId, _secondDogId],
    );
  });

  group('multi-day', () {
    test('the end date defaults to the start date', () async {
      final viewModel = creating();
      await viewModel.load();

      expect(viewModel.endDate, _day);
    });

    test('a boarding stay builds the UTC payload across days', () async {
      final viewModel = await filled();
      viewModel
        ..setStart(_boardingStartTime)
        ..setEndDate(addDays(_day, _boardingDays))
        ..setEnd(_boardingEndTime);

      expect(viewModel.validate(), isNull);
      final input = viewModel.buildInput();

      expect(input.startAt, _day.add(_boardingStartTime).toUtc());
      expect(
        input.endAt,
        addDays(_day, _boardingDays).add(_boardingEndTime).toUtc(),
      );
    });

    test('changing the start date keeps the day span', () async {
      final viewModel = await filled();
      viewModel.setEndDate(addDays(_day, _boardingDays));

      viewModel.setDate(addDays(_day, _shiftDays));

      expect(viewModel.date, addDays(_day, _shiftDays));
      expect(viewModel.endDate, addDays(_day, _shiftDays + _boardingDays));
    });

    test('an end before the start fails', () async {
      final viewModel = await filled();

      viewModel.setEndDate(addDays(_day, -1));

      expect(viewModel.validate(), EditorError.endNotAfterStart);
    });

    test(
      'loading across a daylight saving change keeps the end date',
      () async {
        appointments.appointments = [
          buildAppointment(
            id: 'existing',
            startAt: _beforeSpringForward,
            length: _afterSpringForward.difference(_beforeSpringForward),
          ),
        ];
        final viewModel = editing('existing');

        await viewModel.load();

        expect(viewModel.date, dayStart(_beforeSpringForward));
        expect(viewModel.endDate, dayStart(_afterSpringForward));
      },
    );
  });

  group('validation', () {
    test('requires the times in order', () async {
      final viewModel = creating();
      await viewModel.load();
      expect(viewModel.validate(), EditorError.startRequired);

      viewModel.setStart(_startTime);
      expect(viewModel.validate(), EditorError.endRequired);

      viewModel.setEnd(_earlierTime);
      expect(viewModel.validate(), EditorError.endNotAfterStart);

      viewModel.setEnd(_startTime);
      expect(viewModel.validate(), EditorError.endNotAfterStart);

      viewModel.setEnd(_endTime);
      expect(viewModel.validate(), EditorError.serviceRequired);
    });

    test('requires an assignee, a dog and an address', () async {
      final viewModel = creating();
      await viewModel.load();
      viewModel
        ..setStart(_startTime)
        ..setEnd(_endTime)
        ..setService(serviceId)
        ..setUser(null);
      expect(viewModel.validate(), EditorError.assigneeRequired);

      viewModel.setUser(fakeUserId);
      expect(viewModel.validate(), EditorError.noDogs);

      viewModel.addDogs([(result: dogOneResult, addresses: const [])]);
      expect(viewModel.validate(), EditorError.addressRequired);

      viewModel.setNewAddress(0, _newAddress);
      expect(viewModel.validate(), isNull);
    });

    test('rejects an amount that does not parse', () async {
      final viewModel = await filled();

      viewModel.setPriceOverrideText(0, _badAmount);
      expect(viewModel.validate(), EditorError.invalidAmount);

      viewModel
        ..setPriceOverrideText(0, '')
        ..setDiscountText(0, _badAmount);
      expect(viewModel.validate(), EditorError.invalidAmount);
    });

    test('submit with an error calls nothing and exposes the error', () async {
      final viewModel = creating();
      await viewModel.load();

      final saved = await viewModel.submit();

      expect(saved, isFalse);
      expect(viewModel.error, EditorError.startRequired);
      expect(appointments.created, isEmpty);
    });
  });

  group('submit', () {
    test('create sends the input', () async {
      final viewModel = await filled();

      final saved = await viewModel.submit();

      expect(saved, isTrue);
      expect(appointments.created.single.dogs.single.dogId, dogId);
      expect(appointments.updated, isEmpty);
      expect(viewModel.saving, isFalse);
      expect(viewModel.error, isNull);
    });

    test('an API failure propagates and clears the saving flag', () async {
      final viewModel = await filled();
      appointments.failure = ApiFailure.invalid;

      await expectLater(viewModel.submit(), throwsA(isA<ApiException>()));

      expect(viewModel.saving, isFalse);
    });
  });

  group('edit', () {
    final startAt = _day.add(_startTime);
    late Appointment existing;

    setUp(() {
      existing = buildAppointment(
        id: 'existing',
        startAt: startAt,
        length: _oneHour,
        dogs: const [secondStop, firstStop],
      );
      appointments.appointments = [existing];
    });

    test('load fills the form from the appointment in stop order', () async {
      final viewModel = editing('existing');

      await viewModel.load();

      expect(viewModel.isEditing, isTrue);
      expect(viewModel.serviceId, serviceId);
      expect(viewModel.userId, fakeUserId);
      expect(viewModel.date, _day);
      expect(viewModel.start, _startTime);
      expect(viewModel.end, _startTime + _oneHour);
      expect([for (final dog in viewModel.dogs) dog.dogId], [dogId, 'dog-2']);
      expect(viewModel.dogs[0].addressId, defaultAddress.id);
      expect(viewModel.dogs[1].addressId, otherAddress.id);
      expect(viewModel.dogs[1].priceOverrideText, '20.00');
      expect(viewModel.dogs[1].discountText, '3.00');
      expect(viewModel.dogs[0].priceOverrideText, '');
      expect(viewModel.dogs[0].discountText, '');
    });

    test('an Italian prefilled amount saves unchanged', () async {
      final viewModel = AppointmentEditorViewModel(
        'existing',
        appointments,
        services,
        users,
        addresses,
        currency: testCurrency,
        locale: 'it',
        today: _day,
        edits: SessionEdits(null),
      );

      await viewModel.load();

      expect(viewModel.dogs[1].priceOverrideText, '20,00');
      expect(viewModel.dogs[1].discountText, '3,00');
      final dog = viewModel.buildInput().dogs[1];
      expect(dog.priceOverride?.amountMinor, secondStop.price.amountMinor);
      expect(dog.discount?.amountMinor, secondStop.discount.amountMinor);
    });

    test('a default price does not fill the custom price', () async {
      appointments.appointments = [
        buildAppointment(
          id: 'existing',
          startAt: startAt,
          dogs: [firstStop.copyWith(priceSource: PriceSource.default2)],
        ),
      ];
      final viewModel = editing('existing');

      await viewModel.load();

      expect(viewModel.dogs.single.priceOverrideText, '');
      expect(viewModel.buildInput().dogs.single.priceOverride, isNull);
      expect(viewModel.hasSavedPrice(dogId), isTrue);
    });

    test('a saved price is kept only for list and default sources', () async {
      final viewModel = editing('existing');

      await viewModel.load();

      expect(viewModel.hasSavedPrice(dogId), isTrue);
      expect(viewModel.hasSavedPrice(secondStop.dogId), isFalse);
    });

    test('the saved price applies only while the service is kept', () async {
      final viewModel = editing('existing');
      await viewModel.load();

      viewModel.setService(boardingService.id);
      expect(viewModel.hasSavedPrice(dogId), isFalse);
      expect(viewModel.selectedPricing, boardingService.pricing);

      viewModel.setService(serviceId);
      expect(viewModel.hasSavedPrice(dogId), isTrue);
    });

    test('an added dog has no saved price', () async {
      final viewModel = creating();
      await viewModel.load();
      viewModel.addDogs([_pickedOne]);

      expect(viewModel.selectedPricing, isNull);

      viewModel.setService(serviceId);
      expect(viewModel.selectedPricing, walkService.pricing);
      expect(viewModel.hasSavedPrice(dogId), isFalse);
    });

    test('changing the service clears loaded custom prices', () async {
      final viewModel = editing('existing');
      await viewModel.load();

      viewModel.setService(boardingService.id);

      expect(viewModel.dogs[1].priceOverrideText, '');
      expect(viewModel.dogs[1].priceOverrideRevision, 1);
      expect(viewModel.buildInput().dogs[1].priceOverride, isNull);
      expect(viewModel.hasSavedPrice(dogId), isFalse);
    });

    test('selecting the same service keeps the loaded price', () async {
      final viewModel = editing('existing');
      await viewModel.load();

      viewModel.setService(serviceId);

      expect(viewModel.dogs[1].priceOverrideText, '20.00');
    });

    test('changing the service back restores the loaded price', () async {
      final viewModel = editing('existing');
      await viewModel.load();

      viewModel
        ..setService(boardingService.id)
        ..setService(serviceId);

      expect(viewModel.dogs[1].priceOverrideText, '20.00');
      expect(viewModel.dogs[0].priceOverrideText, '');
      expect(
        viewModel.buildInput().dogs[1].priceOverride?.amountMinor,
        secondStop.price.amountMinor,
      );
    });

    for (final typed in [_priceText, '']) {
      test('changing the service back keeps the typed "$typed"', () async {
        final viewModel = editing('existing');
        await viewModel.load();
        viewModel
          ..setService(boardingService.id)
          ..setPriceOverrideText(1, typed);

        viewModel.setService(serviceId);

        expect(viewModel.dogs[1].priceOverrideText, typed);
      });
    }

    test('changing the service keeps typed custom prices', () async {
      final viewModel = editing('existing');
      await viewModel.load();
      viewModel
        ..setPriceOverrideText(0, _priceText)
        ..setPriceOverrideText(1, _priceText);

      viewModel.setService(boardingService.id);

      expect(
        [for (final dog in viewModel.dogs) dog.priceOverrideText],
        [_priceText, _priceText],
      );
      expect(
        viewModel.buildInput().dogs[1].priceOverride?.amountMinor,
        _priceMinor,
      );
    });

    test(
      'an unchanged edit resends the saved address ids, never new_address',
      () async {
        final viewModel = editing('existing');
        await viewModel.load();

        expect(await viewModel.submit(), isTrue);

        expect(appointments.updatedIds, ['existing']);
        final dogs = appointments.updated.single.dogs;
        expect(dogs[0].addressId, defaultAddress.id);
        expect(dogs[1].addressId, otherAddress.id);
        expect([for (final dog in dogs) dog.newAddress], [null, null]);
        expect(
          dogs[1].priceOverride?.amountMinor,
          secondStop.price.amountMinor,
        );
        expect(dogs[1].discount?.amountMinor, secondStop.discount.amountMinor);
        expect(appointments.created, isEmpty);
      },
    );

    test('picking another address sends that id', () async {
      final viewModel = editing('existing');
      await viewModel.load();

      viewModel.selectAddress(0, otherAddress.id);

      expect(viewModel.buildInput().dogs[0].addressId, otherAddress.id);
    });

    test('a new address replaces the saved id in the payload', () async {
      final viewModel = editing('existing');
      await viewModel.load();

      viewModel.setNewAddress(0, _newAddress);

      final dog = viewModel.buildInput().dogs[0];
      expect(dog.addressId, isNull);
      expect(dog.newAddress, _newAddress);
    });

    test(
      'an address missing from the customer list is kept as an option',
      () async {
        addresses.addresses = [otherAddress];
        final viewModel = editing('existing');

        await viewModel.load();

        expect(viewModel.dogs[0].addresses, contains(defaultAddress));
        expect(viewModel.dogs[0].addressId, defaultAddress.id);
      },
    );

    test('an overnight appointment keeps its end day', () async {
      appointments.appointments = [
        buildAppointment(
          id: 'existing',
          startAt: _overnightStart,
          length: _overnightLength,
        ),
      ];
      final viewModel = editing('existing');
      await viewModel.load();

      final input = viewModel.buildInput();

      expect(input.startAt, _overnightStart.toUtc());
      expect(input.endAt, _overnightStart.add(_overnightLength).toUtc());
    });

    test('a missing appointment is an error', () async {
      final viewModel = editing('missing');

      await viewModel.load();

      expect(viewModel.status, LoadStatus.error);
      expect(viewModel.failure, ApiFailure.notFound);
    });
  });

  group('preview', () {
    testWidgets('a new appointment sends the whole form once', (tester) async {
      final viewModel = await filled();
      await tester.pump();

      final input = appointments.previewed.last;
      expect(appointments.previewed, hasLength(1));
      expect(input.appointmentId, isNull);
      expect(input.startAt, _day.add(_startTime).toUtc());
      expect(input.endAt, _day.add(_endTime).toUtc());
      expect(input.serviceId, serviceId);
      expect(input.dogs.single.dogId, dogId);
      expect(input.dogs.single.priceOverride, isNull);
      expect(input.dogs.single.discount, isNull);
      expect(viewModel.awaitingPreview, isFalse);
      expect(
        viewModel.quotedPrice(dogId)?.price.amountMinor,
        previewPriceMinor,
      );
      expect(viewModel.preview(dogId)?.billing?.qty.value, previewQty);
    });

    testWidgets('an edited appointment sends its id and amounts', (
      tester,
    ) async {
      appointments.appointments = [
        buildAppointment(
          id: 'existing',
          startAt: _day.add(_startTime),
          dogs: const [secondStop],
        ),
      ];
      final viewModel = editing('existing');

      await viewModel.load();
      await tester.pump();

      final input = appointments.previewed.single;
      expect(input.appointmentId, 'existing');
      expect(
        input.dogs.single.priceOverride?.amountMinor,
        secondStop.price.amountMinor,
      );
      expect(
        input.dogs.single.discount?.amountMinor,
        secondStop.discount.amountMinor,
      );
      expect(
        viewModel.previewDiscount(secondStop.dogId)?.amountMinor,
        secondStop.discount.amountMinor,
      );
    });

    testWidgets('nothing is sent without a service or a dog', (tester) async {
      final viewModel = creating();
      await viewModel.load();
      viewModel.addDogs([_pickedOne]);
      expect(appointments.previewed, isEmpty);
      expect(viewModel.awaitingPreview, isFalse);

      viewModel
        ..removeDog(0)
        ..setService(serviceId);

      expect(appointments.previewed, isEmpty);
    });

    testWidgets('without a start time the day start is sent', (tester) async {
      final viewModel = creating();
      await viewModel.load();
      viewModel.setService(serviceId);
      viewModel.addDogs([_pickedOne]);
      await tester.pump();

      final input = appointments.previewed.single;
      expect(input.startAt, _day.toUtc());
      expect(input.endAt, isNull);
      expect(viewModel.preview(dogId)?.billing, isNull);
    });

    testWidgets('an end that is not after the start is left out', (
      tester,
    ) async {
      final viewModel = await filled();

      viewModel.setEnd(_earlierTime);

      expect(appointments.previewed.last.endAt, isNull);
      expect(appointments.previewed.last.startAt, _day.add(_startTime).toUtc());
    });

    testWidgets('each change of the form sends a new request', (tester) async {
      final viewModel = await filled();
      final changes = [
        () => viewModel.setStart(_earlierTime),
        () => viewModel.setEnd(_overnightStartTime),
        () => viewModel.setDate(addDays(_day, _shiftDays)),
        () => viewModel.setEndDate(addDays(_day, _shiftDays + 1)),
        () => viewModel.setService(boardingService.id),
        () => viewModel.removeDog(0),
      ];
      viewModel.addDogs([_pickedSecond]);
      expect(appointments.previewed, hasLength(_requestsAfterSecondDog));

      for (final change in changes) {
        final before = appointments.previewed.length;
        change();
        expect(appointments.previewed, hasLength(before + 1));
      }
    });

    testWidgets('unchanged inputs are not sent again', (tester) async {
      final viewModel = await filled();

      viewModel
        ..setStart(_startTime)
        ..setEnd(_endTime)
        ..setDate(_day)
        ..setService(serviceId)
        ..setUser(otherUser.id)
        ..selectAddress(0, otherAddress.id);
      await tester.pump(previewDebounce);

      expect(appointments.previewed, hasLength(1));
    });

    testWidgets('typing waits before sending the amounts', (tester) async {
      final viewModel = await filled();

      viewModel.setPriceOverrideText(0, _priceText);
      await tester.pump(previewDebounce ~/ 2);
      viewModel.setDiscountText(0, _discountText);
      await tester.pump(previewDebounce ~/ 2);
      expect(appointments.previewed, hasLength(1));
      expect(viewModel.awaitingPreview, isTrue);

      await tester.pump(previewDebounce);

      expect(appointments.previewed, hasLength(2));
      final dog = appointments.previewed.last.dogs.single;
      expect(dog.priceOverride?.amountMinor, _priceMinor);
      expect(dog.discount?.amountMinor, _discountMinor);
      expect(viewModel.awaitingPreview, isFalse);
    });

    testWidgets('an amount that is not valid yet is left out', (tester) async {
      final viewModel = await filled();

      viewModel
        ..setPriceOverrideText(0, _badAmount)
        ..setDiscountText(0, _badAmount);
      await tester.pump(previewDebounce);

      expect(appointments.previewed, hasLength(1));
      expect(viewModel.awaitingPreview, isFalse);
    });

    testWidgets('an outdated answer is ignored', (tester) async {
      final gate = Completer<void>();
      appointments.previewGates.add(gate);
      final viewModel = await filled();
      expect(viewModel.awaitingPreview, isTrue);
      appointments.previewAmountMinor = _priceMinor;

      viewModel.setService(boardingService.id);
      await tester.pump();
      gate.complete();
      await tester.pump();

      expect(viewModel.quotedPrice(dogId)?.price.amountMinor, _priceMinor);
      expect(viewModel.awaitingPreview, isFalse);
    });

    testWidgets('a price of another service is not quoted while waiting', (
      tester,
    ) async {
      final viewModel = await filled();
      await tester.pump();
      appointments.previewGates.add(Completer<void>());

      viewModel.setService(boardingService.id);

      expect(viewModel.quotedPrice(dogId), isNull);
      expect(viewModel.preview(dogId), isNotNull);
      expect(viewModel.awaitingPreview, isTrue);
    });

    testWidgets('a failed request is tolerated and saving works', (
      tester,
    ) async {
      appointments.previewFailure = ApiFailure.server;

      final viewModel = await filled();
      await tester.pump();

      expect(viewModel.status, LoadStatus.loaded);
      expect(viewModel.preview(dogId), isNull);
      expect(viewModel.quotedPrice(dogId), isNull);
      expect(viewModel.awaitingPreview, isFalse);
      expect(await viewModel.submit(), isTrue);
    });
  });

  group('unit', () {
    const walkByDay = Service(
      id: serviceId,
      name: 'Walk',
      pricing: ServicePricing.daily,
      billingStepMinutes: defaultBillingStepMinutes,
      defaultPrice: Money(amountMinor: walkDefaultPriceMinor, currency: 'EUR'),
    );
    const grooming = Service(
      id: 'service-3',
      name: 'Grooming',
      pricing: ServicePricing.unit,
      billingStepMinutes: defaultBillingStepMinutes,
      defaultPrice: Money(amountMinor: walkDefaultPriceMinor, currency: 'EUR'),
    );

    Future<AppointmentEditorViewModel> loaded(
      WidgetTester tester,
      AppointmentDog saved,
    ) async {
      services.services = [walkByDay, grooming];
      appointments
        ..previewPricing = ServicePricing.daily
        ..previewAppliedPricing = ServicePricing.hourly
        ..appointments = [
          buildAppointment(
            id: 'existing',
            startAt: _day.add(_startTime),
            dogs: [saved],
          ),
        ];
      final viewModel = editing('existing');
      await viewModel.load();
      await tester.pump();
      return viewModel;
    }

    testWidgets('a current answer gives the applied pricing', (tester) async {
      final viewModel = await loaded(tester, secondStop);

      expect(
        viewModel.unitPricing(viewModel.dogs.single),
        ServicePricing.hourly,
      );
      expect(
        viewModel.quotedPrice(secondStop.dogId)?.pricing,
        ServicePricing.daily,
      );
    });

    testWidgets('a custom price keeps the saved pricing only while typed', (
      tester,
    ) async {
      appointments.previewFailure = ApiFailure.server;
      final viewModel = await loaded(tester, secondStop);
      ServicePricing? unit() => viewModel.unitPricing(viewModel.dogs.single);
      expect(unit(), ServicePricing.hourly);

      viewModel.setPriceOverrideText(0, '');
      expect(unit(), ServicePricing.daily);

      viewModel.setPriceOverrideText(0, _priceText);
      expect(unit(), ServicePricing.hourly);

      viewModel.setService(grooming.id);
      expect(unit(), ServicePricing.unit);

      viewModel.setService(serviceId);
      expect(unit(), ServicePricing.hourly);
      await tester.pump(previewDebounce);
    });

    testWidgets('a loaded custom price returns with its service', (
      tester,
    ) async {
      appointments.previewFailure = ApiFailure.server;
      final viewModel = await loaded(tester, secondStop);

      viewModel
        ..setService(grooming.id)
        ..setService(serviceId);

      expect(
        viewModel.unitPricing(viewModel.dogs.single),
        ServicePricing.hourly,
      );
    });

    testWidgets('waiting for an answer falls back to the saved pricing', (
      tester,
    ) async {
      final viewModel = await loaded(tester, secondStop);
      appointments.previewAppliedPricing = ServicePricing.unit;

      viewModel.setPriceOverrideText(0, _priceText);

      expect(viewModel.awaitingPreview, isTrue);
      expect(
        viewModel.unitPricing(viewModel.dogs.single),
        ServicePricing.hourly,
      );
      await tester.pump(previewDebounce);
      expect(viewModel.unitPricing(viewModel.dogs.single), ServicePricing.unit);
    });

    testWidgets('a saved list price keeps its pricing when cleared', (
      tester,
    ) async {
      appointments.previewFailure = ApiFailure.server;
      final viewModel = await loaded(tester, firstStop);

      viewModel
        ..setPriceOverrideText(0, _priceText)
        ..setPriceOverrideText(0, '');

      expect(
        viewModel.unitPricing(viewModel.dogs.single),
        ServicePricing.hourly,
      );
      await tester.pump(previewDebounce);
    });

    testWidgets('a dog added again keeps what was saved', (tester) async {
      appointments.previewFailure = ApiFailure.server;
      final viewModel = await loaded(tester, secondStop);

      viewModel.removeDog(0);
      viewModel.addDogs([_pickedWithoutPhoto]);
      ServicePricing? unit() => viewModel.unitPricing(viewModel.dogs.single);

      expect(viewModel.dogs.single.savedSource, PriceSource.override);
      expect(unit(), ServicePricing.daily);
      viewModel.setPriceOverrideText(0, _priceText);
      expect(unit(), ServicePricing.hourly);
      await tester.pump(previewDebounce);
    });

    testWidgets('an invalid amount is flagged per dog', (tester) async {
      final viewModel = await loaded(tester, secondStop);

      viewModel.setDiscountText(0, _badAmount);
      expect(viewModel.dogs.single.hasInvalidAmount, isTrue);

      viewModel.setDiscountText(0, _discountText);
      expect(viewModel.dogs.single.hasInvalidAmount, isFalse);
      await tester.pump(previewDebounce);
    });
  });

  group('saved price without an answer', () {
    Future<AppointmentEditorViewModel> loaded(
      WidgetTester tester, {
      AppointmentDog saved = firstStop,
    }) async {
      appointments.appointments = [
        buildAppointment(
          id: 'existing',
          startAt: _day.add(_startTime),
          dogs: [saved],
        ),
      ];
      final viewModel = editing('existing');
      await viewModel.load();
      await tester.pump();
      return viewModel;
    }

    void expectSaved(AppointmentEditorViewModel viewModel) {
      final quoted = viewModel.quotedPrice(firstStop.dogId);
      expect(quoted?.price, firstStop.price);
      expect(quoted?.priceSource, firstStop.priceSource);
      expect(quoted?.pricing, firstStop.pricing);
    }

    testWidgets('is quoted on the first load', (tester) async {
      appointments.previewGates.add(Completer<void>());

      final viewModel = await loaded(tester);

      expect(viewModel.awaitingPreview, isTrue);
      expectSaved(viewModel);
    });

    testWidgets('is quoted while waiting after a date change', (tester) async {
      final viewModel = await loaded(tester);
      appointments.previewGates.add(Completer<void>());

      viewModel.setDate(addDays(_day, _shiftDays));

      expect(viewModel.awaitingPreview, isTrue);
      expectSaved(viewModel);
    });

    testWidgets('is quoted after a failure', (tester) async {
      appointments.previewFailure = ApiFailure.server;

      final viewModel = await loaded(tester);

      expect(viewModel.awaitingPreview, isFalse);
      expectSaved(viewModel);
    });

    testWidgets('is not quoted for another service or a new dog', (
      tester,
    ) async {
      appointments.previewFailure = ApiFailure.server;
      final viewModel = await loaded(tester);

      viewModel.addDogs([_pickedSecond]);
      expect(viewModel.quotedPrice(_secondDogId), isNull);
      viewModel.setService(boardingService.id);
      await tester.pump();

      expect(viewModel.quotedPrice(firstStop.dogId), isNull);
    });

    testWidgets('is not quoted for a custom price', (tester) async {
      appointments.previewFailure = ApiFailure.server;

      final viewModel = await loaded(tester, saved: secondStop);

      expect(viewModel.quotedPrice(secondStop.dogId), isNull);
    });
  });
}
