import 'dart:convert';
import 'dart:typed_data';

import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/data/customer_repository.dart';
import 'package:che_gatto_guardi/data/dog_repository.dart';
import 'package:che_gatto_guardi/data/paging.dart';
import 'package:che_gatto_guardi/data/price_repository.dart';
import 'package:che_gatto_guardi/data/service_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'recording_adapter.dart';

const _customerBody = {
  'id': 'c1',
  'name': 'Mario',
  'phone': null,
  'email': null,
  'notes': null,
};
const _dogBody = {
  'id': 'd1',
  'customer_id': 'c1',
  'name': 'Rex',
  'breed': null,
  'notes': null,
  'photo_url': null,
};
const _photoFileName = 'rex.jpg';
const _photoBytes = [1, 2, 3];
const _searchQuery = 'mar';
const _secondPageOffset = 50;
const _photoPath = '/api/v1/dogs/d1/photo?v=abc';
const _webPage = 'https://gatto.example/app/';
const _webApiBase = '/api/v1';
const _androidPage = 'file:///';
const _androidApiBase = 'http://10.0.2.2:8080/api/v1';
const _webPhotoUrl = 'https://gatto.example/api/v1/dogs/d1/photo?v=abc';
const _androidPhotoUrl = 'http://10.0.2.2:8080/api/v1/dogs/d1/photo?v=abc';

const _statusFailures = {
  400: ApiFailure.validation,
  404: ApiFailure.notFound,
  409: ApiFailure.conflict,
  413: ApiFailure.tooLarge,
  415: ApiFailure.unsupportedMedia,
  422: ApiFailure.invalid,
  500: ApiFailure.server,
  503: ApiFailure.server,
  401: ApiFailure.server,
};

void main() {
  group('status to failure mapping', () {
    for (final entry in _statusFailures.entries) {
      test('${entry.key} maps to ${entry.value}', () async {
        final repository = ApiCustomerRepository(
          CustomersClient(
            dioWith(RecordingAdapter(status: entry.key, body: '{}')),
          ),
        );

        await expectLater(
          repository.get('c1'),
          throwsA(
            isA<ApiException>().having(
              (error) => error.failure,
              'failure',
              entry.value,
            ),
          ),
        );
      });
    }

    test('no response maps to network', () async {
      final adapter = RecordingAdapter(
        error: DioException.connectionError(
          requestOptions: RequestOptions(),
          reason: 'unreachable',
        ),
      );
      final repository = ApiServiceRepository(ServicesClient(dioWith(adapter)));

      await expectLater(
        repository.list(),
        throwsA(
          isA<ApiException>().having(
            (error) => error.failure,
            'failure',
            ApiFailure.network,
          ),
        ),
      );
    });

    test('a failing delete maps too', () async {
      final repository = ApiPriceRepository(
        PricesClient(dioWith(RecordingAdapter(status: 409))),
      );

      await expectLater(
        repository.delete('d1', 'p1'),
        throwsA(
          isA<ApiException>().having(
            (error) => error.failure,
            'failure',
            ApiFailure.conflict,
          ),
        ),
      );
    });
  });

  group('customers', () {
    test('list sends the query and the offset', () async {
      final adapter = RecordingAdapter(
        body: jsonEncode({
          'items': [_customerBody],
          'total': 1,
        }),
      );
      final repository = ApiCustomerRepository(
        CustomersClient(dioWith(adapter)),
      );

      final result = await repository.list(
        query: _searchQuery,
        offset: _secondPageOffset,
      );

      expect(result.items.single.name, 'Mario');
      final parameters = adapter.requests.single.queryParameters;
      expect(parameters['q'], _searchQuery);
      expect(parameters['offset'], _secondPageOffset);
      expect(parameters['limit'], customerPageSize);
    });
  });

  group('dogs', () {
    test('photo upload sends a multipart body with the photo field', () async {
      final adapter = RecordingAdapter(body: jsonEncode(_dogBody));
      final repository = ApiDogRepository(
        DogsClient(dioWith(adapter)),
        Uri.parse(baseUrl),
      );

      await repository.putPhoto(
        'd1',
        Uint8List.fromList(_photoBytes),
        _photoFileName,
      );

      final request = adapter.requests.single;
      expect(request.method, 'PUT');
      expect(request.path, '/dogs/d1/photo');
      final form = request.data as FormData;
      expect(form.files.single.key, 'photo');
      expect(form.files.single.value.filename, _photoFileName);
    });

    test('list requests the maximum page size', () async {
      final adapter = RecordingAdapter(
        body: jsonEncode({
          'items': [_dogBody],
          'total': 1,
        }),
      );
      final repository = ApiDogRepository(
        DogsClient(dioWith(adapter)),
        Uri.parse(baseUrl),
      );

      final dogs = await repository.listByCustomer('c1');

      expect(dogs.single.name, 'Rex');
      expect(adapter.requests.single.queryParameters['limit'], maxPageSize);
    });

    test('search sends the query and page and resolves photos', () async {
      final adapter = RecordingAdapter(
        body: jsonEncode({
          'items': [
            {
              'dog': {..._dogBody, 'photo_url': _photoPath},
              'customer_name': 'Mario',
            },
          ],
          'total': _secondPageOffset,
        }),
      );
      final repository = ApiDogRepository(
        DogsClient(dioWith(adapter)),
        Uri.parse(_androidApiBase),
      );

      final page = await repository.search(
        query: _searchQuery,
        offset: _secondPageOffset,
      );

      expect(page.total, _secondPageOffset);
      expect(page.items.single.customerName, 'Mario');
      expect(page.items.single.dog.photoUrl, _androidPhotoUrl);
      final request = adapter.requests.single;
      expect(request.path, '/dogs');
      expect(request.queryParameters['q'], _searchQuery);
      expect(request.queryParameters['offset'], _secondPageOffset);
      expect(request.queryParameters['limit'], dogPageSize);
    });

    test('a failing search is an ApiException', () async {
      final repository = ApiDogRepository(
        DogsClient(dioWith(RecordingAdapter(body: 'not json'))),
        Uri.parse(baseUrl),
      );

      await expectLater(repository.search(), throwsA(isA<ApiException>()));
    });

    test('a photo path resolves against a relative web base', () async {
      final adapter = RecordingAdapter(
        body: jsonEncode({..._dogBody, 'photo_url': _photoPath}),
      );
      final repository = ApiDogRepository(
        DogsClient(dioWith(adapter)),
        Uri.parse(_webPage).resolve(_webApiBase),
      );

      final dog = await repository.get('d1');

      expect(dog.photoUrl, _webPhotoUrl);
    });

    test('a photo path resolves against an absolute Android base', () async {
      final adapter = RecordingAdapter(
        body: jsonEncode({..._dogBody, 'photo_url': _photoPath}),
      );
      final repository = ApiDogRepository(
        DogsClient(dioWith(adapter)),
        Uri.parse(_androidPage).resolve(_androidApiBase),
      );

      final dog = await repository.get('d1');

      expect(dog.photoUrl, _androidPhotoUrl);
    });

    test('a dog without a photo keeps no URL', () async {
      final adapter = RecordingAdapter(body: jsonEncode(_dogBody));
      final repository = ApiDogRepository(
        DogsClient(dioWith(adapter)),
        Uri.parse(baseUrl),
      );

      final dog = await repository.get('d1');

      expect(dog.photoUrl, isNull);
    });

    test('list, create, update and upload resolve the photo path', () async {
      final dogBody = {..._dogBody, 'photo_url': _photoPath};
      final adapter = RecordingAdapter(
        bodies: [
          jsonEncode({
            'items': [dogBody],
            'total': 1,
          }),
          jsonEncode(dogBody),
          jsonEncode(dogBody),
          jsonEncode(dogBody),
        ],
      );
      final repository = ApiDogRepository(
        DogsClient(dioWith(adapter)),
        Uri.parse(_androidApiBase),
      );
      const input = DogInput(name: 'Rex');

      final listed = await repository.listByCustomer('c1');
      final created = await repository.create('c1', input);
      final updated = await repository.update('d1', input);
      final uploaded = await repository.putPhoto(
        'd1',
        Uint8List.fromList(_photoBytes),
        _photoFileName,
      );

      expect(listed.single.photoUrl, _androidPhotoUrl);
      expect(created.photoUrl, _androidPhotoUrl);
      expect(updated.photoUrl, _androidPhotoUrl);
      expect(uploaded.photoUrl, _androidPhotoUrl);
    });
  });
}
