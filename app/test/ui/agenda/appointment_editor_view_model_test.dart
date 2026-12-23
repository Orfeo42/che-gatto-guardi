import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/ui/agenda/appointment_editor_view_model.dart';
import 'package:che_gatto_guardi/ui/core/calendar.dart';
import 'package:che_gatto_guardi/ui/core/load_status.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_repositories.dart';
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
const _newAddress = AppointmentDogInputNewAddress(
  label: 'Park',
  street: 'Via Verde 3',
  city: 'Roma',
  zip: '00100',
);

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
    today: _day,
  );

  AppointmentEditorViewModel editing(String id) => AppointmentEditorViewModel(
    id,
    appointments,
    services,
    users,
    addresses,
    currency: testCurrency,
    today: _day,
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
    await viewModel.addDog(customerOne, dogOne);
    return viewModel;
  }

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

    test('addDog preselects the default address', () async {
      final viewModel = await filled();

      final dog = viewModel.dogs.single;
      expect(dog.dogName, 'Rex');
      expect(dog.customerName, 'Mario Rossi');
      expect(dog.addresses, [defaultAddress, otherAddress]);
      expect(dog.addressId, defaultAddress.id);
    });

    test('the same dog is not added twice', () async {
      final viewModel = await filled();

      await viewModel.addDog(customerOne, dogOne);

      expect(viewModel.dogs, hasLength(1));
    });

    test('a failing address load leaves the dogs untouched', () async {
      final viewModel = await filled();
      addresses.failure = ApiFailure.server;

      await expectLater(
        viewModel.addDog(customerTwo, _secondDog),
        throwsA(isA<ApiException>()),
      );

      expect(viewModel.dogs, hasLength(1));
    });

    test('a customer without addresses has no address selected', () async {
      final viewModel = creating();
      await viewModel.load();
      addresses.addresses = [];

      await viewModel.addDog(customerOne, dogOne);

      expect(viewModel.dogs.single.addressId, isNull);
    });

    test(
      'buildInput sends UTC times, stop order and the chosen address',
      () async {
        final viewModel = await filled();
        await viewModel.addDog(customerTwo, _secondDog);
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
      await viewModel.addDog(customerTwo, _secondDog);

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
      await viewModel.addDog(customerTwo, _secondDog);

      viewModel.removeDog(0);

      final dog = viewModel.buildInput().dogs.single;
      expect(dog.dogId, _secondDogId);
      expect(dog.stopOrder, _firstStopOrder);
    });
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

      addresses.addresses = [];
      await viewModel.addDog(customerOne, dogOne);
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
      expect(viewModel.savedDog(dogId)?.price, firstStop.price);
    });

    test('a saved price is kept only for list and default sources', () async {
      final viewModel = editing('existing');

      await viewModel.load();

      expect(viewModel.savedDog(dogId)?.price, firstStop.price);
      expect(viewModel.savedDog(secondStop.dogId), isNull);
    });

    test(
      'an amount uses the saved pricing while the service is unchanged',
      () async {
        appointments.appointments = [
          buildAppointment(
            id: 'existing',
            startAt: startAt,
            dogs: [secondStop.copyWith(pricing: ServicePricing.daily)],
          ),
        ];
        final viewModel = editing('existing');
        await viewModel.load();

        expect(viewModel.amountPricing(secondStop.dogId), ServicePricing.daily);

        viewModel.setService(boardingService.id);
        expect(
          viewModel.amountPricing(secondStop.dogId),
          boardingService.pricing,
        );

        viewModel.setService(serviceId);
        expect(viewModel.amountPricing(secondStop.dogId), ServicePricing.daily);
      },
    );

    test('an added dog uses the pricing of the selected service', () async {
      final viewModel = creating();
      await viewModel.load();
      await viewModel.addDog(customerOne, dogOne);

      expect(viewModel.amountPricing(dogId), isNull);

      viewModel.setService(serviceId);
      expect(viewModel.amountPricing(dogId), walkService.pricing);
    });

    test('changing the service clears loaded custom prices', () async {
      final viewModel = editing('existing');
      await viewModel.load();

      viewModel.setService(boardingService.id);

      expect(viewModel.dogs[1].priceOverrideText, '');
      expect(viewModel.dogs[1].priceOverrideRevision, 1);
      expect(viewModel.buildInput().dogs[1].priceOverride, isNull);
      expect(viewModel.savedDog(dogId), isNull);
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
}
