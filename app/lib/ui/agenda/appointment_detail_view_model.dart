import 'package:cgg_api/generated/exports.dart';
import 'package:flutter/foundation.dart';

import '../../data/api_exception.dart';
import '../../data/appointment_repository.dart';
import '../../data/data_changes.dart';
import '../../data/service_repository.dart';
import '../../data/user_repository.dart';
import '../core/load_status.dart';
import '../core/safe_change_notifier.dart';

class AppointmentDetailViewModel extends ChangeNotifier
    with SafeChangeNotifier {
  AppointmentDetailViewModel(
    this.appointmentId,
    this._appointments,
    this._services,
    this._users, {
    this._dataChanges,
  });

  final String appointmentId;
  final AppointmentRepository _appointments;
  final ServiceRepository _services;
  final UserRepository _users;
  final DataChanges? _dataChanges;

  LoadStatus _status = LoadStatus.loading;
  ApiFailure _failure = ApiFailure.server;
  ApiFailure? _reloadFailure;
  Appointment? _appointment;
  List<Service> _serviceList = const [];
  List<User> _userList = const [];

  LoadStatus get status => _status;
  ApiFailure get failure => _failure;
  ApiFailure? get reloadFailure => _reloadFailure;
  Appointment? get appointment => _appointment;

  List<AppointmentDog> get dogs =>
      [..._appointment!.dogs]
        ..sort((a, b) => a.stopOrder.compareTo(b.stopOrder));

  bool get started => !DateTime.now().isBefore(_appointment!.startAt);

  String get serviceName {
    for (final service in _serviceList) {
      if (service.id == _appointment!.serviceId) {
        return service.name;
      }
    }
    return _appointment!.serviceId;
  }

  String get userName {
    for (final user in _userList) {
      if (user.id == _appointment!.userId) {
        return user.name;
      }
    }
    return _appointment!.userId;
  }

  Future<void> load() async {
    _status = LoadStatus.loading;
    notifyListeners();
    await refresh();
  }

  Future<void> refresh() async {
    _reloadFailure = null;
    try {
      final appointment = await _appointments.get(appointmentId);
      final services = await _services.list();
      final users = await _users.list();
      _appointment = appointment;
      _serviceList = services;
      _userList = users;
      _status = LoadStatus.loaded;
    } on ApiException catch (error) {
      if (_status == LoadStatus.loaded) {
        _reloadFailure = error.failure;
      } else {
        _failure = error.failure;
        _status = LoadStatus.error;
      }
    }
    notifyListeners();
  }

  Future<void> cancel() => _change(_appointments.cancel(appointmentId));

  Future<void> done() => _change(_appointments.done(appointmentId));

  Future<void> noShow() => _change(_appointments.noShow(appointmentId));

  Future<void> reopen() => _change(_appointments.reopen(appointmentId));

  Future<void> _change(Future<Appointment> request) async {
    _reloadFailure = null;
    _appointment = await request;
    _dataChanges?.announce(DataChange.appointmentStatus);
    notifyListeners();
  }
}
