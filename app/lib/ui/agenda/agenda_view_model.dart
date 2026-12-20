import 'package:cgg_api/generated/exports.dart';
import 'package:flutter/foundation.dart';

import '../../data/api_exception.dart';
import '../../data/appointment_repository.dart';
import '../../data/service_repository.dart';
import '../../data/user_repository.dart';
import '../core/calendar.dart';
import '../core/load_status.dart';
import '../core/safe_change_notifier.dart';

enum AgendaMode { day, week, list }

enum AgendaStatusFilter { toMark, scheduled, done, cancelled, noShow, all }

class AgendaDay {
  const AgendaDay(this.day, this.appointments);

  final DateTime day;
  final List<Appointment> appointments;
}

class AgendaViewModel extends ChangeNotifier with SafeChangeNotifier {
  AgendaViewModel(
    this._appointments,
    this._services,
    this._users, {
    DateTime? today,
  }) : _date = dayStart(today ?? DateTime.now());

  final AppointmentRepository _appointments;
  final ServiceRepository _services;
  final UserRepository _users;

  LoadStatus _status = LoadStatus.loading;
  ApiFailure _failure = ApiFailure.server;
  ApiFailure? _reloadFailure;
  AgendaMode _mode = AgendaMode.day;
  AgendaStatusFilter _statusFilter = AgendaStatusFilter.toMark;
  DateTime _date;
  DateTime? _listFrom;
  DateTime? _listTo;
  String? _userId;
  bool _lookupsLoaded = false;
  List<Service> _serviceList = const [];
  List<User> _userList = const [];
  List<Appointment> _appointmentList = const [];
  int _generation = 0;

  LoadStatus get status => _status;
  ApiFailure get failure => _failure;
  ApiFailure? get reloadFailure => _reloadFailure;
  AgendaMode get mode => _mode;
  AgendaStatusFilter get statusFilter => _statusFilter;
  DateTime get date => _date;
  DateTime? get listFrom => _listFrom;
  DateTime? get listTo => _listTo;
  String? get userId => _userId;
  List<User> get users => _userList;

  DateTime get rangeStart =>
      _mode == AgendaMode.week ? weekStart(_date) : _date;

  DateTime get rangeEnd =>
      addDays(rangeStart, _mode == AgendaMode.week ? daysPerWeek : 1);

  String serviceName(String serviceId) {
    for (final service in _serviceList) {
      if (service.id == serviceId) {
        return service.name;
      }
    }
    return serviceId;
  }

  String userName(String userId) {
    for (final user in _userList) {
      if (user.id == userId) {
        return user.name;
      }
    }
    return userId;
  }

  List<AgendaDay> get days {
    final sorted = [..._appointmentList]
      ..sort((a, b) => a.startAt.compareTo(b.startAt));
    final clampTo = _mode == AgendaMode.list ? null : rangeStart;
    final days = <AgendaDay>[];
    for (final appointment in sorted) {
      var day = dayStart(appointment.startAt.toLocal());
      if (clampTo != null && day.isBefore(clampTo)) {
        day = clampTo;
      }
      if (days.isNotEmpty && days.last.day == day) {
        days.last.appointments.add(appointment);
      } else {
        days.add(AgendaDay(day, [appointment]));
      }
    }
    return days;
  }

  Future<void> load() async {
    _status = LoadStatus.loading;
    notifyListeners();
    await _fetch();
  }

  Future<void> refresh() => _fetch();

  Future<void> setMode(AgendaMode mode) {
    _mode = mode;
    return load();
  }

  Future<void> previous() {
    _date = addDays(_date, _mode == AgendaMode.week ? -daysPerWeek : -1);
    return load();
  }

  Future<void> next() {
    _date = addDays(_date, _mode == AgendaMode.week ? daysPerWeek : 1);
    return load();
  }

  Future<void> today() {
    _date = dayStart(DateTime.now());
    return load();
  }

  Future<void> setUser(String? userId) {
    _userId = userId;
    return load();
  }

  Future<void> setStatusFilter(AgendaStatusFilter filter) {
    _statusFilter = filter;
    return load();
  }

  Future<void> setListRange(DateTime? from, DateTime? to) {
    _listFrom = from == null ? null : dayStart(from);
    _listTo = to == null ? null : dayStart(to);
    return load();
  }

  AppointmentStatus? get _queryStatus => switch (_statusFilter) {
    AgendaStatusFilter.toMark ||
    AgendaStatusFilter.scheduled => AppointmentStatus.scheduled,
    AgendaStatusFilter.done => AppointmentStatus.done,
    AgendaStatusFilter.cancelled => AppointmentStatus.cancelled,
    AgendaStatusFilter.noShow => AppointmentStatus.noShow,
    AgendaStatusFilter.all => null,
  };

  Future<void> _fetch() async {
    final generation = ++_generation;
    _reloadFailure = null;
    final now = DateTime.now();
    final isList = _mode == AgendaMode.list;
    final toMark = isList && _statusFilter == AgendaStatusFilter.toMark;
    final listToEnd = _listTo == null ? null : addDays(_listTo!, 1);
    final DateTime? from = isList ? _listFrom : rangeStart;
    final DateTime? rangeTo = isList ? listToEnd : rangeEnd;
    final DateTime? to = toMark && (rangeTo == null || rangeTo.isAfter(now))
        ? now
        : rangeTo;
    try {
      if (!_lookupsLoaded) {
        final services = await _services.list();
        final users = await _users.list();
        if (generation != _generation) {
          return;
        }
        _serviceList = services;
        _userList = users;
        _lookupsLoaded = true;
      }
      final appointments = await _appointments.list(
        from: from,
        to: to,
        userId: _userId,
        status: isList ? _queryStatus : null,
      );
      if (generation != _generation) {
        return;
      }
      _appointmentList = [
        for (final appointment in appointments)
          if (toMark
              ? !appointment.endAt.isAfter(now)
              : (to == null || appointment.startAt.isBefore(to)) &&
                    (from == null || appointment.endAt.isAfter(from)))
            appointment,
      ];
      _status = LoadStatus.loaded;
    } on ApiException catch (error) {
      if (generation != _generation) {
        return;
      }
      if (_status == LoadStatus.loaded) {
        _reloadFailure = error.failure;
      } else {
        _failure = error.failure;
        _status = LoadStatus.error;
      }
    }
    notifyListeners();
  }
}
