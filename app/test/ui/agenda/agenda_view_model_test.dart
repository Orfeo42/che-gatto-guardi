import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/ui/agenda/agenda_view_model.dart';
import 'package:che_gatto_guardi/ui/core/calendar.dart';
import 'package:che_gatto_guardi/ui/core/load_status.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_repositories.dart';
import '../../fake_user_repository.dart';

final _wednesday = DateTime(2026, 12, 23);
final _monday = DateTime(2026, 12, 21);
final _tuesday = DateTime(2026, 12, 22);
final _thursday = DateTime(2026, 12, 24);
final _nextMonday = DateTime(2026, 12, 28);
final _previousMonday = DateTime(2026, 12, 14);
final _rangeFrom = DateTime(2026, 12, 1);
final _rangeTo = DateTime(2026, 12, 3);
final _rangeAfterTo = DateTime(2026, 12, 4);
const _eveningHour = 22;
const _overnightHours = 12;
const _boundaryHours = 2;
const _runningMinutes = 10;
const _afterNoonHours = 15;
const _toleranceSeconds = 1;
const _noonHour = 12;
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
      today: _wednesday,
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

    await viewModel.today();
    expect(viewModel.date, dayStart(DateTime.now()));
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
    final now = DateTime.now();
    final ended = buildAppointment(
      id: 'ended',
      startAt: now.subtract(const Duration(days: _pastDays)),
    );
    final running = buildAppointment(
      id: 'running',
      startAt: now.subtract(const Duration(minutes: _runningMinutes)),
    );
    final upcoming = buildAppointment(
      id: 'upcoming',
      startAt: now.add(const Duration(days: _futureDays)),
    );
    final finished = buildAppointment(
      id: 'finished',
      startAt: now.subtract(const Duration(days: _pastDays)),
      status: AppointmentStatus.done,
    );

    setUp(() {
      appointments.appointments = [ended, running, upcoming, finished];
    });

    test('defaults to scheduled appointments that already ended', () async {
      await viewModel.setMode(AgendaMode.list);

      expect(viewModel.statusFilter, AgendaStatusFilter.toMark);
      final call = appointments.listCalls.last;
      expect(call.status, AppointmentStatus.scheduled);
      expect(call.from, isNull);
      expect(call.to, isNotNull);
      expect(
        call.to!.isAfter(
          now.subtract(const Duration(seconds: _toleranceSeconds)),
        ),
        isTrue,
      );
      expect(
        [
          for (final day in viewModel.days)
            for (final item in day.appointments) item.id,
        ],
        ['ended'],
      );
    });

    test('scheduled shows the upcoming ones too', () async {
      await viewModel.setMode(AgendaMode.list);
      await viewModel.setStatusFilter(AgendaStatusFilter.scheduled);

      expect(appointments.listCalls.last.status, AppointmentStatus.scheduled);
      expect(appointments.listCalls.last.to, isNull);
      expect(
        [
          for (final day in viewModel.days)
            for (final item in day.appointments) item.id,
        ],
        ['ended', 'running', 'upcoming'],
      );
    });

    test('all sends no status and done sends done', () async {
      await viewModel.setMode(AgendaMode.list);

      await viewModel.setStatusFilter(AgendaStatusFilter.all);
      expect(appointments.listCalls.last.status, isNull);

      await viewModel.setStatusFilter(AgendaStatusFilter.done);
      expect(appointments.listCalls.last.status, AppointmentStatus.done);
      expect(viewModel.days.single.appointments.single.id, 'finished');
    });

    test('the date range covers the whole last day', () async {
      await viewModel.setMode(AgendaMode.list);
      await viewModel.setStatusFilter(AgendaStatusFilter.all);

      await viewModel.setListRange(
        _rangeFrom.add(const Duration(hours: _afterNoonHours)),
        _rangeTo.add(const Duration(hours: _morningHour)),
      );

      final call = appointments.listCalls.last;
      expect(call.from, _rangeFrom);
      expect(call.to, _rangeAfterTo);

      await viewModel.setListRange(null, null);
      expect(appointments.listCalls.last.from, isNull);
      expect(appointments.listCalls.last.to, isNull);
    });

    test('a range ending before now narrows the to-be-marked query', () async {
      await viewModel.setMode(AgendaMode.list);

      await viewModel.setListRange(null, _rangeTo);

      expect(appointments.listCalls.last.to, _rangeAfterTo);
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
      final model = AgendaViewModel(gated, services, users, today: _wednesday);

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
}
