import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/ui/agenda/appointment_detail_view_model.dart';
import 'package:che_gatto_guardi/ui/core/load_status.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_repositories.dart';
import '../../fake_user_repository.dart';

const _appointmentId = 'appointment-1';
const _daysOffset = 2;

void main() {
  late FakeAppointmentRepository appointments;
  late FakeUserRepository users;
  late AppointmentDetailViewModel viewModel;

  Appointment startingIn(Duration offset, {AppointmentStatus? status}) =>
      buildAppointment(
        id: _appointmentId,
        startAt: DateTime.now().add(offset),
        status: status ?? AppointmentStatus.scheduled,
        dogs: const [secondStop, firstStop],
      );

  setUp(() {
    appointments = FakeAppointmentRepository();
    users = FakeUserRepository();
    viewModel = AppointmentDetailViewModel(
      _appointmentId,
      appointments,
      FakeServiceRepository(),
      users,
    );
  });

  test('load fills the appointment and the display names', () async {
    appointments.appointments = [
      startingIn(const Duration(days: -_daysOffset)),
    ];

    await viewModel.load();

    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.serviceName, 'Walk');
    expect(viewModel.userName, fakeUserName);
    expect([for (final dog in viewModel.dogs) dog.stopOrder], [1, 2]);
  });

  test('started depends on the start time', () async {
    appointments.appointments = [startingIn(const Duration(days: _daysOffset))];
    await viewModel.load();
    expect(viewModel.started, isFalse);

    appointments.appointments = [
      startingIn(const Duration(days: -_daysOffset)),
    ];
    await viewModel.refresh();
    expect(viewModel.started, isTrue);
  });

  test('a failing first load is an error', () async {
    appointments.failure = ApiFailure.notFound;

    await viewModel.load();

    expect(viewModel.status, LoadStatus.error);
    expect(viewModel.failure, ApiFailure.notFound);
  });

  test('a failed refresh keeps the appointment', () async {
    appointments.appointments = [
      startingIn(const Duration(days: -_daysOffset)),
    ];
    await viewModel.load();

    appointments.failure = ApiFailure.network;
    await viewModel.refresh();

    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.reloadFailure, ApiFailure.network);
    expect(viewModel.appointment, isNotNull);
  });

  group('actions', () {
    setUp(() async {
      appointments.appointments = [
        startingIn(const Duration(days: -_daysOffset)),
      ];
      await viewModel.load();
    });

    test('done updates the status', () async {
      await viewModel.done();

      expect(appointments.doneIds, [_appointmentId]);
      expect(viewModel.appointment!.status, AppointmentStatus.done);
    });

    test('no-show updates the status', () async {
      await viewModel.noShow();

      expect(appointments.noShowIds, [_appointmentId]);
      expect(viewModel.appointment!.status, AppointmentStatus.noShow);
    });

    test('cancel updates the status', () async {
      await viewModel.cancel();

      expect(appointments.cancelled, [_appointmentId]);
      expect(viewModel.appointment!.status, AppointmentStatus.cancelled);
    });

    test('reopen goes back to scheduled', () async {
      await viewModel.done();
      await viewModel.reopen();

      expect(appointments.reopened, [_appointmentId]);
      expect(viewModel.appointment!.status, AppointmentStatus.scheduled);
    });

    test('a conflict throws and keeps the status', () async {
      appointments.failure = ApiFailure.conflict;

      await expectLater(
        viewModel.reopen(),
        throwsA(
          isA<ApiException>().having(
            (error) => error.failure,
            'failure',
            ApiFailure.conflict,
          ),
        ),
      );
      expect(viewModel.appointment!.status, AppointmentStatus.scheduled);
    });
  });
}
