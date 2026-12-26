import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/ui/app.dart';
import 'package:che_gatto_guardi/ui/core/calendar.dart';
import 'package:che_gatto_guardi/ui/shell/shell_view_model.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../fake_repositories.dart';
import '../../fake_user_repository.dart';

const _phone = Size(390, 1600);
const _noonHour = 12;
const _appointmentId = 'appointment-1';
const _newTitle = 'Nuovo appuntamento';
const _editTitle = 'Modifica appuntamento';
const _pickerTitle = 'Aggiungi un cane';
const _addedDog = 'Luna (Mario Rossi)';
const _allAssignees = 'Tutti gli assegnatari';

typedef _Entry = Map<Object?, Object?>;

class _Browser {
  _Browser(this.tester) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.navigation,
      (call) async {
        if (call.method == 'routeInformationUpdated') {
          history.add(call.arguments as _Entry);
        }
        return null;
      },
    );
  }

  final WidgetTester tester;
  final history = <_Entry>[];

  Future<void> show(_Entry entry) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.navigation.name,
      SystemChannels.navigation.codec.encodeMethodCall(
        MethodCall('pushRouteInformation', {
          'location': entry['uri'],
          'state': entry['state'],
        }),
      ),
      (_) {},
    );
    await tester.pumpAndSettle();
  }
}

Appointment _appointment(List<AppointmentDog> dogs) => buildAppointment(
  startAt: dayStart(DateTime.now()).add(const Duration(hours: _noonHour)),
  dogs: dogs,
);

Future<FakeRepositories> _pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = _phone;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.localesTestValue = [const Locale('it')];
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  final fakes = FakeRepositories();
  fakes.appointments.appointments = [
    _appointment(const [firstStop]),
  ];
  final shell = ShellViewModel(fakes.users, fakes.settings);
  await shell.load();
  await tester.pumpWidget(
    App(
      shellViewModel: shell,
      notificationsViewModel: fakes.push.viewModel,
      notifications: fakes.push.notifications,
      repositories: fakes.repositories,
    ),
  );
  await tester.pumpAndSettle();
  return fakes;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _openEditPicker(WidgetTester tester) async {
  await _tap(tester, find.textContaining('Rex (Mario Rossi)'));
  await _tap(tester, find.byIcon(Icons.edit));
  await _tap(tester, find.text('Aggiungi'));
}

Future<void> _selectLuna(WidgetTester tester) =>
    _tap(tester, find.widgetWithText(ListTile, 'Luna'));

void main() {
  testWidgets('the browser back returns to the editor with its data', (
    tester,
  ) async {
    final browser = _Browser(tester);
    await _pumpApp(tester);
    await _tap(tester, find.byType(FloatingActionButton));
    await _tap(tester, find.text('Aggiungi'));
    await _selectLuna(tester);
    await _tap(tester, find.text('Aggiungi 1 cane'));
    await _tap(tester, find.text('Aggiungi'));
    expect(find.text(_pickerTitle), findsOneWidget);

    await browser.show(browser.history[browser.history.length - 2]);

    expect(find.text(_pickerTitle), findsNothing);
    expect(find.text(_newTitle), findsOneWidget);
    expect(find.text(_addedDog), findsOneWidget);
  });

  testWidgets('the browser forward opens a picker that still adds', (
    tester,
  ) async {
    final browser = _Browser(tester);
    await _pumpApp(tester);
    await _tap(tester, find.byType(FloatingActionButton));
    await _tap(tester, find.text('Aggiungi'));
    final picker = browser.history.last;
    await browser.show(browser.history[browser.history.length - 2]);

    await browser.show(picker);
    await _selectLuna(tester);
    await _tap(tester, find.text('Aggiungi 1 cane'));

    expect(find.text(_newTitle), findsOneWidget);
    expect(find.text(_addedDog), findsOneWidget);
  });

  testWidgets('saving right after confirming sends the picked dogs', (
    tester,
  ) async {
    final fakes = await _pumpApp(tester);
    await _openEditPicker(tester);
    fakes.addresses.listGate = Completer<void>();
    await _selectLuna(tester);
    await tester.tap(find.text('Aggiungi 1 cane'));
    await tester.pump();
    expect(find.text('Salva'), findsNothing);

    fakes.addresses.listGate!.complete();
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Salva'));

    expect(
      [for (final dog in fakes.appointments.updated.single.dogs) dog.dogId],
      [dogId, dogWithoutPhoto.id],
    );
  });

  testWidgets('detail and agenda reload after a browser back and a save', (
    tester,
  ) async {
    final browser = _Browser(tester);
    final fakes = await _pumpApp(tester);
    await _openEditPicker(tester);
    await browser.show(browser.history[browser.history.length - 2]);
    expect(find.text(_editTitle), findsOneWidget);
    fakes.appointments.appointments = [
      _appointment(const [firstStop, secondStop]),
    ];
    final listed = fakes.appointments.listCalls.length;

    await _tap(tester, find.text('Salva'));

    expect(find.text(_addedDog), findsOneWidget);
    await _tap(tester, find.byIcon(Icons.arrow_back));
    expect(fakes.appointments.listCalls.length, greaterThan(listed));
    expect(find.textContaining(_addedDog), findsOneWidget);
  });

  testWidgets('switching tab while the addresses load adds nothing', (
    tester,
  ) async {
    final fakes = await _pumpApp(tester);
    await _tap(tester, find.byType(FloatingActionButton));
    await _tap(tester, find.text('Aggiungi'));
    fakes.addresses.listGate = Completer<void>();
    await _selectLuna(tester);
    await tester.tap(find.text('Aggiungi 1 cane'));
    await tester.pump();

    await tester.tap(find.text('Clienti'));
    await tester.pump();
    fakes.addresses.listGate!.complete();
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Agenda'));

    expect(find.text(_pickerTitle), findsOneWidget);
    await _tap(tester, find.text('Aggiungi 1 cane'));
    expect(find.text(_addedDog), findsOneWidget);
  });

  testWidgets('the assignee menu reloads only when a choice is made', (
    tester,
  ) async {
    final fakes = await _pumpApp(tester);
    final listed = fakes.appointments.listCalls.length;
    final menu = find.text(_allAssignees).hitTestable();

    await _tap(tester, menu);
    expect(find.text(otherUser.name), findsWidgets);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(otherUser.name), findsNothing);

    expect(fakes.appointments.listCalls, hasLength(listed));

    await _tap(tester, menu);
    await _tap(tester, find.text(otherUser.name).last);

    expect(fakes.appointments.listCalls, hasLength(listed + 1));
  });

  testWidgets('each page reloads once when the one above it closes', (
    tester,
  ) async {
    final fakes = await _pumpApp(tester);
    await _tap(tester, find.textContaining('Rex (Mario Rossi)'));
    await _tap(tester, find.byIcon(Icons.edit));
    final fetched = fakes.appointments.fetchedIds.length;
    final listed = fakes.appointments.listCalls.length;

    await _tap(tester, find.byIcon(Icons.arrow_back));

    expect(fakes.appointments.fetchedIds, hasLength(fetched + 1));
    expect(fakes.appointments.listCalls, hasLength(listed));

    await _tap(tester, find.byIcon(Icons.arrow_back));

    expect(fakes.appointments.listCalls, hasLength(listed + 1));

    await _tap(tester, find.byType(FloatingActionButton));
    await _tap(tester, find.byIcon(Icons.arrow_back));

    expect(fakes.appointments.listCalls, hasLength(listed + 2));
  });

  testWidgets('a browser jump back over two pages reloads the agenda once', (
    tester,
  ) async {
    final browser = _Browser(tester);
    final fakes = await _pumpApp(tester);
    final agenda = browser.history.last;
    await _tap(tester, find.textContaining('Rex (Mario Rossi)'));
    await _tap(tester, find.byIcon(Icons.edit));
    final listed = fakes.appointments.listCalls.length;

    await browser.show(agenda);

    expect(find.text(_editTitle), findsNothing);
    expect(fakes.appointments.listCalls, hasLength(listed + 1));
  });

  testWidgets('a failed reload of the agenda is reported', (tester) async {
    final fakes = await _pumpApp(tester);
    await _tap(tester, find.byType(FloatingActionButton));
    fakes.appointments.listFailure = ApiFailure.network;

    await _tap(tester, find.byIcon(Icons.arrow_back));

    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.textContaining('Rex (Mario Rossi)'), findsOneWidget);
  });

  testWidgets('the picker still adds after jumping to another editor', (
    tester,
  ) async {
    final browser = _Browser(tester);
    await _pumpApp(tester);
    await _tap(tester, find.byType(FloatingActionButton));

    await browser.show({'uri': '/agenda/$_appointmentId/edit', 'state': null});
    await _tap(tester, find.text('Aggiungi'));
    await _selectLuna(tester);
    await _tap(tester, find.text('Aggiungi 1 cane'));

    expect(find.text(_editTitle), findsOneWidget);
    expect(find.text(_addedDog), findsOneWidget);
  });

  testWidgets('the picker URL after closing the editor shows a new editor', (
    tester,
  ) async {
    final browser = _Browser(tester);
    await _pumpApp(tester);
    await _tap(tester, find.byType(FloatingActionButton));
    await _tap(tester, find.byIcon(Icons.arrow_back));

    await browser.show({'uri': '/agenda/new/dogs', 'state': null});

    expect(find.text(_newTitle), findsOneWidget);
    expect(find.text(_pickerTitle), findsNothing);
  });

  for (final (route, title) in [
    ('/agenda/new/dogs', _newTitle),
    ('/agenda/$_appointmentId/edit/dogs', _editTitle),
  ]) {
    testWidgets('opening $route directly shows the editor', (tester) async {
      tester.platformDispatcher.defaultRouteNameTestValue = route;
      addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);

      await _pumpApp(tester);

      expect(find.text(title), findsOneWidget);
      expect(find.text(_pickerTitle), findsNothing);
    });
  }
}
