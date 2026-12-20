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
      final repository = ApiDogRepository(DogsClient(dioWith(adapter)));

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
      final repository = ApiDogRepository(DogsClient(dioWith(adapter)));

      final dogs = await repository.listByCustomer('c1');

      expect(dogs.single.name, 'Rex');
      expect(adapter.requests.single.queryParameters['limit'], maxPageSize);
    });
  });
}
