import 'dart:async';

import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/data/paging.dart';
import 'package:che_gatto_guardi/ui/core/load_status.dart';
import 'package:che_gatto_guardi/ui/customers/customer_list_view_model.dart';
import 'package:cgg_api/generated/exports.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_repositories.dart';

const _searchQuery = 'ann';
const _totalCustomers = 3;
const _manyCustomers = 500;
const _loadedCustomers = 60;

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

  test('loadMore failure keeps items and status', () async {
    repository.total = _totalCustomers;
    await viewModel.load();
    repository.failure = ApiFailure.network;

    await viewModel.loadMore();

    expect(viewModel.customers, [customerOne, customerTwo]);
    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.loadMoreFailure, ApiFailure.network);
    expect(viewModel.loadingMore, isFalse);
  });

  test('stale loadMore does not override a newer load', () async {
    repository.total = _totalCustomers;
    await viewModel.load();
    repository.customers = [customerTwo];
    repository.total = 1;

    final stale = viewModel.loadMore();
    await viewModel.load();
    await stale;

    expect(viewModel.customers, [customerTwo]);
    expect(viewModel.hasMore, isFalse);
  });

  test('stale loadMore failure is ignored', () async {
    repository.total = _totalCustomers;
    await viewModel.load();

    repository.failure = ApiFailure.network;
    final stale = viewModel.loadMore();
    repository.failure = null;
    await viewModel.load();
    await stale;

    expect(viewModel.loadMoreFailure, isNull);
    expect(viewModel.status, LoadStatus.loaded);
  });

  test('refresh refetches the loaded range without loading state', () async {
    repository.total = _manyCustomers;
    repository.customers = List.filled(_loadedCustomers, customerOne);
    await viewModel.load();
    final states = <LoadStatus>[];
    viewModel.addListener(() => states.add(viewModel.status));

    await viewModel.refresh();

    expect(repository.offsets.last, 0);
    expect(repository.limits.last, _loadedCustomers);
    expect(states, everyElement(LoadStatus.loaded));
    expect(viewModel.customers.length, _loadedCustomers);
  });

  test('refresh limit is at least a page and at most the max page', () async {
    await viewModel.load();
    await viewModel.refresh();
    expect(repository.limits.last, customerPageSize);

    repository.customers = List.filled(maxPageSize + 1, customerOne);
    repository.total = _manyCustomers;
    await viewModel.load();
    await viewModel.refresh();
    expect(repository.limits.last, maxPageSize);
  });

  test('refresh failure keeps the loaded items', () async {
    await viewModel.load();
    repository.failure = ApiFailure.network;

    await viewModel.refresh();

    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.customers, [customerOne, customerTwo]);
  });

  test('refresh failure during the first load ends in an error', () async {
    final gate = Completer<void>();
    repository.listGate = gate;
    final first = viewModel.load();
    repository
      ..listGate = null
      ..failure = ApiFailure.network;

    await viewModel.refresh();
    repository.failure = null;
    gate.complete();
    await first;

    expect(viewModel.status, LoadStatus.error);
    expect(viewModel.failure, ApiFailure.network);
  });

  test('a refresh clears the failure of the one before', () async {
    await viewModel.load();
    repository.failure = ApiFailure.network;
    await viewModel.refresh();
    expect(viewModel.loadMoreFailure, ApiFailure.network);

    repository.failure = null;
    await viewModel.refresh();

    expect(viewModel.loadMoreFailure, isNull);
  });

  test('dispose while a fetch is pending does not throw', () async {
    final pending = viewModel.load();
    viewModel.dispose();

    await pending;
  });
}
