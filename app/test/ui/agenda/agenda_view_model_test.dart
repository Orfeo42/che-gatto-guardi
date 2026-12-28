import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/data/session_edits.dart';
import 'package:che_gatto_guardi/ui/agenda/agenda_view_model.dart';
import 'package:che_gatto_guardi/ui/core/calendar.dart';
import 'package:che_gatto_guardi/ui/core/load_status.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_repositories.dart';
import '../../fake_session_browser.dart';
import '../../fake_user_repository.dart';

final _wednesday = DateTime(2026, 12, 23);
final _monday = DateTime(2026, 12, 21);
final _tuesday = DateTime(2026, 12, 22);
final _thursday = DateTime(2026, 12, 24);
final _friday = DateTime(2026, 12, 25);
final _noon = DateTime(2026, 12, 23, _noonHour);
final _nextMonday = DateTime(2026, 12, 28);
final _previousMonday = DateTime(2026, 12, 14);
final _rangeFrom = DateTime(2026, 12, 1);
const _eveningHour = 22;
const _overnightHours = 12;
const _boundaryHours = 2;
const _runningMinutes = 10;
const _noonHour = 12;
const _halfHour = 30;
const _morningHour = 8;
const _pastDays = 3;
const _futureDays = 2;

class _GatedAppointmentRepository extends FakeAppointmentRepository {
  final gate = Completer<void>();
  bool gateFirstCall = false;
  int calls = 0;

  @override
  Future<List<Appointment>> list({
    DateTime? from,
    DateTime? to,
    String? userId,
    AppointmentStatus? status,
    String? customerId,
  }) async {
    calls++;
    final isGated = gateFirstCall && calls == 1;
    final result = await super.list(
      from: from,
      to: to,
      userId: userId,
      status: status,
      customerId: customerId,
    );
    if (isGated) {
      await gate.future;
    }
    return result;
  }
}

class _FailingPendingRepository extends FakeAppointmentRepository {
  bool failPending = false;

  @override
  Future<List<Appointment>> list({
    DateTime? from,
    DateTime? to,
    String? userId,
    AppointmentStatus? status,
    String? customerId,
  }) async {
    if (failPending && from == null) {
      throw const ApiException(ApiFailure.server);
    }
    return super.list(
      from: from,
      to: to,
      userId: userId,
      status: status,
      customerId: customerId,
    );
  }
}

class _GatedPendingRepository extends FakeAppointmentRepository {
  final gate = Completer<void>();

  @override
  Future<List<Appointment>> list({
    DateTime? from,
    DateTime? to,
    String? userId,
    AppointmentStatus? status,
    String? customerId,
  }) async {
    final result = await super.list(
      from: from,
      to: to,
      userId: userId,
      status: status,
      customerId: customerId,
    );
    if (from == null) {
      await gate.future;
    }
    return result;
  }
}

class _LateFailureRepository extends FakeAppointmentRepository {
  final gate = Completer<void>();
  int calls = 0;

  @override
  Future<List<Appointment>> list({
    DateTime? from,
    DateTime? to,
    String? userId,
    AppointmentStatus? status,
    String? customerId,
  }) async {
    calls++;
    if (calls == 1) {
      await gate.future;
      throw const ApiException(ApiFailure.network);
    }
    return super.list(
      from: from,
      to: to,
      userId: userId,
      status: status,
      customerId: customerId,
    );
  }
}

List<String> _ids(AgendaViewModel viewModel) => [
  for (final day in viewModel.days)
    for (final item in day.appointments) item.id,
];

List<DateTime> _markedDays(AgendaViewModel viewModel) => [
  for (final day in viewModel.monthDays)
    if (viewModel.appointmentsOn(day).isNotEmpty) day,
];

void main() {
  late FakeAppointmentRepository appointments;
  late FakeServiceRepository services;
  late FakeUserRepository users;
  late AgendaViewModel viewModel;

  setUp(() {
    appointments = FakeAppointmentRepository();
    services = FakeServiceRepository();
    users = FakeUserRepository();
    viewModel = AgendaViewModel(
      appointments,
      services,
      users,
      now: () => _wednesday,
      edits: SessionEdits(null),
    );
  });

  test('day mode requests the local day and fills the lookups', () async {
    await viewModel.load();

    expect(viewModel.status, LoadStatus.loaded);
    final call = appointments.listCalls.single;
    expect(call.from, _wednesday);
    expect(call.to, _thursday);
    expect(call.status, isNull);
    expect(call.userId, isNull);
    expect(viewModel.serviceName(serviceId), 'Walk');
    expect(viewModel.userName(otherUserId), otherUserName);
    expect(viewModel.users, [localUser, otherUser]);
  });

  test('week mode starts on Monday and spans seven days', () async {
    await viewModel.setMode(AgendaMode.week);

    expect(viewModel.rangeStart, _monday);
    expect(viewModel.rangeEnd, _nextMonday);
    final call = appointments.listCalls.last;
    expect(call.from, _monday);
    expect(call.to, _nextMonday);
  });

  test('previous, next and today move by the mode step', () async {
    await viewModel.load();

    await viewModel.next();
    expect(viewModel.date, _thursday);
    await viewModel.previous();
    await viewModel.previous();
    expect(viewModel.date, _tuesday);

    await viewModel.setMode(AgendaMode.week);
    await viewModel.next();
    expect(viewModel.rangeStart, _nextMonday);
    await viewModel.previous();
    await viewModel.previous();
    expect(viewModel.rangeStart, _previousMonday);

    await viewModel.goToToday();
    expect(viewModel.date, _wednesday);
  });

  test('lookups are fetched once across navigation', () async {
    await viewModel.load();
    await viewModel.next();
    await viewModel.setMode(AgendaMode.week);

    expect(users.listCalls, 1);
    expect(appointments.listCalls, hasLength(3));
  });

  test('appointments are grouped by day in time order', () async {
    appointments.appointments = [
      buildAppointment(
        id: 'late',
        startAt: _wednesday.add(const Duration(hours: _noonHour)),
      ),
      buildAppointment(
        id: 'next-day',
        startAt: _thursday.add(const Duration(hours: _morningHour)),
      ),
      buildAppointment(
        id: 'early',
        startAt: _wednesday.add(const Duration(hours: _morningHour)),
      ),
    ];
    await viewModel.setMode(AgendaMode.week);

    final days = viewModel.days;
    expect([for (final day in days) day.day], [_wednesday, _thursday]);
    expect(
      [for (final item in days.first.appointments) item.id],
      ['early', 'late'],
    );
  });

  test('an appointment from the previous day joins the first day', () async {
    appointments.appointments = [
      buildAppointment(
        id: 'overnight',
        startAt: _tuesday.add(const Duration(hours: _eveningHour)),
        length: const Duration(hours: _overnightHours),
      ),
    ];
    await viewModel.load();

    expect(viewModel.days.single.day, _wednesday);
    expect(viewModel.days.single.appointments.single.id, 'overnight');
  });

  test('an appointment starting exactly at the range end is dropped', () async {
    appointments.appointments = [
      buildAppointment(id: 'boundary', startAt: _thursday),
    ];
    await viewModel.load();

    expect(viewModel.days, isEmpty);
  });

  test('an appointment ending exactly at the range start is dropped', () async {
    appointments.appointments = [
      buildAppointment(
        id: 'boundary',
        startAt: _tuesday.add(const Duration(hours: _eveningHour)),
        length: const Duration(hours: _boundaryHours),
      ),
    ];
    await viewModel.load();

    expect(viewModel.days, isEmpty);
  });

  test('the assignee filter is sent to the repository', () async {
    await viewModel.setUser(otherUserId);

    expect(appointments.listCalls.last.userId, otherUserId);
    expect(viewModel.userId, otherUserId);
  });

  group('list mode', () {
    final ended = buildAppointment(
      id: 'ended',
      startAt: _wednesday.subtract(const Duration(days: _pastDays)),
    );
    final oldest = buildAppointment(
      id: 'oldest',
      startAt: _wednesday.subtract(const Duration(days: _pastDays * 2)),
    );
    final running = buildAppointment(
      id: 'running',
      startAt: _noon.subtract(const Duration(minutes: _runningMinutes)),
    );
    final upcoming = buildAppointment(
      id: 'upcoming',
      startAt: _wednesday.add(const Duration(days: _futureDays)),
    );
    final finished = buildAppointment(
      id: 'finished',
      startAt: _thursday.add(const Duration(hours: _morningHour)),
      status: AppointmentStatus.done,
    );

    late AgendaViewModel model;

    setUp(() async {
      appointments.appointments = [upcoming, finished, running, ended, oldest];
      model = AgendaViewModel(
        appointments,
        services,
        users,
        now: () => _noon,
        edits: SessionEdits(null),
      );
      await model.setMode(AgendaMode.list);
    });

    test('shows everything from today without touching a filter', () {
      expect(model.statusFilter, AgendaStatusFilter.all);
      expect(model.listStartsToday, isTrue);
      expect(model.activeFilterCount, 0);
      final call = appointments.listCalls.last;
      expect(call.from, _wednesday);
      expect(call.to, isNull);
      expect(call.status, isNull);
      expect(_ids(model), ['running', 'finished', 'upcoming']);
      expect(
        [for (final day in model.days) day.day],
        [_wednesday, _thursday, _friday],
      );
    });

    test('counts the past appointments still to be marked', () {
      expect(model.pendingCount, 2);
    });

    test('the pending view lists them from the oldest and goes back', () async {
      await model.showPending();

      expect(model.showingPending, isTrue);
      expect(_ids(model), ['oldest', 'ended']);
      expect(appointments.listCalls.last.status, AppointmentStatus.scheduled);
      expect(appointments.listCalls.last.to, _noon);

      await model.hidePending();

      expect(model.showingPending, isFalse);
      expect(_ids(model), ['running', 'finished', 'upcoming']);
    });

    test('changing the view leaves the pending one', () async {
      await model.showPending();

      await model.setMode(AgendaMode.week);

      expect(model.showingPending, isFalse);
    });

    test('an earlier start date shows the earlier appointments', () async {
      await model.setListFrom(_previousMonday);

      expect(model.listStartsToday, isFalse);
      expect(appointments.listCalls.last.from, _previousMonday);
      expect(_ids(model), [
        'oldest',
        'ended',
        'running',
        'finished',
        'upcoming',
      ]);

      await model.setListFrom(null);
      expect(model.listFrom, _wednesday);
    });

    test('picking today as start date is the default again', () async {
      await model.setListFrom(_noon);

      expect(model.listStartsToday, isTrue);
    });

    test('a running multi-day appointment is listed under the start', () async {
      appointments.appointments = [
        buildAppointment(
          id: 'long',
          startAt: _monday,
          length: const Duration(days: _pastDays),
        ),
      ];

      await model.refresh();

      expect(model.days.single.day, _wednesday);
    });

    test('the status filter is sent and counted as active', () async {
      await model.setStatusFilter(AgendaStatusFilter.done);

      expect(appointments.listCalls.last.status, AppointmentStatus.done);
      expect(_ids(model), ['finished']);
      expect(model.activeFilterCount, 1);
    });

    test('the end date covers the whole last day', () async {
      await model.setListTo(_thursday.add(const Duration(hours: _noonHour)));

      expect(appointments.listCalls.last.to, _friday);
      expect(model.activeFilterCount, 1);

      await model.setListTo(null);
      expect(appointments.listCalls.last.to, isNull);
    });

    test('a start moved past the end clears the end', () async {
      await model.setListTo(_thursday);
      expect(_ids(model), ['running', 'finished']);
      expect(model.activeFilterCount, 1);

      await model.setListFrom(_friday);

      expect(model.listTo, isNull);
      expect(appointments.listCalls.last.to, isNull);
      expect(_ids(model), ['upcoming']);
      expect(model.activeFilterCount, 0);
    });

    test('a start on the end day keeps the end', () async {
      await model.setListTo(_thursday);

      await model.setListFrom(_thursday);

      expect(model.listTo, _thursday);
      expect(appointments.listCalls.last.to, _friday);
      expect(_ids(model), ['finished']);
      expect(model.activeFilterCount, 1);
    });

    test('going back to today clears an end before today', () async {
      await model.setListFrom(_previousMonday);
      await model.setListTo(_tuesday);
      expect(model.activeFilterCount, 1);

      await model.setListFrom(null);

      expect(model.listTo, isNull);
      expect(_ids(model), ['running', 'finished', 'upcoming']);
      expect(model.activeFilterCount, 0);
    });

    test('clearing the filters restores the whole list', () async {
      await model.setStatusFilter(AgendaStatusFilter.done);
      await model.setListTo(_thursday);
      await model.setUser(otherUserId);
      expect(model.activeFilterCount, 3);

      await model.clearFilters();

      expect(model.activeFilterCount, 0);
      expect(_ids(model), ['running', 'finished', 'upcoming']);
    });

    test('the assignee filter applies to the pending counter too', () async {
      await model.setUser(otherUserId);

      expect(model.pendingCount, 0);
      expect(_ids(model), isEmpty);
    });
  });

  group('day change', () {
    late DateTime now;
    late _FailingPendingRepository repository;
    late AgendaViewModel model;

    setUp(() async {
      now = _noon;
      repository = _FailingPendingRepository()
        ..appointments = [
          buildAppointment(id: 'today', startAt: _noon),
          buildAppointment(id: 'later', startAt: _friday),
        ];
      model = AgendaViewModel(
        repository,
        services,
        users,
        now: () => now,
        edits: SessionEdits(null),
      );
      await model.setMode(AgendaMode.list);
    });

    test('old data stays on its day until new data arrives', () async {
      now = _thursday.add(const Duration(hours: _morningHour));
      repository.listFailure = ApiFailure.network;

      await model.refreshIfDayChanged();

      expect(model.days.first.day, _wednesday);
    });

    test('a new day reloads from that day', () async {
      now = _thursday.add(const Duration(hours: _morningHour));

      await model.refreshIfDayChanged();

      expect(repository.listCalls.last.from, _thursday);
      expect(_ids(model), ['later']);
      expect(model.pendingCount, 1);
    });

    final reloads = <String, Future<void> Function(AgendaViewModel)>{
      'the check for a new day': (model) => model.refreshIfDayChanged(),
      'a refresh': (model) => model.refresh(),
    };
    for (final MapEntry(key: reload, value: run) in reloads.entries) {
      test('a day past the end clears it on $reload', () async {
        await model.setListTo(_wednesday);
        expect(_ids(model), ['today']);
        expect(model.activeFilterCount, 1);
        now = _thursday;

        await run(model);

        expect(model.listTo, isNull);
        expect(repository.listCalls.last.to, isNull);
        expect(_ids(model), ['later']);
        expect(model.activeFilterCount, 0);
      });
    }

    test('a new day that is the end day keeps the end', () async {
      await model.setListTo(_thursday);
      now = _thursday;

      await model.refreshIfDayChanged();

      expect(model.listTo, _thursday);
      expect(model.activeFilterCount, 1);
    });

    test('a new day keeps the end of a chosen start', () async {
      await model.setListFrom(_monday);
      await model.setListTo(_wednesday);
      now = _thursday;

      await model.refreshIfDayChanged();

      expect(model.listTo, _wednesday);
    });

    test('the same day does not reload', () async {
      final calls = repository.listCalls.length;

      await model.refreshIfDayChanged();

      expect(repository.listCalls, hasLength(calls));
    });

    test('the new day is reloaded only once', () async {
      now = _thursday;
      await model.refreshIfDayChanged();
      final calls = repository.listCalls.length;

      await model.refreshIfDayChanged();

      expect(repository.listCalls, hasLength(calls));
    });

    test('a failing reload of a new day is returned', () async {
      now = _thursday;
      repository.listFailure = ApiFailure.network;

      expect(await model.refreshIfDayChanged(), ApiFailure.network);
    });

    test('a failing counter keeps the list', () async {
      repository.failPending = true;

      await model.load();

      expect(model.status, LoadStatus.loaded);
      expect(model.pendingUnavailable, isTrue);
      expect(model.reloadFailure, ApiFailure.server);
      expect(model.pendingCount, 0);
      expect(_ids(model), ['today', 'later']);

      repository.failPending = false;
      await model.refresh();
      expect(model.pendingUnavailable, isFalse);
    });

    test('a failing pending view is an error', () async {
      repository.failPending = true;

      await model.showPending();

      expect(model.status, LoadStatus.error);
    });
  });

  test('the list and the past ones are requested together', () async {
    final gated = _GatedPendingRepository();
    final model = AgendaViewModel(
      gated,
      services,
      users,
      now: () => _noon,
      edits: SessionEdits(null),
    );

    final loading = model.setMode(AgendaMode.list);
    await Future<void>.delayed(Duration.zero);

    expect(gated.listCalls, hasLength(2));
    expect(model.status, LoadStatus.loading);
    gated.gate.complete();
    await loading;
    expect(model.status, LoadStatus.loaded);
  });

  test('a late failure does not overwrite a newer answer', () async {
    final late = _LateFailureRepository();
    final model = AgendaViewModel(
      late,
      services,
      users,
      now: () => _wednesday,
      edits: SessionEdits(null),
    );

    final first = model.load();
    await Future<void>.delayed(Duration.zero);
    await model.next();
    late.gate.complete();
    await first;

    expect(model.status, LoadStatus.loaded);
    expect(model.reloadFailure, isNull);
  });

  test('server times in UTC are grouped by the local day', () async {
    appointments.appointments = [
      buildAppointment(startAt: DateTime(2026, 12, 24, 0, _halfHour).toUtc()),
    ];

    await viewModel.setMode(AgendaMode.list);

    expect(viewModel.days.single.day, _thursday);
  });

  test('cancelled appointments are listed but not marked', () async {
    appointments.appointments = [
      buildAppointment(startAt: _noon, status: AppointmentStatus.cancelled),
    ];

    await viewModel.setMode(AgendaMode.month);

    expect(viewModel.appointmentsOn(_wednesday), hasLength(1));
    expect(viewModel.markedCountOn(_wednesday), 0);
  });

  group('month mode', () {
    late AgendaViewModel model;

    AgendaViewModel buildModel(DateTime now) => AgendaViewModel(
      appointments,
      services,
      users,
      now: () => now,
      edits: SessionEdits(null),
    );

    setUp(() {
      model = buildModel(_wednesday);
    });

    test('requests the whole month and selects today', () async {
      await model.setMode(AgendaMode.month);

      final call = appointments.listCalls.single;
      expect(call.from, _rangeFrom);
      expect(call.to, DateTime(2027));
      expect(call.status, isNull);
      expect(model.date, _wednesday);
      expect(model.monthDays.first, _rangeFrom);
      expect(model.monthDays.last, DateTime(2026, 12, 31));
    });

    test('moves between months across the year and back to today', () async {
      await model.setMode(AgendaMode.month);

      await model.next();
      expect(model.date, DateTime(2027));
      expect(appointments.listCalls.last.to, DateTime(2027, 2));

      await model.previous();
      expect(model.date, _wednesday);

      await model.previous();
      expect(model.date, DateTime(2026, 11));

      await model.goToToday();
      expect(model.date, _wednesday);
      expect(appointments.listCalls.last.from, _rangeFrom);
    });

    test('a multi-day appointment marks each of its days', () async {
      appointments.appointments = [
        buildAppointment(
          startAt: _monday.add(const Duration(hours: _eveningHour)),
          length: const Duration(days: _futureDays),
        ),
      ];

      await model.setMode(AgendaMode.month);

      expect(_markedDays(model), [_monday, _tuesday, _wednesday]);
    });

    test('an end at midnight does not mark the following day', () async {
      appointments.appointments = [
        buildAppointment(
          startAt: _monday.add(const Duration(hours: _eveningHour)),
          length: const Duration(hours: _boundaryHours),
        ),
      ];

      await model.setMode(AgendaMode.month);

      expect(_markedDays(model), [_monday]);
    });

    test('an appointment from the previous month marks its days', () async {
      appointments.appointments = [
        buildAppointment(
          startAt: DateTime(2026, 11, 29, _noonHour),
          length: const Duration(days: _pastDays),
        ),
      ];

      await model.setMode(AgendaMode.month);

      expect(_markedDays(model), [_rangeFrom, DateTime(2026, 12, 2)]);
    });

    for (final change in [DateTime(2026, 10, 25), DateTime(2027, 3, 28)]) {
      test('the days are whole around the clock change of $change', () async {
        final before = addDays(change, -1);
        final after = addDays(change, 1);
        appointments.appointments = [
          buildAppointment(
            startAt: DateTime(before.year, before.month, before.day, 12),
            length: const Duration(days: _futureDays),
          ),
        ];
        final month = buildModel(change);

        await month.setMode(AgendaMode.month);

        expect(month.monthDays, hasLength(monthEnd(change).day));
        expect(month.monthDays.every((day) => day == dayStart(day)), isTrue);
        expect(_markedDays(month), [before, change, after]);
      });
    }

    test('selecting a day does not load again', () async {
      await model.setMode(AgendaMode.month);

      model.selectDay(_thursday);

      expect(model.date, _thursday);
      expect(appointments.listCalls, hasLength(1));
    });

    test('the list status filter is not sent nor cleared', () async {
      await model.setMode(AgendaMode.list);
      await model.setStatusFilter(AgendaStatusFilter.done);
      await model.setListTo(_thursday);

      await model.setMode(AgendaMode.month);

      expect(appointments.listCalls.last.status, isNull);
      expect(model.activeFilterCount, 0);

      await model.clearFilters();

      expect(model.statusFilter, AgendaStatusFilter.done);
      expect(model.listTo, _thursday);
    });

    test('the assignee filter applies and is counted', () async {
      appointments.appointments = [buildAppointment(startAt: _wednesday)];
      await model.setMode(AgendaMode.month);

      await model.setUser(otherUserId);

      expect(appointments.listCalls.last.userId, otherUserId);
      expect(model.activeFilterCount, 1);
      expect(_markedDays(model), isEmpty);
    });

    test('a failing month is an error', () async {
      appointments.listFailure = ApiFailure.network;

      await model.setMode(AgendaMode.month);

      expect(model.status, LoadStatus.error);
      expect(model.failure, ApiFailure.network);
    });

    test('a slow answer for an old month is ignored', () async {
      final gated = _GatedAppointmentRepository()
        ..gateFirstCall = true
        ..appointments = [buildAppointment(startAt: _wednesday)];
      final slow = AgendaViewModel(
        gated,
        services,
        users,
        now: () => _wednesday,
        edits: SessionEdits(null),
      );

      final first = slow.setMode(AgendaMode.month);
      await Future<void>.delayed(Duration.zero);
      await slow.next();
      gated.gate.complete();
      await first;

      expect(slow.date, DateTime(2027));
      expect(slow.appointmentsOn(_wednesday), isEmpty);
    });
  });

  group('failures', () {
    test('a failing first load is an error with the failure kind', () async {
      appointments.listFailure = ApiFailure.network;

      await viewModel.load();

      expect(viewModel.status, LoadStatus.error);
      expect(viewModel.failure, ApiFailure.network);
    });

    test('a failing lookup is an error too', () async {
      users.failing = true;

      await viewModel.load();

      expect(viewModel.status, LoadStatus.error);
    });

    test('a failed refresh keeps the loaded data', () async {
      appointments.appointments = [
        buildAppointment(
          startAt: _wednesday.add(const Duration(hours: _noonHour)),
        ),
      ];
      await viewModel.load();

      appointments.listFailure = ApiFailure.server;
      await viewModel.refresh();

      expect(viewModel.status, LoadStatus.loaded);
      expect(viewModel.reloadFailure, ApiFailure.server);
      expect(viewModel.days, hasLength(1));

      appointments.listFailure = null;
      await viewModel.refresh();
      expect(viewModel.reloadFailure, isNull);
    });

    test('retry after an error loads the data', () async {
      appointments.listFailure = ApiFailure.server;
      await viewModel.load();

      appointments.listFailure = null;
      await viewModel.load();

      expect(viewModel.status, LoadStatus.loaded);
    });

    test('a stale response does not overwrite a newer one', () async {
      final gated = _GatedAppointmentRepository()
        ..gateFirstCall = true
        ..appointments = [
          buildAppointment(
            id: 'wednesday',
            startAt: _wednesday.add(const Duration(hours: _noonHour)),
          ),
        ];
      final model = AgendaViewModel(
        gated,
        services,
        users,
        now: () => _wednesday,
        edits: SessionEdits(null),
      );

      final first = model.load();
      await Future<void>.delayed(Duration.zero);
      await model.next();
      gated.gate.complete();
      await first;

      expect(model.date, _thursday);
      expect(model.days, isEmpty);
      expect(model.status, LoadStatus.loaded);
    });
  });

  test('an unknown service falls back to its id', () async {
    await viewModel.load();

    expect(viewModel.serviceName('missing'), 'missing');
    expect(viewModel.userName('missing'), 'missing');
  });

  test('the appointments to mark come back after a login', () async {
    final browser = FakeSessionBrowser();
    final edits = SessionEdits(browser);
    AgendaViewModel open([SessionEdits? loaded]) => AgendaViewModel(
      appointments,
      services,
      users,
      now: () => _wednesday,
      edits: loaded ?? edits,
    );
    final before = open();
    await before.setMode(AgendaMode.list);
    await before.showPending();
    edits.save();
    before.dispose();

    final after = open(SessionEdits(browser)..takeStored());

    expect(after.mode, AgendaMode.list);
    expect(after.showingPending, isTrue);
    after.dispose();
  });

  test('the view comes back after a login', () async {
    final browser = FakeSessionBrowser();
    final edits = SessionEdits(browser);
    AgendaViewModel open([SessionEdits? loaded]) => AgendaViewModel(
      appointments,
      services,
      users,
      now: () => _wednesday,
      edits: loaded ?? edits,
    );
    final before = open();
    edits.save();
    expect(browser.storage, isEmpty);
    await before.setMode(AgendaMode.list);
    await before.setStatusFilter(AgendaStatusFilter.done);
    await before.setListFrom(_rangeFrom);
    await before.setListTo(_previousMonday);
    await before.setUser(fakeUserId);
    await before.next();
    edits.save();
    before.dispose();

    final after = open(SessionEdits(browser)..takeStored());

    expect(after.mode, AgendaMode.list);
    expect(after.statusFilter, AgendaStatusFilter.done);
    expect(after.date, _thursday);
    expect(after.listFrom, _rangeFrom);
    expect(after.listTo, _previousMonday);
    expect(after.userId, fakeUserId);
    expect(browser.storage, isEmpty);
    after.dispose();
  });

  for (final mode in [AgendaMode.day, AgendaMode.week]) {
    test(
      'a filtered ${mode.name} on today comes back on the new day',
      () async {
        final browser = FakeSessionBrowser();
        final edits = SessionEdits(browser);
        final before = AgendaViewModel(
          appointments,
          services,
          users,
          now: () => _wednesday,
          edits: edits,
        );
        await before.setMode(mode);
        await before.setStatusFilter(AgendaStatusFilter.done);
        edits.save();
        before.dispose();

        final after = AgendaViewModel(
          appointments,
          services,
          users,
          now: () => _thursday,
          edits: SessionEdits(browser)..takeStored(),
        );

        expect(after.mode, mode);
        expect(after.statusFilter, AgendaStatusFilter.done);
        expect(after.date, _thursday);
        after.dispose();
      },
    );
  }

  test('a date the user moved to comes back as that date', () async {
    final browser = FakeSessionBrowser();
    final edits = SessionEdits(browser);
    final before = AgendaViewModel(
      appointments,
      services,
      users,
      now: () => _wednesday,
      edits: edits,
    );
    await before.next();
    edits.save();
    before.dispose();

    final after = AgendaViewModel(
      appointments,
      services,
      users,
      now: () => _nextMonday,
      edits: SessionEdits(browser)..takeStored(),
    );

    expect(after.date, _thursday);
    after.dispose();
  });

  final waysToToday = <String, Future<void> Function(AgendaViewModel)>{
    'the today button': (model) => model.goToToday(),
    'the arrows': (model) async {
      await model.next();
      await model.previous();
    },
    'the month': (model) async => model.selectDay(_thursday),
  };
  for (final MapEntry(key: way, value: go) in waysToToday.entries) {
    test('a later day reached with $way comes back as today', () async {
      final browser = FakeSessionBrowser();
      final edits = SessionEdits(browser);
      var now = _wednesday;
      final before = AgendaViewModel(
        appointments,
        services,
        users,
        now: () => now,
        edits: edits,
      );
      await before.setMode(AgendaMode.month);
      now = _thursday;
      await before.goToToday();
      await go(before);
      now = _friday;
      edits.save();
      before.dispose();

      final after = AgendaViewModel(
        appointments,
        services,
        users,
        now: () => now,
        edits: SessionEdits(browser)..takeStored(),
      );

      expect(after.mode, AgendaMode.month);
      expect(after.date, _friday);
      after.dispose();
    });
  }
}
