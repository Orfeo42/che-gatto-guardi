import 'package:cgg_api/generated/exports.dart';
import 'package:flutter/foundation.dart';

import '../../data/api_exception.dart';
import '../../data/dog_repository.dart';
import '../core/load_status.dart';
import '../core/safe_change_notifier.dart';

class DogPickerViewModel extends ChangeNotifier with SafeChangeNotifier {
  DogPickerViewModel(this._dogs, {required this._excludedDogIds});

  final DogRepository _dogs;
  final Set<String> _excludedDogIds;
  final Map<String, DogSearchResult> _selection = {};

  LoadStatus _status = LoadStatus.loading;
  ApiFailure _failure = ApiFailure.server;
  List<DogSearchResult> _results = const [];
  int _total = 0;
  String _query = '';
  ApiFailure? _loadMoreFailure;
  bool _loadingMore = false;
  int _generation = 0;

  LoadStatus get status => _status;
  ApiFailure get failure => _failure;
  List<DogSearchResult> get results => _results;
  List<DogSearchResult> get selection => List.unmodifiable(_selection.values);
  bool get hasMore => _results.length < _total;
  bool get loadingMore => _loadingMore;
  ApiFailure? get loadMoreFailure => _loadMoreFailure;

  bool isExcluded(String dogId) => _excludedDogIds.contains(dogId);

  bool isSelected(String dogId) => _selection.containsKey(dogId);

  void toggle(DogSearchResult result) {
    final dogId = result.dog.id;
    if (isExcluded(dogId)) {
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
      final page = await _dogs.search(query: _query, offset: _results.length);
      if (generation != _generation) {
        return;
      }
      _results = [..._results, ...page.items];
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
}
