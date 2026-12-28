import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/session_edits.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/ui/core/load_status.dart';
import 'package:che_gatto_guardi/ui/invoices/invoice_list_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_repositories.dart';
import '../../fake_session_browser.dart';

void main() {
  late FakeInvoiceRepository invoices;
  late FakeCustomerRepository customers;
  late InvoiceListViewModel viewModel;

  setUp(() {
    invoices = FakeInvoiceRepository();
    customers = FakeCustomerRepository();
    viewModel = InvoiceListViewModel(
      invoices,
      customers,
      edits: SessionEdits(null),
    );
  });

  test(
    'load fills the invoices newest period first with customer names',
    () async {
      invoices.invoices = [
        buildInvoice(id: 'older', periodFrom: '2026-10-01'),
        buildInvoice(
          id: 'newer',
          invoiceCustomerId: secondCustomerId,
          periodFrom: '2026-11-01',
        ),
      ];

      await viewModel.load();

      expect(viewModel.status, LoadStatus.loaded);
      expect(
        [for (final invoice in viewModel.invoices) invoice.id],
        ['newer', 'older'],
      );
      expect(viewModel.customerName(customerId), customerOne.name);
      expect(viewModel.customerName(secondCustomerId), customerTwo.name);
    },
  );

  test('each customer is resolved once, also across reloads', () async {
    invoices.invoices = [
      buildInvoice(id: 'a'),
      buildInvoice(id: 'b'),
      buildInvoice(id: 'c'),
    ];

    await viewModel.load();
    await viewModel.refresh();

    expect(customers.fetched, [customerId]);
  });

  test('the status filter reaches the repository', () async {
    invoices.invoices = [
      buildInvoice(id: 'draft'),
      buildInvoice(id: 'sent', status: InvoiceStatus.sent),
    ];
    await viewModel.load();

    await viewModel.setStatusFilter(InvoiceStatus.sent);

    expect(invoices.listCalls.last.status, InvoiceStatus.sent);
    expect(viewModel.statusFilter, InvoiceStatus.sent);
    expect([for (final invoice in viewModel.invoices) invoice.id], ['sent']);

    await viewModel.setStatusFilter(null);

    expect(invoices.listCalls.last.status, isNull);
    expect(viewModel.invoices, hasLength(2));
  });

  test('the customer filter reaches the repository', () async {
    invoices.invoices = [
      buildInvoice(id: 'first'),
      buildInvoice(id: 'second', invoiceCustomerId: secondCustomerId),
    ];
    await viewModel.load();

    await viewModel.setCustomerFilter(customerTwo);

    expect(invoices.listCalls.last.customerId, secondCustomerId);
    expect(viewModel.customerFilter, (
      id: customerTwo.id,
      name: customerTwo.name,
    ));
    expect([for (final invoice in viewModel.invoices) invoice.id], ['second']);

    await viewModel.setCustomerFilter(null);

    expect(invoices.listCalls.last.customerId, isNull);
    expect(viewModel.invoices, hasLength(2));
  });

  test('a failing first load is an error', () async {
    invoices.listFailure = ApiFailure.network;

    await viewModel.load();

    expect(viewModel.status, LoadStatus.error);
    expect(viewModel.failure, ApiFailure.network);
  });

  test('a failing customer lookup keeps the list with the id', () async {
    invoices.invoices = [buildInvoice()];
    customers.failure = ApiFailure.server;

    await viewModel.load();

    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.invoices, hasLength(1));
    expect(viewModel.customerName(customerId), customerId);
  });

  test('a failing reload keeps the data and reports the failure', () async {
    invoices.invoices = [buildInvoice()];
    await viewModel.load();
    invoices.listFailure = ApiFailure.network;

    await viewModel.refresh();

    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.invoices, hasLength(1));
    expect(viewModel.reloadFailure, ApiFailure.network);
  });

  test('a stale response does not overwrite a newer one', () async {
    invoices.invoices = [
      buildInvoice(id: 'draft'),
      buildInvoice(id: 'sent', status: InvoiceStatus.sent),
    ];

    final first = viewModel.setStatusFilter(InvoiceStatus.draft);
    final second = viewModel.setStatusFilter(InvoiceStatus.sent);
    await Future.wait([first, second]);

    expect(viewModel.statusFilter, InvoiceStatus.sent);
    expect([for (final invoice in viewModel.invoices) invoice.id], ['sent']);
  });

  test('the filters come back after a login', () async {
    final browser = FakeSessionBrowser();
    final edits = SessionEdits(browser);
    InvoiceListViewModel open([SessionEdits? loaded]) => InvoiceListViewModel(
      FakeInvoiceRepository(),
      FakeCustomerRepository(),
      edits: loaded ?? edits,
    );
    final before = open();
    edits.save();
    expect(browser.storage, isEmpty);
    await before.setStatusFilter(InvoiceStatus.sent);
    await before.setCustomerFilter(customerOne);
    edits.save();
    before.dispose();
    expect(browser.storage.values.single, isNot(contains(customerOne.phone)));

    final after = open(SessionEdits(browser)..takeStored());

    expect(after.statusFilter, InvoiceStatus.sent);
    expect(after.customerFilter, (id: customerOne.id, name: customerOne.name));
    expect(browser.storage, isEmpty);
    after.dispose();
  });
}
