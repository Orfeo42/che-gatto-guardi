import 'dart:typed_data';

import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/ui/core/limits.dart';
import 'package:che_gatto_guardi/ui/core/load_status.dart';
import 'package:che_gatto_guardi/ui/dogs/dog_detail_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_repositories.dart';
import '../../fake_settings_repository.dart';

void main() {
  late FakeRepositories fakes;
  late DogDetailViewModel viewModel;

  setUp(() {
    fakes = FakeRepositories();
    viewModel = DogDetailViewModel(
      dogId,
      fakes.dogs,
      fakes.prices,
      fakes.services,
      testCurrency,
    );
  });

  test('load fills dog, prices and services', () async {
    await viewModel.load();

    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.dog, dogOne);
    expect(viewModel.services, [walkService, boardingService]);
  });

  test('prices are sorted by service name then newest first', () async {
    fakes.prices.prices = [
      walkPrice,
      const DogPrice(
        id: 'boarding',
        dogId: dogId,
        serviceId: 'service-2',
        price: Money(amountMinor: 3000, currency: 'EUR'),
        validFrom: '2026-02-01',
      ),
      laterWalkPrice,
    ];

    await viewModel.load();

    expect(viewModel.prices.map((price) => price.id), [
      'boarding',
      'price-2',
      priceId,
    ]);
  });

  test('currency comes from existing prices, else the default', () async {
    fakes.prices.prices = [];
    await viewModel.load();
    expect(viewModel.currency, testCurrency);

    fakes.prices.prices = [
      const DogPrice(
        id: 'p',
        dogId: dogId,
        serviceId: serviceId,
        price: Money(amountMinor: 1, currency: 'USD'),
        validFrom: '2026-01-01',
      ),
    ];
    await viewModel.load();
    expect(viewModel.currency, 'USD');
  });

  test('load failure keeps the failure kind', () async {
    fakes.prices.failure = ApiFailure.server;

    await viewModel.load();

    expect(viewModel.status, LoadStatus.error);
    expect(viewModel.failure, ApiFailure.server);
  });

  test('update stores the returned dog', () async {
    await viewModel.load();

    await viewModel.update(const DogInput(name: 'Rex'));

    expect(fakes.dogs.updated.single.name, 'Rex');
  });

  test('delete deletes', () async {
    await viewModel.delete();

    expect(fakes.dogs.deleted, [dogId]);
  });

  test('putPhoto uploads the file', () async {
    await viewModel.load();

    await viewModel.putPhoto(Uint8List.fromList([1]), 'rex.jpg');

    expect(fakes.dogs.uploads, ['rex.jpg']);
  });

  test('putPhoto rejects a photo over the limit locally', () async {
    await viewModel.load();

    await expectLater(
      viewModel.putPhoto(Uint8List(maxPhotoBytes + 1), 'big.jpg'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.failure,
          'failure',
          ApiFailure.tooLarge,
        ),
      ),
    );
    expect(fakes.dogs.uploads, isEmpty);
  });

  test('putPhoto failure throws', () async {
    await viewModel.load();
    fakes.dogs.failure = ApiFailure.unsupportedMedia;

    expect(
      viewModel.putPhoto(Uint8List.fromList([1]), 'x.gif'),
      throwsA(isA<ApiException>()),
    );
  });

  test('deletePhoto removes the photo', () async {
    await viewModel.load();

    await viewModel.deletePhoto();

    expect(fakes.dogs.photoDeletions, 1);
    expect(viewModel.dog!.photoUrl, isNull);
  });

  test('addPrice creates and reloads', () async {
    await viewModel.load();
    const input = DogPriceInput(
      serviceId: serviceId,
      price: Money(amountMinor: 100, currency: 'EUR'),
      validFrom: '2026-03-01',
    );

    await viewModel.addPrice(input);

    expect(fakes.prices.created.single, input);
  });

  test('deletePrice deletes', () async {
    await viewModel.load();

    await viewModel.deletePrice(walkPrice);

    expect(fakes.prices.deleted, [priceId]);
  });

  test('deletePrice failure throws', () async {
    await viewModel.load();
    fakes.prices.failure = ApiFailure.notFound;

    expect(viewModel.deletePrice(walkPrice), throwsA(isA<ApiException>()));
  });

  test('a failed reload after deletePhoto keeps the loaded data', () async {
    await viewModel.load();
    fakes.prices.failure = ApiFailure.network;

    await viewModel.deletePhoto();

    expect(fakes.dogs.photoDeletions, 1);
    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.dog, dogOne);
    expect(viewModel.reloadFailure, ApiFailure.network);
  });

  test('a failed reload after addPrice does not throw', () async {
    await viewModel.load();
    fakes.services.listFailure = ApiFailure.server;
    const input = DogPriceInput(
      serviceId: serviceId,
      price: Money(amountMinor: 100, currency: 'EUR'),
      validFrom: '2026-03-01',
    );

    await viewModel.addPrice(input);

    expect(fakes.prices.created.single, input);
    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.prices, hasLength(2));
    expect(viewModel.reloadFailure, ApiFailure.server);
  });
}
