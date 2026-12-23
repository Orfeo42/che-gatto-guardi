import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/ui/core/load_status.dart';
import 'package:che_gatto_guardi/ui/services/service_list_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_repositories.dart';

const _input = ServiceInput(
  name: 'Sitting',
  pricing: ServicePricing.unit,
  billingStepMinutes: defaultBillingStepMinutes,
  defaultPrice: Money(amountMinor: walkDefaultPriceMinor, currency: 'EUR'),
);

void main() {
  late FakeServiceRepository repository;
  late ServiceListViewModel viewModel;

  setUp(() {
    repository = FakeServiceRepository();
    viewModel = ServiceListViewModel(repository);
  });

  test('load fills the services', () async {
    await viewModel.load();

    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.services, [walkService, boardingService]);
  });

  test('load failure keeps the failure kind', () async {
    repository.failure = ApiFailure.network;

    await viewModel.load();

    expect(viewModel.status, LoadStatus.error);
    expect(viewModel.failure, ApiFailure.network);
  });

  test('save creates without an existing service', () async {
    await viewModel.save(null, _input);

    expect(repository.created.single, _input);
  });

  test('save updates an existing service', () async {
    await viewModel.save(walkService, _input);

    expect(repository.updated.single, _input);
  });

  test('delete deletes', () async {
    await viewModel.delete(walkService);

    expect(repository.deleted, [serviceId]);
  });

  test('delete conflict throws', () async {
    repository.failure = ApiFailure.conflict;

    expect(viewModel.delete(walkService), throwsA(isA<ApiException>()));
  });

  test('a failed reload after a write keeps the loaded data', () async {
    await viewModel.load();
    repository.listFailure = ApiFailure.network;

    await viewModel.save(null, _input);

    expect(repository.created.single, _input);
    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.services, [walkService, boardingService]);
    expect(viewModel.reloadFailure, ApiFailure.network);
  });
}
