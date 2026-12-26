import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/ui/core/load_status.dart';
import 'package:che_gatto_guardi/ui/invoices/new_invoice_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_repositories.dart';

void main() {
  late FakeInvoiceRepository invoices;
  late NewInvoiceViewModel viewModel;

  setUp(() {
    invoices = FakeInvoiceRepository();
    invoices.customersToBill = [buildBillableCustomer()];
    viewModel = NewInvoiceViewModel(invoices);
  });

  test('lists the customers with something to bill', () async {
    await viewModel.load();

    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.customers.single.customerId, customerId);
  });

  test('a network failure can be retried', () async {
    invoices.failure = ApiFailure.network;
    await viewModel.load();
    expect(viewModel.status, LoadStatus.error);
    expect(viewModel.failure, ApiFailure.network);

    invoices.failure = null;
    await viewModel.load();

    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.customers, hasLength(1));
  });

  test('a failed refresh keeps the list and reports the failure', () async {
    await viewModel.load();
    invoices.failure = ApiFailure.network;

    await viewModel.refresh();

    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.reloadFailure, ApiFailure.network);
    expect(viewModel.customers, hasLength(1));
  });
}
