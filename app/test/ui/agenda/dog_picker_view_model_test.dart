import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/ui/agenda/dog_picker_view_model.dart';
import 'package:che_gatto_guardi/ui/core/load_status.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_repositories.dart';

void main() {
  late FakeCustomerRepository customers;
  late FakeDogRepository dogs;
  late DogPickerViewModel viewModel;

  setUp(() {
    customers = FakeCustomerRepository();
    dogs = FakeDogRepository();
    viewModel = DogPickerViewModel(customers, dogs);
  });

  test('search lists the customers with the query', () async {
    await viewModel.search('mar');

    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.customers, [customerOne, customerTwo]);
    expect(customers.queries, ['mar']);
  });

  test('selecting a customer lists its dogs and back returns', () async {
    await viewModel.search('');
    await viewModel.selectCustomer(customerOne);

    expect(viewModel.customer, customerOne);
    expect(viewModel.dogs, [dogOne, dogWithoutPhoto]);

    viewModel.back();

    expect(viewModel.customer, isNull);
    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.customers, [customerOne, customerTwo]);
  });

  test('a failing search is an error with the failure kind', () async {
    customers.failure = ApiFailure.network;

    await viewModel.search('');

    expect(viewModel.status, LoadStatus.error);
    expect(viewModel.failure, ApiFailure.network);
  });

  test('a failing dog list is an error', () async {
    dogs.failure = ApiFailure.server;

    await viewModel.selectCustomer(customerOne);

    expect(viewModel.status, LoadStatus.error);
    expect(viewModel.failure, ApiFailure.server);
  });
}
