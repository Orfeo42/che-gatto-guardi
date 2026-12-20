import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/ui/core/load_status.dart';
import 'package:che_gatto_guardi/ui/customers/customer_list_view_model.dart';
import 'package:cgg_api/generated/exports.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_repositories.dart';

const _searchQuery = 'ann';
const _totalCustomers = 3;

void main() {
  late FakeCustomerRepository repository;
  late CustomerListViewModel viewModel;

  setUp(() {
    repository = FakeCustomerRepository();
    viewModel = CustomerListViewModel(repository);
  });

  test('starts loading', () {
    expect(viewModel.status, LoadStatus.loading);
  });

  test('load fills the customers', () async {
    await viewModel.load();

    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.customers, [customerOne, customerTwo]);
    expect(viewModel.hasMore, isFalse);
  });

  test('load failure keeps the failure kind', () async {
    repository.failure = ApiFailure.network;

    await viewModel.load();

    expect(viewModel.status, LoadStatus.error);
    expect(viewModel.failure, ApiFailure.network);
  });

  test('search passes the query', () async {
    await viewModel.load(query: _searchQuery);

    expect(repository.queries.last, _searchQuery);
    expect(viewModel.query, _searchQuery);
  });

  test('loadMore appends the next page', () async {
    repository.total = _totalCustomers;
    await viewModel.load();
    expect(viewModel.hasMore, isTrue);

    repository.customers = [customerOne];
    await viewModel.loadMore();

    expect(viewModel.customers.length, 3);
    expect(repository.offsets.last, 2);
  });

  test('create returns the customer and reloads', () async {
    await viewModel.load();

    final created = await viewModel.create(const CustomerInput(name: 'New'));

    expect(created.name, 'New');
    expect(repository.created.single.name, 'New');
    expect(repository.queries.length, 2);
  });

  test('create failure throws ApiException', () async {
    await viewModel.load();
    repository.failure = ApiFailure.conflict;

    expect(
      viewModel.create(const CustomerInput(name: 'New')),
      throwsA(isA<ApiException>()),
    );
  });
}
