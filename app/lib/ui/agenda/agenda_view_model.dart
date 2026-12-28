import 'package:cgg_api/generated/exports.dart';
import 'package:flutter/foundation.dart';

import '../../data/api_exception.dart';
import '../../data/appointment_repository.dart';
import '../../data/service_repository.dart';
import '../../data/session_edits.dart';
import '../../data/user_repository.dart';
import '../core/calendar.dart';
import '../core/load_status.dart';
import '../core/safe_change_notifier.dart';

enum AgendaMode { day, week, month, list }

enum AgendaStatusFilter { all, scheduled, done, cancelled, noShow }

const _editsName = 'agenda';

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
    DateTime Function() now = DateTime.now,
    required this._edits,
  }) : _now = now,
       _date = dayStart(now()),
       _loadedOn = dayStart(now()),
       _loadedFrom = dayStart(now()) {
    _restore(_edits.take(_editsName));
    _edits.register(_editsName, _view);
  }

  final SessionEdits _edits;

  final AppointmentRepository _appointments;
  final ServiceRepository _services;
  final UserRepository _users;
  final DateTime Function() _now;

  LoadStatus _status = LoadStatus.loading;
  ApiFailure _failure = ApiFailure.server;
  ApiFailure? _reloadFailure;
  AgendaMode _mode = AgendaMode.day;
  AgendaStatusFilter _statusFilter = AgendaStatusFilter.all;
  DateTime _date;

  /// Whether [_date] was the current day when it was chosen. A view left open
  /// overnight then comes back on the new day.
  bool _onToday = true;
  DateTime _loadedOn;
  DateTime _loadedFrom;
  DateTime? _listFrom;
  DateTime? _listTo;
  String? _userId;
  bool _showingPending = false;
  bool _lookupsLoaded = false;
  List<Service> _serviceList = const [];
  List<User> _userList = const [];
  List<Appointment> _appointmentList = const [];
  List<Appointment> _pendingList = const [];
  bool _pendingUnavailable = false;
  int _generation = 0;

  LoadStatus get status => _status;
  ApiFailure get failure => _failure;
  ApiFailure? get reloadFailure => _reloadFailure;
  AgendaMode get mode => _mode;
  AgendaStatusFilter get statusFilter => _statusFilter;
  DateTime get date => _date;
  DateTime get today => dayStart(_now());
  DateTime get listFrom => _listFrom ?? today;
  bool get listStartsToday => listFrom == today;
  bool get showingPending => _showingPending;
  int get pendingCount => _pendingList.length;
  bool get pendingUnavailable => _pendingUnavailable;
  bool get hasSeveralUsers => _userList.length > 1;
  DateTime? get listTo => _listTo;
  String? get userId => _userId;
  List<User> get users => _userList;

  bool get showsListFilters => _mode == AgendaMode.list && !_showingPending;

  int get activeFilterCount => [
    if (showsListFilters) _statusFilter != AgendaStatusFilter.all,
    if (showsListFilters) _listTo != null,
    _userId != null,
  ].where((isActive) => isActive).length;

  DateTime get rangeStart => switch (_mode) {
    AgendaMode.week => weekStart(_date),
    AgendaMode.month => monthStart(_date),
    AgendaMode.day || AgendaMode.list => _date,
  };

  DateTime get rangeEnd => switch (_mode) {
    AgendaMode.week => addDays(rangeStart, daysPerWeek),
    AgendaMode.month => addMonths(_date, 1),
    AgendaMode.day || AgendaMode.list => addDays(rangeStart, 1),
  };

  List<DateTime> get monthDays => [
    for (var offset = 0; offset < monthEnd(_date).day; offset++)
      addDays(monthStart(_date), offset),
  ];

  List<Appointment> appointmentsOn(DateTime day) => [
    for (final appointment in _sorted)
      if (_overlaps(appointment, day, addDays(day, 1))) appointment,
  ];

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

  int markedCountOn(DateTime day) => appointmentsOn(day)
      .where((appointment) => appointment.status != AppointmentStatus.cancelled)
      .length;

  List<Appointment> get _sorted =>
      [..._appointmentList]..sort((a, b) => a.startAt.compareTo(b.startAt));

  List<AgendaDay> get days {
    final clampTo = switch (_mode) {
      AgendaMode.list => _showingPending ? null : _loadedFrom,
      _ => rangeStart,
    };
    final days = <AgendaDay>[];
    for (final appointment in _sorted) {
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

  /// The view to come back to after a login, null for the initial one.
  Map<String, Object?>? _view() {
    if (_mode == AgendaMode.day &&
        _statusFilter == AgendaStatusFilter.all &&
        _onToday &&
        _listFrom == null &&
        _listTo == null &&
        _userId == null) {
      return null;
    }
    return {
      'mode': _mode.name,
      'status': _statusFilter.name,
      'date': _onToday ? null : _date.toIso8601String(),
      'listFrom': _listFrom?.toIso8601String(),
      'listTo': _listTo?.toIso8601String(),
      'userId': _userId,
      'pending': _showingPending,
    };
  }

  void _restore(Map<String, Object?>? view) {
    if (view case {
      'mode': final String modeName,
      'status': final String statusName,
      'date': final String? dateText,
      'listFrom': final String? fromText,
      'listTo': final String? toText,
      'userId': final String? userId,
      'pending': final bool pending,
    }) {
      final mode = AgendaMode.values.asNameMap()[modeName];
      final statusFilter = AgendaStatusFilter.values.asNameMap()[statusName];
      final date = DateTime.tryParse(dateText ?? '');
      final from = DateTime.tryParse(fromText ?? '');
      final to = DateTime.tryParse(toText ?? '');
      if (mode == null ||
          statusFilter == null ||
          (dateText != null && date == null) ||
          (fromText != null && from == null) ||
          (toText != null && to == null)) {
        return;
      }
      _mode = mode;
      _statusFilter = statusFilter;
      if (date != null) {
        _setDate(date);
      }
      _listFrom = from;
      _listTo = to;
      _userId = userId;
      _showingPending = pending;
    }
  }

  @override
  void dispose() {
    _edits.unregister(_editsName, _view);
    super.dispose();
  }

  Future<void> load() async {
    _status = LoadStatus.loading;
    notifyListeners();
    await _fetch();
  }

  Future<void> refresh() => _fetch();

  Future<ApiFailure?> refreshIfDayChanged() async {
    if (_loadedOn == today) {
      return null;
    }
    await _fetch();
    return _reloadFailure;
  }

  Future<void> setMode(AgendaMode mode) {
    _mode = mode;
    _showingPending = false;
    return load();
  }

  Future<void> previous() => _move(-1);

  Future<void> next() => _move(1);

  void _setDate(DateTime date) {
    _date = date;
    _onToday = date == today;
  }

  Future<void> _move(int steps) {
    _setDate(switch (_mode) {
      AgendaMode.week => addDays(_date, steps * daysPerWeek),
      AgendaMode.month => _dayInMonth(addMonths(_date, steps)),
      AgendaMode.day || AgendaMode.list => addDays(_date, steps),
    });
    return load();
  }

  DateTime _dayInMonth(DateTime month) =>
      monthStart(today) == month ? today : month;

  Future<void> goToToday() {
    _setDate(today);
    return load();
  }

  void selectDay(DateTime day) {
    _setDate(dayStart(day));
    notifyListeners();
  }

  Future<void> showPending() {
    _showingPending = true;
    return load();
  }

  Future<void> hidePending() {
    _showingPending = false;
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

  Future<void> setListFrom(DateTime? from) {
    final day = from == null ? null : dayStart(from);
    _listFrom = day == today ? null : day;
    return load();
  }

  Future<void> setListTo(DateTime? to) {
    _listTo = to == null ? null : dayStart(to);
    return load();
  }

  Future<void> clearFilters() {
    if (showsListFilters) {
      _statusFilter = AgendaStatusFilter.all;
      _listTo = null;
    }
    _userId = null;
    return load();
  }

  AppointmentStatus? get _queryStatus => switch (_statusFilter) {
    AgendaStatusFilter.scheduled => AppointmentStatus.scheduled,
    AgendaStatusFilter.done => AppointmentStatus.done,
    AgendaStatusFilter.cancelled => AppointmentStatus.cancelled,
    AgendaStatusFilter.noShow => AppointmentStatus.noShow,
    AgendaStatusFilter.all => null,
  };

  bool _overlaps(Appointment appointment, DateTime from, DateTime? to) =>
      appointment.endAt.isAfter(from) &&
      (to == null || appointment.startAt.isBefore(to));

  Future<List<Appointment>> _fetchPending() async {
    final now = _now();
    final appointments = await _appointments.list(
      to: now,
      userId: _userId,
      status: AppointmentStatus.scheduled,
    );
    return [
      for (final appointment in appointments)
        if (!appointment.endAt.isAfter(now)) appointment,
    ];
  }

  Future<({List<Appointment> items, ApiFailure? failure})>
  _countPending() async {
    try {
      return (items: await _fetchPending(), failure: null);
    } on ApiException catch (error) {
      return (items: const <Appointment>[], failure: error.failure);
    }
  }

  Future<List<Appointment>> _fetchRange(DateTime listStart) async {
    final isList = _mode == AgendaMode.list;
    final from = isList ? listStart : rangeStart;
    final listEnd = _listTo == null ? null : addDays(_listTo!, 1);
    final to = isList ? listEnd : rangeEnd;
    final appointments = await _appointments.list(
      from: from,
      to: to,
      userId: _userId,
      status: isList ? _queryStatus : null,
    );
    return [
      for (final appointment in appointments)
        if (_overlaps(appointment, from, to)) appointment,
    ];
  }

  Future<void> _fetch() async {
    final generation = ++_generation;
    _reloadFailure = null;
    final loadingOn = today;
    final listStart = listFrom;
    if (_listTo?.isBefore(listStart) ?? false) {
      _listTo = null;
    }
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
      final isList = _mode == AgendaMode.list;
      final showsPending = isList && _showingPending;
      final counting = isList && !showsPending ? _countPending() : null;
      final shown = showsPending
          ? await _fetchPending()
          : await _fetchRange(listStart);
      final counted = await counting;
      if (generation != _generation) {
        return;
      }
      _loadedOn = loadingOn;
      _loadedFrom = listStart;
      _reloadFailure = counted?.failure;
      _pendingUnavailable = counted?.failure != null;
      _pendingList = showsPending ? shown : counted?.items ?? const [];
      _appointmentList = shown;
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
