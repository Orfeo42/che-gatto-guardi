import 'dart:convert';

import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/data/appointment_repository.dart';
import 'package:che_gatto_guardi/data/paging.dart';
import 'package:flutter_test/flutter_test.dart';

import 'recording_adapter.dart';

const _testCurrency = 'EUR';
const _appointmentId = 'a1';
const _firstPageSize = 2;
const _total = 3;
const _lyingTotal = 500;
const _stopOrder = 1;
const _priceMinor = 1800;
const _discountMinor = 250;

final _start = DateTime.utc(2026, 12, 21, 9, 30);
final _end = DateTime.utc(2026, 12, 21, 10, 30);

const _addressBody = {
  'id': 'address-1',
  'customer_id': 'c1',
  'label': 'Home',
  'street': 'Via Roma 1',
  'city': 'Milano',
  'zip': '20100',
  'notes': null,
  'is_default': true,
};

Map<String, Object?> _appointmentBody(String id) => {
  'id': id,
  'start_at': _start.toIso8601String(),
  'end_at': _end.toIso8601String(),
  'service_id': 's1',
  'user_id': 'u1',
  'status': 'scheduled',
  'done_at': null,
  'done_by': null,
  'calendar_sync_status': 'pending',
  'route_url': 'https://maps.example.com/route',
  'dogs': [
    {
      'dog_id': 'd1',
      'dog_name': 'Rex',
      'customer_id': 'c1',
      'customer_name': 'Mario',
      'address': _addressBody,
      'stop_order': _stopOrder,
      'price': {'amount_minor': _priceMinor, 'currency': _testCurrency},
      'price_source': 'default',
      'pricing': 'daily',
      'discount': {'amount_minor': 0, 'currency': 'EUR'},
    },
  ],
};

String _page(List<String> ids, int total) => jsonEncode({
  'items': [for (final id in ids) _appointmentBody(id)],
  'total': total,
});

ApiAppointmentRepository _repository(RecordingAdapter adapter) =>
    ApiAppointmentRepository(AppointmentsClient(dioWith(adapter)));

Map<String, Object?> _requestBody(RecordingAdapter adapter) =>
    jsonDecode(jsonEncode(adapter.requests.single.data))
        as Map<String, Object?>;

void main() {
  group('list', () {
    test('sends the range in UTC, the filters and the page size', () async {
      final adapter = RecordingAdapter(body: _page(['a1'], 1));

      final result = await _repository(adapter).list(
        from: _start.toLocal(),
        to: _end.toLocal(),
        userId: 'u1',
        status: AppointmentStatus.noShow,
        customerId: 'c1',
      );

      expect(result.single.id, 'a1');
      final request = adapter.requests.single;
      expect(request.method, 'GET');
      expect(request.path, '/appointments');
      expect(request.queryParameters, {
        'limit': maxPageSize,
        'offset': 0,
        'from': _start.toIso8601String(),
        'to': _end.toIso8601String(),
        'user_id': 'u1',
        'status': 'no_show',
        'customer_id': 'c1',
      });
    });

    test('omits the filters that are not set', () async {
      final adapter = RecordingAdapter(body: _page([], 0));

      await _repository(adapter).list();

      expect(adapter.requests.single.queryParameters, {
        'limit': maxPageSize,
        'offset': 0,
      });
    });

    test('pages through every result up to the total', () async {
      final adapter = RecordingAdapter(
        bodies: [
          _page(['a1', 'a2'], _total),
          _page(['a3'], _total),
        ],
      );

      final result = await _repository(adapter).list();

      expect(
        [for (final appointment in result) appointment.id],
        ['a1', 'a2', 'a3'],
      );
      expect(
        [
          for (final request in adapter.requests)
            request.queryParameters['offset'],
        ],
        [0, _firstPageSize],
      );
    });

    test('stops on an empty page even when the total is larger', () async {
      final adapter = RecordingAdapter(
        bodies: [
          _page(['a1'], _lyingTotal),
          _page([], _lyingTotal),
        ],
      );

      final result = await _repository(adapter).list();

      expect(result, hasLength(1));
      expect(adapter.requests, hasLength(2));
    });
  });

  group('preview', () {
    final input = AppointmentPreviewInput(
      appointmentId: _appointmentId,
      startAt: _start,
      serviceId: 's1',
      dogs: const [
        AppointmentPreviewDogInput(
          dogId: 'd1',
          discount: Money(amountMinor: _discountMinor, currency: _testCurrency),
        ),
      ],
    );

    test('posts the editor data and reads the prices', () async {
      const price = {
        'price': {'amount_minor': _priceMinor, 'currency': _testCurrency},
        'price_source': 'default',
        'pricing': 'daily',
      };
      final adapter = RecordingAdapter(
        body: jsonEncode({
          'dogs': [
            {
              'dog_id': 'd1',
              'applied': price,
              'without_override': price,
              'billing': null,
            },
          ],
        }),
      );

      final preview = await _repository(adapter).preview(input);

      expect(preview.dogs.single.applied.price.amountMinor, _priceMinor);
      expect(preview.dogs.single.billing, isNull);
      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/appointments/preview');
      final body = _requestBody(adapter);
      expect(body['appointment_id'], _appointmentId);
      expect(body['start_at'], _start.toIso8601String());
      expect(body.containsKey('end_at'), isFalse);
      final dog = (body['dogs'] as List).single as Map<String, Object?>;
      expect(dog.containsKey('price_override'), isFalse);
      expect(dog['discount'], {
        'amount_minor': _discountMinor,
        'currency': _testCurrency,
      });
    });

    test('a failure is mapped', () async {
      final adapter = RecordingAdapter(status: 404);

      await expectLater(
        _repository(adapter).preview(input),
        throwsA(isA<ApiException>()),
      );
    });
  });

  group('writes', () {
    final input = AppointmentInput(
      startAt: _start,
      endAt: _end,
      serviceId: 's1',
      userId: 'u1',
      dogs: [
        const AppointmentDogInput(
          dogId: 'd1',
          stopOrder: _stopOrder,
          addressId: 'address-1',
          priceOverride: AppointmentDogInputPriceOverride(
            amountMinor: _priceMinor,
            currency: _testCurrency,
          ),
          discount: Money(amountMinor: _discountMinor, currency: _testCurrency),
        ),
      ],
    );

    test('create posts UTC times and the existing address id only', () async {
      final adapter = RecordingAdapter(
        body: jsonEncode(_appointmentBody(_appointmentId)),
      );

      await _repository(adapter).create(input);

      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/appointments');
      final body = _requestBody(adapter);
      expect(body['start_at'], _start.toIso8601String());
      expect(body['end_at'], _end.toIso8601String());
      expect(body['service_id'], 's1');
      expect(body['user_id'], 'u1');
      final dog = (body['dogs'] as List).single as Map<String, Object?>;
      expect(dog['dog_id'], 'd1');
      expect(dog['stop_order'], _stopOrder);
      expect(dog['address_id'], 'address-1');
      expect(dog.containsKey('new_address'), isFalse);
      expect(dog['price_override'], {
        'amount_minor': _priceMinor,
        'currency': _testCurrency,
      });
      expect(dog['discount'], {
        'amount_minor': _discountMinor,
        'currency': _testCurrency,
      });
    });

    test('a new address is sent without an address id', () async {
      final adapter = RecordingAdapter(
        body: jsonEncode(_appointmentBody(_appointmentId)),
      );
      final withNewAddress = AppointmentInput(
        startAt: _start,
        endAt: _end,
        serviceId: 's1',
        userId: 'u1',
        dogs: [
          const AppointmentDogInput(
            dogId: 'd1',
            stopOrder: _stopOrder,
            newAddress: AppointmentDogInputNewAddress(
              label: 'Office',
              street: 'Via Po 2',
              city: 'Torino',
              zip: '10100',
            ),
          ),
        ],
      );

      await _repository(adapter).create(withNewAddress);

      final dog =
          (_requestBody(adapter)['dogs'] as List).single
              as Map<String, Object?>;
      expect(dog.containsKey('address_id'), isFalse);
      expect((dog['new_address'] as Map)['label'], 'Office');
    });

    test('update puts the body on the appointment', () async {
      final adapter = RecordingAdapter(
        body: jsonEncode(_appointmentBody(_appointmentId)),
      );

      await _repository(adapter).update(_appointmentId, input);

      final request = adapter.requests.single;
      expect(request.method, 'PUT');
      expect(request.path, '/appointments/$_appointmentId');
      final dog =
          (_requestBody(adapter)['dogs'] as List).single
              as Map<String, Object?>;
      expect(dog['address_id'], 'address-1');
      expect(dog.containsKey('new_address'), isFalse);
    });

    test('get reads the appointment', () async {
      final adapter = RecordingAdapter(
        body: jsonEncode(_appointmentBody(_appointmentId)),
      );

      final appointment = await _repository(adapter).get(_appointmentId);

      expect(adapter.requests.single.method, 'GET');
      expect(adapter.requests.single.path, '/appointments/$_appointmentId');
      expect(appointment.dogs.single.address.id, 'address-1');
    });

    final actions =
        <
          String,
          (String, Future<Appointment> Function(ApiAppointmentRepository))
        >{
          'cancel': (
            'cancel',
            (repository) => repository.cancel(_appointmentId),
          ),
          'done': ('done', (repository) => repository.done(_appointmentId)),
          'no-show': (
            'no-show',
            (repository) => repository.noShow(_appointmentId),
          ),
          'reopen': (
            'reopen',
            (repository) => repository.reopen(_appointmentId),
          ),
        };
    for (final entry in actions.entries) {
      test('${entry.key} posts to its own path', () async {
        final adapter = RecordingAdapter(
          body: jsonEncode(_appointmentBody(_appointmentId)),
        );

        await entry.value.$2(_repository(adapter));

        final request = adapter.requests.single;
        expect(request.method, 'POST');
        expect(request.path, '/appointments/$_appointmentId/${entry.value.$1}');
      });
    }

    test('a conflict maps to the conflict failure', () async {
      final adapter = RecordingAdapter(status: 409);

      await expectLater(
        _repository(adapter).reopen(_appointmentId),
        throwsA(
          isA<ApiException>().having(
            (error) => error.failure,
            'failure',
            ApiFailure.conflict,
          ),
        ),
      );
    });

    test('a failing list maps to a failure', () async {
      await expectLater(
        _repository(RecordingAdapter(status: 500)).list(),
        throwsA(isA<ApiException>()),
      );
    });
  });
}
