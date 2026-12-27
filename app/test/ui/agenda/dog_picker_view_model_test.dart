import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/data/paging.dart';
import 'package:che_gatto_guardi/ui/agenda/dog_picker_view_model.dart';
import 'package:che_gatto_guardi/ui/core/load_status.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_repositories.dart';

const _namesakeResult = DogSearchResult(
  dog: Dog(
    id: 'dog-3',
    customerId: secondCustomerId,
    name: 'Luna',
    breed: null,
    notes: null,
    photoUrl: null,
  ),
  customerName: 'Anna Verdi',
);
const _extraResults = 2;

List<DogSearchResult> _manyResults([int count = dogPageSize + _extraResults]) =>
    [
      for (var index = 0; index < count; index++)
        dogOneResult.copyWith(dog: dogOne.copyWith(id: 'many-$index')),
    ];

void main() {
  late FakeDogRepository dogs;
  late FakeAddressRepository addresses;
  late Set<String> excluded;
  late DogPickerViewModel viewModel;

  setUp(() {
    dogs = FakeDogRepository();
    addresses = FakeAddressRepository();
    excluded = {};
    viewModel = DogPickerViewModel(
      dogs,
      addresses,
      excludedDogIds: () => excluded,
    );
  });

  test('the dogs are listed before anything is typed', () async {
    await viewModel.load();

    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.results, [dogOneResult, dogWithoutPhotoResult]);
    expect(viewModel.hasMore, isFalse);
    expect(dogs.searches, [(query: '', offset: 0)]);
  });

  test('a search asks the server with the typed text', () async {
    dogs.searchResults = [dogWithoutPhotoResult, _namesakeResult];

    await viewModel.load(query: 'Verdi');

    expect(dogs.searches.single.query, 'Verdi');
    expect(viewModel.results, [dogWithoutPhotoResult, _namesakeResult]);
  });

  test('dogs with the same name are selected separately', () async {
    dogs.searchResults = [dogWithoutPhotoResult, _namesakeResult];
    await viewModel.load();

    viewModel.toggle(_namesakeResult);

    expect(viewModel.isSelected(_namesakeResult.dog.id), isTrue);
    expect(viewModel.isSelected(dogWithoutPhoto.id), isFalse);
  });

  test('the selection survives another search and keeps its order', () async {
    await viewModel.load();
    viewModel.toggle(dogOneResult);
    dogs.searchResults = [_namesakeResult];

    await viewModel.load(query: 'Verdi');
    viewModel.toggle(_namesakeResult);

    expect(viewModel.selection, [dogOneResult, _namesakeResult]);
  });

  test('toggling twice deselects', () async {
    await viewModel.load();

    viewModel
      ..toggle(dogOneResult)
      ..toggle(dogOneResult);

    expect(viewModel.selection, isEmpty);
  });

  test('a dog already on the appointment cannot be selected', () async {
    excluded = {dogId};
    await viewModel.load();

    viewModel.toggle(dogOneResult);

    expect(viewModel.isExcluded(dogId), isTrue);
    expect(viewModel.selection, isEmpty);
  });

  test('load more appends the next page of the same search', () async {
    dogs.searchResults = _manyResults();
    await viewModel.load(query: 'many');
    expect(viewModel.results, hasLength(dogPageSize));
    expect(viewModel.hasMore, isTrue);

    await viewModel.loadMore();

    expect(viewModel.results, dogs.searchResults);
    expect(viewModel.hasMore, isFalse);
    expect(dogs.searches.last, (query: 'many', offset: dogPageSize));
  });

  test('load more asks once while a page is on its way', () async {
    dogs.searchResults = _manyResults();
    await viewModel.load();
    final gate = Completer<void>();
    dogs.searchGates.add(gate);

    final first = viewModel.loadMore();
    await viewModel.loadMore();
    gate.complete();
    await first;

    expect(dogs.searches, hasLength(2));
    expect(viewModel.results, dogs.searchResults);
  });

  test('a failing next page keeps the list', () async {
    dogs.searchResults = _manyResults();
    await viewModel.load();
    dogs.failure = ApiFailure.network;

    await viewModel.loadMore();

    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.results, hasLength(dogPageSize));
    expect(viewModel.loadMoreFailure, ApiFailure.network);
    expect(viewModel.loadingMore, isFalse);
  });

  test('a slow old search does not replace the newer one', () async {
    final gate = Completer<void>();
    dogs.searchGates.add(gate);
    final old = viewModel.load(query: 'old');
    dogs.searchResults = [_namesakeResult];

    await viewModel.load(query: 'new');
    gate.complete();
    await old;

    expect(viewModel.results, [_namesakeResult]);
    expect(viewModel.status, LoadStatus.loaded);
  });

  test('a slow failing old search does not replace the newer one', () async {
    final gate = Completer<void>();
    dogs.searchGates.add(gate);
    dogs.failure = ApiFailure.network;
    final old = viewModel.load(query: 'old');
    dogs.failure = null;

    await viewModel.load(query: 'new');
    gate.complete();
    await old;

    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.results, [dogOneResult, dogWithoutPhotoResult]);
  });

  test('a next page of an old search is dropped', () async {
    dogs.searchResults = _manyResults();
    await viewModel.load();
    final gate = Completer<void>();
    dogs.searchGates.add(gate);
    final more = viewModel.loadMore();
    dogs.searchResults = [_namesakeResult];

    await viewModel.load(query: 'new');
    gate.complete();
    await more;

    expect(viewModel.results, [_namesakeResult]);
    expect(viewModel.loadingMore, isFalse);
  });

  test('a network error is retried with the same search', () async {
    dogs.failure = ApiFailure.network;
    await viewModel.load(query: 'Rex');
    expect(viewModel.status, LoadStatus.error);
    expect(viewModel.failure, ApiFailure.network);
    dogs.failure = null;

    await viewModel.load();

    expect(viewModel.status, LoadStatus.loaded);
    expect(dogs.searches.last.query, 'Rex');
  });

  test('a search without results is loaded and empty', () async {
    dogs.searchResults = [];

    await viewModel.load(query: 'nobody');

    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.results, isEmpty);
    expect(viewModel.hasMore, isFalse);
  });

  test('a dog shifted into the next page is listed once', () async {
    final results = _manyResults(dogPageSize * _extraResults);
    dogs.searchResults = results;
    await viewModel.load();
    dogs.searchResults = [_namesakeResult, ...results];

    await viewModel.loadMore();

    expect(viewModel.results, results.take(results.length - 1));
    expect(viewModel.hasMore, isTrue);
    await viewModel.loadMore();
    expect(dogs.searches.last.offset, results.length);
    expect(viewModel.results, results);
    expect(viewModel.hasMore, isFalse);
  });

  test('a new next page clears the previous failure', () async {
    dogs.searchResults = _manyResults();
    await viewModel.load();
    dogs.failure = ApiFailure.network;
    await viewModel.loadMore();
    dogs.failure = null;

    await viewModel.loadMore();

    expect(viewModel.loadMoreFailure, isNull);
    expect(viewModel.results, dogs.searchResults);
  });

  test('the selection is prepared with the addresses of each owner', () async {
    addresses.addressesByCustomer = {
      secondCustomerId: [otherAddress],
    };
    dogs.searchResults = [dogOneResult, _namesakeResult, dogWithoutPhotoResult];
    await viewModel.load();
    viewModel
      ..toggle(_namesakeResult)
      ..toggle(dogOneResult)
      ..toggle(dogWithoutPhotoResult);

    final picks = await viewModel.prepareSelection();

    expect(
      [for (final pick in picks!) pick.result],
      [_namesakeResult, dogOneResult, dogWithoutPhotoResult],
    );
    expect(
      [for (final pick in picks) pick.addresses],
      [
        [otherAddress],
        [defaultAddress, otherAddress],
        [defaultAddress, otherAddress],
      ],
    );
    expect(addresses.listed, [secondCustomerId, customerId]);
  });

  test('the owners are asked in parallel and the pick is frozen', () async {
    dogs.searchResults = [dogOneResult, _namesakeResult];
    await viewModel.load();
    viewModel
      ..toggle(dogOneResult)
      ..toggle(_namesakeResult);
    final gate = Completer<void>();
    addresses.listGate = gate;

    final first = viewModel.prepareSelection();
    final second = await viewModel.prepareSelection();
    viewModel.toggle(dogOneResult);

    expect(second, isNull);
    expect(viewModel.preparing, isTrue);
    expect(addresses.listed, [customerId, secondCustomerId]);
    expect(viewModel.selection, [dogOneResult, _namesakeResult]);
    gate.complete();
    expect(await first, hasLength(2));
    expect(viewModel.preparing, isFalse);
  });

  test('a failing address load keeps the selection', () async {
    await viewModel.load();
    viewModel.toggle(dogOneResult);
    addresses.failure = ApiFailure.network;

    final picks = await viewModel.prepareSelection();

    expect(picks, isNull);
    expect(viewModel.prepareFailure, ApiFailure.network);
    expect(viewModel.selection, [dogOneResult]);
    expect(viewModel.preparing, isFalse);
    addresses.failure = null;
    expect(await viewModel.prepareSelection(), hasLength(1));
    expect(viewModel.prepareFailure, isNull);
  });

  test('nothing selected prepares nothing', () async {
    await viewModel.load();

    expect(await viewModel.prepareSelection(), isNull);
    expect(addresses.listed, isEmpty);
  });
}
