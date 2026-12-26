import 'package:che_gatto_guardi/data/session_edits.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../fake_repositories.dart';
import '../fake_session_browser.dart';
import '../fake_user_repository.dart';
import 'app_test.dart' show pumpApp;

const _tall = Size(600, 2000);
const _morning = 9;

/// Starts the app at [address], as a reload of the page does: the screens
/// underneath are built without anything awaiting the one on top.
Future<void> _pumpAt(
  WidgetTester tester,
  FakeRepositories repositories,
  String address,
) async {
  tester.platformDispatcher.defaultRouteNameTestValue = address;
  addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
  await pumpApp(tester, size: _tall, repositories: repositories);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

FakeRepositories _repositories() {
  final now = DateTime.now();
  return FakeRepositories()
    ..appointments.appointments = [
      buildAppointment(
        startAt: DateTime(now.year, now.month, now.day, _morning),
      ),
    ]
    ..invoices.invoices = [buildInvoice()]
    ..customers.customers = [customerOne];
}

void main() {
  testWidgets('a new appointment saved after a reload shows in the agenda', (
    tester,
  ) async {
    final repositories = _repositories()
      ..edits = SessionEdits(FakeSessionBrowser());
    final today = DateTime.now();
    Map<String, Object?> draft() => {
      'date': DateTime(today.year, today.month, today.day).toIso8601String(),
      'endDate': DateTime(today.year, today.month, today.day).toIso8601String(),
      'start': 540,
      'end': 600,
      'serviceId': serviceId,
      'userId': fakeUserId,
      'dogs': [
        {
          'dogId': dogId,
          'dogName': dogOne.name,
          'customerId': customerId,
          'customerName': customerOne.name,
          'addressId': defaultAddress.id,
          'newAddress': null,
          'price': '',
          'priceEdited': false,
          'discount': '',
        },
      ],
    };
    repositories.edits.register('appointment:new', draft);
    repositories.edits.save();
    repositories.edits.unregister('appointment:new', draft);
    await _pumpAt(tester, repositories, '/agenda/new');
    final loads = repositories.appointments.listCalls.length;

    await _tap(tester, find.text('Save'));

    expect(repositories.appointments.created, hasLength(1));
    expect(repositories.appointments.listCalls, hasLength(loads + 2));
  });

  testWidgets('an appointment edited after a reload loads underneath', (
    tester,
  ) async {
    final repositories = _repositories();
    await _pumpAt(tester, repositories, '/agenda/appointment-1/edit');
    final loads = repositories.appointments.listCalls.length;

    await _tap(tester, find.text('Save'));
    expect(repositories.appointments.listCalls, hasLength(loads + 1));
    await _tap(tester, find.byTooltip('Back'));

    expect(repositories.appointments.listCalls, hasLength(loads + 2));
  });

  testWidgets('an appointment marked after a reload loads the agenda', (
    tester,
  ) async {
    final repositories = _repositories();
    final now = DateTime.now();
    repositories.appointments.appointments = [
      buildAppointment(startAt: DateTime(now.year, now.month, now.day)),
    ];
    await _pumpAt(tester, repositories, '/agenda/appointment-1');
    final loads = repositories.appointments.listCalls.length;

    await _tap(tester, find.text('Mark as done'));

    expect(repositories.appointments.listCalls, hasLength(loads + 1));
  });

  testWidgets('a customer edited after a reload loads the list', (
    tester,
  ) async {
    final repositories = _repositories();
    await _pumpAt(tester, repositories, '/customers/$customerId');
    final loads = repositories.customers.queries.length;

    await _tap(tester, find.byTooltip('Edit'));
    await _tap(tester, find.text('Save'));

    expect(repositories.customers.queries, hasLength(loads + 1));
  });

  testWidgets('a dog edited after a reload loads the customer', (tester) async {
    final repositories = _repositories();
    await _pumpAt(tester, repositories, '/customers/$customerId/dogs/$dogId');
    final loads = repositories.dogs.listed.length;

    await _tap(tester, find.byTooltip('Edit'));
    await _tap(tester, find.text('Save'));

    expect(repositories.dogs.listed, hasLength(loads + 1));
  });

  testWidgets('an invoice sent after a reload loads the list', (tester) async {
    final repositories = _repositories();
    await _pumpAt(tester, repositories, '/invoices/invoice-1');
    final loads = repositories.invoices.listCalls.length;

    await _tap(tester, find.text('Mark as sent'));
    await _tap(tester, find.text('Mark as sent').last);

    expect(repositories.invoices.sentIds, hasLength(1));
    expect(repositories.invoices.listCalls, hasLength(loads + 1));
  });

  testWidgets('a pushed screen loads the list again after a save', (
    tester,
  ) async {
    final repositories = _repositories();
    await pumpApp(tester, size: _tall, repositories: repositories);
    await _tap(tester, find.byType(ListTile).first);
    await _tap(tester, find.byTooltip('Edit'));
    final loads = repositories.appointments.listCalls.length;

    await _tap(tester, find.text('Save'));
    await _tap(tester, find.byTooltip('Back'));

    expect(repositories.appointments.listCalls, hasLength(loads + 2));
  });

  testWidgets('a pushed screen left without saving loads the list again', (
    tester,
  ) async {
    final repositories = _repositories();
    await pumpApp(tester, size: _tall, repositories: repositories);
    final loads = repositories.appointments.listCalls.length;

    await _tap(tester, find.byType(ListTile).first);
    await _tap(tester, find.byTooltip('Back'));

    expect(repositories.appointments.listCalls, hasLength(loads + 1));
  });
}
