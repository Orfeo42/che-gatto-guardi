import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/ui/core/load_status.dart';
import 'package:che_gatto_guardi/ui/invoices/invoice_detail_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_repositories.dart';

const _invoiceId = 'invoice-1';
const _rowDiscountMinor = 300;
const _basisPoints = 1000;

void main() {
  late FakeInvoiceRepository invoices;
  late FakeCustomerRepository customers;
  late FakeDogRepository dogs;
  late InvoiceDetailViewModel viewModel;

  setUp(() {
    invoices = FakeInvoiceRepository();
    customers = FakeCustomerRepository();
    dogs = FakeDogRepository()
      ..dogsById = {dogId: dogOne, 'dog-2': dogWithoutPhoto};
    viewModel = InvoiceDetailViewModel(_invoiceId, invoices, customers, dogs);
  });

  Future<void> loadInvoice(Invoice invoice) async {
    invoices.invoices = [invoice];
    await viewModel.load();
  }

  test('load fills the invoice, the customer and the dog names', () async {
    await loadInvoice(buildInvoice());

    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.customerName, customerOne.name);
    expect(viewModel.dogName(dogId), dogOne.name);
    expect(viewModel.dogName('dog-2'), dogWithoutPhoto.name);
    expect(viewModel.dogName('unknown'), 'unknown');
  });

  test('a dog shared by several rows is resolved once', () async {
    await loadInvoice(
      buildInvoice(
        rows: [
          buildInvoiceRow(),
          buildInvoiceRow(id: 'row-2'),
          buildInvoiceRow(id: 'row-3'),
        ],
      ),
    );

    expect(dogs.fetched, [dogId]);
  });

  test('a missing invoice is an error', () async {
    await viewModel.load();

    expect(viewModel.status, LoadStatus.error);
    expect(viewModel.failure, ApiFailure.notFound);
  });

  test('a failing dog lookup keeps the invoice with the id', () async {
    invoices.invoices = [buildInvoice()];
    dogs.failure = ApiFailure.network;

    await viewModel.load();

    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.customerName, customerOne.name);
    expect(viewModel.dogName(dogId), dogId);
  });

  test('a failing customer lookup keeps the invoice with the id', () async {
    invoices.invoices = [buildInvoice()];
    customers.failure = ApiFailure.network;

    await viewModel.load();

    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.customerName, customerId);
    expect(viewModel.dogName(dogId), dogOne.name);
  });

  group('actions per status', () {
    test('a draft with several rows can be edited and a row removed', () async {
      await loadInvoice(buildInvoice());

      expect(viewModel.isDraft, isTrue);
      expect(viewModel.canRemoveRow, isTrue);
    });

    test('the last row of a draft cannot be removed', () async {
      await loadInvoice(buildInvoice(rows: [buildInvoiceRow()]));

      expect(viewModel.isDraft, isTrue);
      expect(viewModel.canRemoveRow, isFalse);
    });

    for (final status in [InvoiceStatus.sent, InvoiceStatus.paid]) {
      test('a $status invoice is not editable', () async {
        await loadInvoice(buildInvoice(status: status));

        expect(viewModel.isDraft, isFalse);
        expect(viewModel.canRemoveRow, isFalse);
      });
    }
  });

  group('writes', () {
    test('a row discount is sent in the invoice currency', () async {
      await loadInvoice(buildInvoice());

      await viewModel.setRowDiscount('row-1', _rowDiscountMinor);

      final row = invoices.updated.single.rowDiscounts!.single;
      expect(row.rowId, 'row-1');
      expect(row.discount.amountMinor, _rowDiscountMinor);
      expect(row.discount.currency, invoiceCurrency);
      expect(invoices.updated.single.discount, isNull);
    });

    test('a zero row discount is sent to remove it', () async {
      await loadInvoice(buildInvoice());

      await viewModel.setRowDiscount('row-1', 0);

      expect(
        invoices.updated.single.rowDiscounts!.single.discount.amountMinor,
        0,
      );
    });

    test('a global discount update is passed through', () async {
      await loadInvoice(buildInvoice());
      final input = InvoiceUpdateInput(
        discount: Discount.asPercentDiscount(basisPoints: _basisPoints),
        discountReason: 'loyal',
      );

      await viewModel.updateGlobalDiscount(input);

      expect(invoices.updated.single, input);
    });

    test('removing a row replaces the invoice with the answer', () async {
      await loadInvoice(buildInvoice());

      await viewModel.removeRow('row-2');

      expect(invoices.removedRows, ['row-2']);
      expect(viewModel.invoice!.rows, hasLength(1));
      expect(viewModel.canRemoveRow, isFalse);
    });

    test('send then pay move the status forward', () async {
      await loadInvoice(buildInvoice());

      await viewModel.send();
      expect(viewModel.invoice!.status, InvoiceStatus.sent);

      await viewModel.pay();
      expect(viewModel.invoice!.status, InvoiceStatus.paid);
      expect(invoices.sentIds, [_invoiceId]);
      expect(invoices.paidIds, [_invoiceId]);
    });

    test('a second action while one is pending is ignored', () async {
      await loadInvoice(buildInvoice());
      invoices.sendGate = Completer<void>();

      final first = viewModel.send();
      expect(viewModel.isBusy, isTrue);
      await viewModel.send();
      await viewModel.delete();
      invoices.sendGate!.complete();
      await first;

      expect(invoices.sentIds, [_invoiceId]);
      expect(invoices.deleted, isEmpty);
      expect(viewModel.isBusy, isFalse);
    });

    test('a failing write clears the busy flag', () async {
      await loadInvoice(buildInvoice());
      invoices.writeFailure = ApiFailure.conflict;

      await expectLater(viewModel.send(), throwsA(isA<ApiException>()));

      expect(viewModel.isBusy, isFalse);
    });

    test('delete removes the draft', () async {
      await loadInvoice(buildInvoice());

      await viewModel.delete();

      expect(invoices.deleted, [_invoiceId]);
    });

    test('a failing write throws and keeps the loaded invoice', () async {
      await loadInvoice(buildInvoice());
      invoices.failure = ApiFailure.conflict;

      await expectLater(viewModel.send(), throwsA(isA<ApiException>()));

      expect(viewModel.status, LoadStatus.loaded);
      expect(viewModel.invoice!.status, InvoiceStatus.draft);
      expect(invoices.sentIds, isEmpty);
    });
  });
}
