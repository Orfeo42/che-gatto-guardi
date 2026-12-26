import 'package:cgg_api/generated/exports.dart';
import 'package:flutter/foundation.dart';

import '../../data/address_repository.dart';
import '../../data/api_exception.dart';
import '../../data/dog_repository.dart';
import '../core/load_status.dart';
import '../core/safe_change_notifier.dart';

typedef PickedDog = ({DogSearchResult result, List<CustomerAddress> addresses});

class DogPickerViewModel extends ChangeNotifier with SafeChangeNotifier {
  DogPickerViewModel(
    this._dogs,
    this._addresses, {
    required this._excludedDogIds,
  });

  final DogRepository _dogs;
  final AddressRepository _addresses;
  final Set<String> Function() _excludedDogIds;
  final Map<String, DogSearchResult> _selection = {};

  LoadStatus _status = LoadStatus.loading;
  ApiFailure _failure = ApiFailure.server;
  List<DogSearchResult> _results = const [];
  int _total = 0;
  int _fetched = 0;
  bool _preparing = false;
  ApiFailure? _prepareFailure;
  String _query = '';
  ApiFailure? _loadMoreFailure;
  bool _loadingMore = false;
  int _generation = 0;

  LoadStatus get status => _status;
  ApiFailure get failure => _failure;
  List<DogSearchResult> get results => _results;
  List<DogSearchResult> get selection => List.unmodifiable(_selection.values);
  bool get hasMore => _fetched < _total;
  bool get preparing => _preparing;
  ApiFailure? get prepareFailure => _prepareFailure;
  bool get loadingMore => _loadingMore;
  ApiFailure? get loadMoreFailure => _loadMoreFailure;

  bool isExcluded(String dogId) => _excludedDogIds().contains(dogId);

  bool isSelected(String dogId) => _selection.containsKey(dogId);

  void toggle(DogSearchResult result) {
    final dogId = result.dog.id;
    if (_preparing || isExcluded(dogId)) {
      return;
    }
    if (_selection.remove(dogId) == null) {
      _selection[dogId] = result;
    }
    notifyListeners();
  }

  Future<void> load({String? query}) async {
    _query = query ?? _query;
    final generation = ++_generation;
    _status = LoadStatus.loading;
    _loadingMore = false;
    _loadMoreFailure = null;
    notifyListeners();
    try {
      final page = await _dogs.search(query: _query);
      if (generation != _generation) {
        return;
      }
      _results = page.items;
      _fetched = page.items.length;
      _total = page.total;
      _status = LoadStatus.loaded;
    } on ApiException catch (error) {
      if (generation != _generation) {
        return;
      }
      _failure = error.failure;
      _status = LoadStatus.error;
    }
    notifyListeners();
  }

  Future<void> loadMore() async {
    if (_status != LoadStatus.loaded || _loadingMore || !hasMore) {
      return;
    }
    final generation = _generation;
    _loadingMore = true;
    _loadMoreFailure = null;
    notifyListeners();
    try {
      final page = await _dogs.search(query: _query, offset: _fetched);
      if (generation != _generation) {
        return;
      }
      final listed = {for (final result in _results) result.dog.id};
      _results = [
        ..._results,
        ...page.items.where((result) => !listed.contains(result.dog.id)),
      ];
      _fetched += page.items.length;
      _total = page.total;
    } on ApiException catch (error) {
      if (generation != _generation) {
        return;
      }
      _loadMoreFailure = error.failure;
    }
    _loadingMore = false;
    notifyListeners();
  }

  Future<List<PickedDog>?> prepareSelection() async {
    if (_preparing || _selection.isEmpty) {
      return null;
    }
    _preparing = true;
    _prepareFailure = null;
    notifyListeners();
    final picks = selection;
    try {
      final addresses = await _addressesByCustomer(picks);
      return [
        for (final pick in picks)
          (result: pick, addresses: addresses[pick.dog.customerId]!),
      ];
    } on ApiException catch (error) {
      _prepareFailure = error.failure;
      return null;
    } finally {
      _preparing = false;
      notifyListeners();
    }
  }

  Future<Map<String, List<CustomerAddress>>> _addressesByCustomer(
    List<DogSearchResult> picks,
  ) async {
    final customerIds = {for (final pick in picks) pick.dog.customerId};
    final addresses = await Future.wait(customerIds.map(_addresses.list));
    return Map.fromIterables(customerIds, addresses);
  }
}
