import 'dart:async';

/// What was written, so that the screens underneath load it again. A reload of
/// the page builds them without anything awaiting the screen on top.
enum DataChange {
  /// An appointment was created or edited.
  appointmentSaved,

  /// An appointment was marked, cancelled or reopened.
  appointmentStatus,

  customer,
  dog,
  invoice,
}

class DataChanges {
  final _changes = StreamController<DataChange>.broadcast();

  Stream<DataChange> get stream => _changes.stream;

  void announce(DataChange change) => _changes.add(change);
}
