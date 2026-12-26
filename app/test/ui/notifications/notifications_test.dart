import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/push/device_notifications.dart';
import 'package:che_gatto_guardi/ui/agenda/appointment_detail_screen.dart';
import 'package:che_gatto_guardi/ui/app.dart';
import 'package:che_gatto_guardi/ui/shell/shell_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../fake_push.dart';
import '../../fake_repositories.dart';

const _blocked =
    'Notifications are blocked on this device. Allow them in the settings of '
    'the browser or of the phone, then try again.';

Future<void> _pumpApp(
  WidgetTester tester,
  FakeRepositories fakes, {
  Locale locale = const Locale('en'),
}) async {
  tester.platformDispatcher.localesTestValue = [locale];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  final shell = ShellViewModel(fakes.users, fakes.settings);
  await shell.load();
  await fakes.push.viewModel.load();
  await tester.pumpWidget(
    App(
      shellViewModel: shell,
      notificationsViewModel: fakes.push.viewModel,
      notifications: fakes.push.notifications,
      repositories: fakes.repositories,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openDialog(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Notifications'));
  await tester.pumpAndSettle();
}

Future<void> _toggle(WidgetTester tester) async {
  await tester.tap(find.byType(Switch));
  await tester.pumpAndSettle();
}

bool _isOn(WidgetTester tester) =>
    tester.widget<Switch>(find.byType(Switch)).value;

void main() {
  late FakeRepositories fakes;

  setUp(() {
    fakes = FakeRepositories();
    fakes.settings.pushSettings = pushSettings;
    fakes.appointments.appointments = [
      buildAppointment(id: pushAppointmentId, startAt: DateTime.now()),
    ];
  });

  testWidgets('no button when the server has push off', (tester) async {
    fakes.settings.pushSettings = null;

    await _pumpApp(tester, fakes);

    expect(find.byTooltip('Notifications'), findsNothing);
  });

  testWidgets('the switch turns notifications on and off', (tester) async {
    await _pumpApp(tester, fakes);
    await _openDialog(tester);
    expect(_isOn(tester), isFalse);
    expect(fakes.push.notifications.requests, 0);

    await _toggle(tester);
    expect(_isOn(tester), isTrue);
    expect(find.byIcon(Icons.notifications_active), findsOneWidget);

    await _toggle(tester);
    expect(_isOn(tester), isFalse);
    expect(fakes.push.devices.deleted, [deviceId]);
  });

  testWidgets('a refused permission is explained', (tester) async {
    fakes.push.notifications.answer = PushPermission.denied;
    await _pumpApp(tester, fakes);
    await _openDialog(tester);
    expect(find.text(_blocked), findsNothing);

    await _toggle(tester);

    expect(_isOn(tester), isFalse);
    expect(find.text(_blocked), findsOneWidget);
  });

  testWidgets('a failure is shown', (tester) async {
    fakes.push.messaging.failing = true;
    await _pumpApp(tester, fakes);
    await _openDialog(tester);

    await _toggle(tester);

    expect(
      find.text('Unable to change the notifications, try again later'),
      findsOneWidget,
    );
  });

  testWidgets('unsupported notifications are explained in Italian', (
    tester,
  ) async {
    fakes.push.notifications.supported = false;
    await _pumpApp(tester, fakes, locale: const Locale('it'));
    await tester.tap(find.byTooltip('Notifiche'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Qui le notifiche non sono disponibili'),
      findsOneWidget,
    );
    expect(find.byType(Switch), findsNothing);
  });

  testWidgets('tapping a notification opens the appointment', (tester) async {
    await _pumpApp(tester, fakes);
    await tester.tap(find.text('Customers'));
    await tester.pumpAndSettle();

    fakes.push.notifications.openedController.add(pushAppointmentId);
    await tester.pumpAndSettle();

    final screen = tester.widget<AppointmentDetailScreen>(
      find.byType(AppointmentDetailScreen),
    );
    expect(screen.appointmentId, pushAppointmentId);
  });

  testWidgets('a notification can start the app on the appointment', (
    tester,
  ) async {
    fakes.push.notifications.launchId = pushAppointmentId;

    await _pumpApp(tester, fakes);

    expect(find.byType(AppointmentDetailScreen), findsOneWidget);
  });

  testWidgets('the agenda shows a change made by a button', (tester) async {
    await _pumpApp(tester, fakes);
    expect(find.text('Scheduled'), findsOneWidget);

    await fakes.appointments.done(pushAppointmentId);
    fakes.push.notifications.changedController.add(pushAppointmentId);
    await tester.pumpAndSettle();

    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('the open appointment shows a change made by a button', (
    tester,
  ) async {
    fakes.push.notifications.launchId = pushAppointmentId;
    await _pumpApp(tester, fakes);

    await fakes.appointments.done(pushAppointmentId);
    fakes.push.notifications.changedController.add('another');
    await tester.pumpAndSettle();
    expect(find.text(AppointmentStatus.done.name), findsNothing);
    expect(find.text('Scheduled'), findsOneWidget);

    fakes.push.notifications.changedController.add(pushAppointmentId);
    await tester.pumpAndSettle();

    expect(find.text('Scheduled'), findsNothing);
  });
}
