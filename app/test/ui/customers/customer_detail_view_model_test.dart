import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/ui/core/load_status.dart';
import 'package:che_gatto_guardi/ui/customers/customer_detail_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_repositories.dart';

void main() {
  late FakeRepositories fakes;
  late CustomerDetailViewModel viewModel;

  setUp(() {
    fakes = FakeRepositories();
    viewModel = CustomerDetailViewModel(
      customerId,
      fakes.customers,
      fakes.addresses,
      fakes.dogs,
    );
  });

  test('load fills customer, addresses and dogs', () async {
    await viewModel.load();

    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.customer, customerOne);
    expect(viewModel.addresses, [defaultAddress, otherAddress]);
    expect(viewModel.dogs, [dogOne, dogWithoutPhoto]);
  });

  test('load failure keeps the failure kind', () async {
    fakes.dogs.failure = ApiFailure.notFound;

    await viewModel.load();

    expect(viewModel.status, LoadStatus.error);
    expect(viewModel.failure, ApiFailure.notFound);
  });

  test('updateCustomer sends the input', () async {
    await viewModel.load();

    await viewModel.updateCustomer(const CustomerInput(name: 'Changed'));

    expect(fakes.customers.updated.single.name, 'Changed');
  });

  test('deleteCustomer failure throws', () async {
    await viewModel.load();
    fakes.customers.failure = ApiFailure.conflict;

    expect(viewModel.deleteCustomer(), throwsA(isA<ApiException>()));
  });

  test('deleteCustomer deletes', () async {
    await viewModel.deleteCustomer();

    expect(fakes.customers.deleted, [customerId]);
  });

  test('saveAddress creates without an existing address', () async {
    await viewModel.load();
    const input = CustomerAddressInput(
      label: 'New',
      street: 'S',
      city: 'C',
      zip: 'Z',
    );

    await viewModel.saveAddress(null, input);

    expect(fakes.addresses.created.single, input);
  });

  test('saveAddress updates an existing address', () async {
    await viewModel.load();
    const input = CustomerAddressInput(
      label: 'Changed',
      street: 'S',
      city: 'C',
      zip: 'Z',
    );

    await viewModel.saveAddress(otherAddress, input);

    expect(fakes.addresses.updated.single, input);
  });

  test('makeDefault updates with isDefault true', () async {
    await viewModel.load();

    await viewModel.makeDefault(otherAddress);

    expect(fakes.addresses.updated.single.isDefault, isTrue);
    expect(fakes.addresses.updated.single.label, otherAddress.label);
  });

  test('deleteAddress deletes', () async {
    await viewModel.load();

    await viewModel.deleteAddress(otherAddress);

    expect(fakes.addresses.deleted, [otherAddress.id]);
  });

  test('address conflict throws', () async {
    await viewModel.load();
    fakes.addresses.failure = ApiFailure.conflict;

    expect(
      viewModel.deleteAddress(defaultAddress),
      throwsA(isA<ApiException>()),
    );
  });

  test('createDog returns the dog', () async {
    await viewModel.load();

    final dog = await viewModel.createDog(const DogInput(name: 'Rex'));

    expect(dog, dogOne);
    expect(fakes.dogs.created.single.name, 'Rex');
  });

  test('a failed reload after a write keeps the loaded data', () async {
    await viewModel.load();
    fakes.dogs.failure = ApiFailure.network;

    await viewModel.deleteAddress(otherAddress);

    expect(fakes.addresses.deleted, [otherAddress.id]);
    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.customer, customerOne);
    expect(viewModel.dogs, [dogOne, dogWithoutPhoto]);
    expect(viewModel.reloadFailure, ApiFailure.network);
  });

  test('a successful reload clears the reload failure', () async {
    await viewModel.load();
    fakes.dogs.failure = ApiFailure.network;
    await viewModel.refresh();
    fakes.dogs.failure = null;

    await viewModel.refresh();

    expect(viewModel.reloadFailure, isNull);
  });
}
