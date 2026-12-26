import 'dart:convert';

import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/data/invoice_repository.dart';
import 'package:che_gatto_guardi/data/paging.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'recording_adapter.dart';

const _currency = 'EUR';
const _invoiceId = 'i1';
const _rowId = 'r1';
const _customerId = 'c1';
const _appointmentId = 'a1';
const _firstPageSize = 2;
const _total = 3;
const _lyingTotal = 500;
const _basisPoints = 1250;
const _amountMinor = 700;
const _rowDiscountMinor = 300;
const _noMoney = 0;
const _reason = 'loyal customer';

const _expectedTotal = Money(amountMinor: _amountMinor, currency: _currency);

Map<String, Object?> _money(int amountMinor) => {
  'amount_minor': amountMinor,
  'currency': _currency,
};

Map<String, Object?> _invoiceBody(String id) => {
  'id': id,
  'customer_id': _customerId,
  'period_from': '2026-11-01',
  'period_to': '2026-11-30',
  'subtotal': _money(2500),
  'discount_reason': null,
  'total': _money(2500),
  'status': 'draft',
  'created_at': DateTime.utc(2026, 12).toIso8601String(),
  'sent_at': null,
  'paid_at': null,
  'rows': [
    {
      'id': _rowId,
      'appointment_id': 'a1',
      'dog_id': 'd1',
      'service_date': '2026-11-10',
      'service_name': 'Walk',
      'pricing': 'hourly',
      'qty': '1.25',
      'unit_price': _money(2000),
      'price_source': 'list',
      'discount': null,
      'amount': _money(2500),
    },
  ],
};

String _page(List<String> ids, int total) => jsonEncode({
  'items': [for (final id in ids) _invoiceBody(id)],
  'total': total,
});

ApiInvoiceRepository _repository(RecordingAdapter adapter) =>
    ApiInvoiceRepository(InvoicesClient(dioWith(adapter)));

Map<String, Object?> _requestBody(RecordingAdapter adapter) =>
    jsonDecode(jsonEncode(adapter.requests.single.data))
        as Map<String, Object?>;

RecordingAdapter _invoiceAdapter() =>
    RecordingAdapter(body: jsonEncode(_invoiceBody(_invoiceId)));

void main() {
  group('list', () {
    test('sends the filters and the page size', () async {
      final adapter = RecordingAdapter(body: _page([_invoiceId], 1));

      final result = await _repository(adapter)
          .list(customerId: _customerId, status: InvoiceStatus.sent);

      expect(result.single.id, _invoiceId);
      final request = adapter.requests.single;
      expect(request.method, 'GET');
      expect(request.path, '/invoices');
      expect(request.queryParameters, {
        'limit': maxPageSize,
        'offset': 0,
        'customer_id': _customerId,
        'status': 'sent',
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
          _page(['i1', 'i2'], _total),
          _page(['i3'], _total),
        ],
      );

      final result = await _repository(adapter).list();

      expect([for (final invoice in result) invoice.id], ['i1', 'i2', 'i3']);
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
          _page(['i1'], _lyingTotal),
          _page([], _lyingTotal),
        ],
      );

      final result = await _repository(adapter).list();

      expect(result, hasLength(1));
      expect(adapter.requests, hasLength(2));
    });
  });

  group('requests', () {
    test('get reads the invoice', () async {
      final adapter = _invoiceAdapter();

      final invoice = await _repository(adapter).get(_invoiceId);

      expect(adapter.requests.single.method, 'GET');
      expect(adapter.requests.single.path, '/invoices/$_invoiceId');
      expect(invoice.rows.single.qty.value, '1.25');
    });

    test('generate posts the customer and the appointments', () async {
      final adapter = _invoiceAdapter();

      await _repository(adapter).generate(
        const InvoiceGenerateInput(
          customerId: _customerId,
          appointmentIds: [_appointmentId],
          expectedTotal: _expectedTotal,
        ),
      );

      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/invoices');
      expect(_requestBody(adapter), {
        'customer_id': _customerId,
        'appointment_ids': [_appointmentId],
        'expected_total': _money(_amountMinor),
      });
    });

    test('update patches a percent discount in basis points', () async {
      final adapter = _invoiceAdapter();

      await _repository(adapter).update(
        _invoiceId,
        InvoiceUpdateInput(
          discount: Discount.asPercentDiscount(basisPoints: _basisPoints),
          discountReason: _reason,
        ),
      );

      final request = adapter.requests.single;
      expect(request.method, 'PATCH');
      expect(request.path, '/invoices/$_invoiceId');
      expect(_requestBody(adapter), {
        'discount': {'kind': 'percent', 'basis_points': _basisPoints},
        'discount_reason': _reason,
      });
    });

    test('update patches an amount discount', () async {
      final adapter = _invoiceAdapter();

      await _repository(adapter).update(
        _invoiceId,
        InvoiceUpdateInput(
          discount: Discount.asAmountDiscount(
            amount: const Money(amountMinor: _amountMinor, currency: _currency),
          ),
        ),
      );

      expect(_requestBody(adapter), {
        'discount': {'kind': 'amount', 'amount': _money(_amountMinor)},
      });
    });

    test('update patches a zero discount to remove it', () async {
      final adapter = _invoiceAdapter();

      await _repository(adapter).update(
        _invoiceId,
        InvoiceUpdateInput(
          discount: Discount.asPercentDiscount(basisPoints: _noMoney),
          discountReason: '',
        ),
      );

      expect(_requestBody(adapter), {
        'discount': {'kind': 'percent', 'basis_points': _noMoney},
        'discount_reason': '',
      });
    });

    test('update patches row discounts', () async {
      final adapter = _invoiceAdapter();

      await _repository(adapter).update(
        _invoiceId,
        const InvoiceUpdateInput(
          rowDiscounts: [
            RowDiscountInput(
              rowId: _rowId,
              discount: Money(
                amountMinor: _rowDiscountMinor,
                currency: _currency,
              ),
            ),
          ],
        ),
      );

      expect(_requestBody(adapter), {
        'row_discounts': [
          {'row_id': _rowId, 'discount': _money(_rowDiscountMinor)},
        ],
      });
    });

    test('send and pay post to their own paths', () async {
      final sendAdapter = _invoiceAdapter();
      final payAdapter = _invoiceAdapter();

      await _repository(sendAdapter).send(_invoiceId);
      await _repository(payAdapter).pay(_invoiceId);

      expect(sendAdapter.requests.single.method, 'POST');
      expect(sendAdapter.requests.single.path, '/invoices/$_invoiceId/send');
      expect(payAdapter.requests.single.method, 'POST');
      expect(payAdapter.requests.single.path, '/invoices/$_invoiceId/pay');
    });

    test('delete removes the invoice', () async {
      final adapter = RecordingAdapter(status: 204, body: '');

      await _repository(adapter).delete(_invoiceId);

      expect(adapter.requests.single.method, 'DELETE');
      expect(adapter.requests.single.path, '/invoices/$_invoiceId');
    });

    test('deleteRow removes the row and returns the invoice', () async {
      final adapter = _invoiceAdapter();

      final invoice = await _repository(adapter).deleteRow(_invoiceId, _rowId);

      expect(adapter.requests.single.method, 'DELETE');
      expect(
        adapter.requests.single.path,
        '/invoices/$_invoiceId/rows/$_rowId',
      );
      expect(invoice.id, _invoiceId);
    });
  });

  group('failures', () {
    test('a conflict maps to the conflict failure', () async {
      await expectLater(
        _repository(RecordingAdapter(status: 409)).send(_invoiceId),
        throwsA(
          isA<ApiException>().having(
            (error) => error.failure,
            'failure',
            ApiFailure.conflict,
          ),
        ),
      );
    });

    test('a refused generation keeps the problem code', () async {
      final adapter = RecordingAdapter(
        status: 409,
        body: jsonEncode({
          'type': 'about:blank',
          'title': 'Conflict',
          'status': 409,
          'code': 'appointment_not_billable',
        }),
      );

      await expectLater(
        _repository(adapter).generate(
          const InvoiceGenerateInput(
            customerId: _customerId,
            appointmentIds: [_appointmentId],
            expectedTotal: _expectedTotal,
          ),
        ),
        throwsA(
          isA<ApiException>()
              .having((error) => error.failure, 'failure', ApiFailure.conflict)
              .having(
                (error) => error.code,
                'code',
                ProblemCode.appointmentNotBillable,
              ),
        ),
      );
    });
  });

  group('billable', () {
    test('lists the customers with something to bill', () async {
      final adapter = RecordingAdapter(
        body: jsonEncode({
          'items': [
            {
              'customer_id': _customerId,
              'customer_name': 'Mario Rossi',
              'dog_names': ['Rex'],
              'appointment_count': 1,
              'first_service_date': '2026-11-10',
              'last_service_date': '2026-11-10',
              'total': null,
            },
          ],
        }),
      );

      final customers = await _repository(adapter).billableCustomers();

      expect(customers.single.customerId, _customerId);
      expect(customers.single.total, isNull);
      expect(adapter.requests.single.path, '/billable-customers');
    });

    test('lists the appointments of a customer', () async {
      final adapter = RecordingAdapter(
        body: jsonEncode({
          'items': [
            {
              'appointment_id': _appointmentId,
              'start_at': '2026-11-10T09:00:00Z',
              'end_at': '2026-11-10T10:00:00Z',
              'service_date': '2026-11-10',
              'service_name': 'Walk',
              'dog_names': ['Rex'],
              'amount': _money(_amountMinor),
            },
          ],
        }),
      );

      final appointments = await _repository(adapter)
          .billableAppointments(_customerId);

      expect(appointments.single.amount.amountMinor, _amountMinor);
      expect(
        adapter.requests.single.path,
        '/customers/$_customerId/billable-appointments',
      );
    });

    test('a network failure is reported as such', () async {
      final adapter = RecordingAdapter(
        error: DioException.connectionError(
          requestOptions: RequestOptions(),
          reason: 'offline',
        ),
      );

      await expectLater(
        _repository(adapter).billableCustomers(),
        throwsA(
          isA<ApiException>().having(
            (error) => error.failure,
            'failure',
            ApiFailure.network,
          ),
        ),
      );
    });
  });
}
