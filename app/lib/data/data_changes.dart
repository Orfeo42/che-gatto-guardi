import 'dart:async';

/// What was written, so that the screens underneath load it again. A reload of
/// the page builds them without anything awaiting the screen on top.
enum DataChange { customer, dog }

class DataChanges {
  final _changes = StreamController<DataChange>.broadcast();

  Stream<DataChange> get stream => _changes.stream;

  void announce(DataChange change) => _changes.add(change);
}
