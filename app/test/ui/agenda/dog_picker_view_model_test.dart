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

List<DogSearchResult> _manyResults() => [
  for (var index = 0; index < dogPageSize + _extraResults; index++)
    dogOneResult.copyWith(dog: dogOne.copyWith(id: 'many-$index')),
];

void main() {
  late FakeDogRepository dogs;
  late DogPickerViewModel viewModel;

  setUp(() {
    dogs = FakeDogRepository();
    viewModel = DogPickerViewModel(dogs, excludedDogIds: const {});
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
    viewModel = DogPickerViewModel(dogs, excludedDogIds: const {dogId});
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
}
