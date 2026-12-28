import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/data/session_edits.dart';
import 'package:che_gatto_guardi/data/session_end.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../data/recording_adapter.dart';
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
    final browser = FakeSessionBrowser()..fragment = '#/agenda/new';
    final repositories = _repositories()..edits = SessionEdits(browser);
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
    repositories.edits = SessionEdits(browser)..takeStored();
    await _pumpAt(tester, repositories, '/agenda/new');
    final loads = repositories.appointments.listCalls.length;

    await _tap(tester, find.text('Save'));

    expect(repositories.appointments.created, hasLength(1));
    expect(repositories.appointments.listCalls, hasLength(loads + 1));
  });

  testWidgets('an appointment edited after a reload loads underneath', (
    tester,
  ) async {
    final repositories = _repositories();
    await _pumpAt(tester, repositories, '/agenda/appointment-1/edit');
    final loads = repositories.appointments.listCalls.length;

    await _tap(tester, find.text('Save'));
    await _tap(tester, find.byTooltip('Back'));
    expect(repositories.appointments.listCalls, hasLength(loads + 1));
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
    await _tap(tester, find.byTooltip('Back'));

    expect(repositories.appointments.listCalls, hasLength(loads + 1));
  });

  testWidgets('a customer edited after a reload loads the list', (
    tester,
  ) async {
    final repositories = _repositories();
    await _pumpAt(tester, repositories, '/customers/$customerId');

    await _tap(tester, find.byTooltip('Edit'));
    await _tap(tester, find.text('Save'));
    final loads = repositories.customers.queries.length;
    await _tap(tester, find.byTooltip('Back'));

    expect(repositories.customers.queries, hasLength(loads + 1));
  });

  testWidgets('a dog edited after a reload loads the customer', (tester) async {
    final repositories = _repositories();
    await _pumpAt(tester, repositories, '/customers/$customerId/dogs/$dogId');

    await _tap(tester, find.byTooltip('Edit'));
    await _tap(tester, find.text('Save'));
    final loads = repositories.dogs.listed.length;
    await _tap(tester, find.byTooltip('Back'));

    expect(repositories.dogs.listed, hasLength(loads + 1));
  });

  testWidgets('a failed load of the customer shows after a restored dog', (
    tester,
  ) async {
    final repositories = _repositories();
    await _pumpAt(tester, repositories, '/customers/$customerId/dogs/$dogId');

    repositories.customers.failure = ApiFailure.network;
    await _tap(tester, find.byTooltip('Back'));

    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('a failed load of the list shows after a restored customer', (
    tester,
  ) async {
    final repositories = _repositories();
    await _pumpAt(tester, repositories, '/customers/$customerId');

    repositories.customers.failure = ApiFailure.network;
    await _tap(tester, find.byTooltip('Back'));

    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('leaving a dog loads the customer once', (tester) async {
    final repositories = _repositories();
    await pumpApp(tester, size: _tall, repositories: repositories);
    await _tap(tester, find.text('Customers'));
    await _tap(tester, find.text(customerOne.name));
    await _tap(tester, find.text(dogOne.name));
    final loads = repositories.dogs.listed.length;

    await _tap(tester, find.byTooltip('Edit'));
    await _tap(tester, find.text('Save'));
    await _tap(tester, find.byTooltip('Back'));

    expect(repositories.dogs.listed, hasLength(loads + 1));
  });

  testWidgets('an invoice sent after a reload loads the list', (tester) async {
    final repositories = _repositories();
    await _pumpAt(tester, repositories, '/invoices/invoice-1');
    final loads = repositories.invoices.listCalls.length;

    await _tap(tester, find.text('Mark as sent'));
    await _tap(tester, find.text('Mark as sent').last);
    await _tap(tester, find.byTooltip('Back'));

    expect(repositories.invoices.sentIds, hasLength(1));
    expect(repositories.invoices.listCalls, hasLength(loads + 1));
  });

  testWidgets('one save loads the appointment once', (tester) async {
    final repositories = _repositories();
    await pumpApp(tester, size: _tall, repositories: repositories);
    await _tap(tester, find.byType(ListTile).first);
    await _tap(tester, find.byTooltip('Edit'));
    final loads = repositories.appointments.fetchedIds.length;

    await _tap(tester, find.text('Save'));

    expect(repositories.appointments.fetchedIds, hasLength(loads + 1));
  });

  testWidgets('a failed reload after a save shows only on return', (
    tester,
  ) async {
    final repositories = _repositories();
    await pumpApp(tester, size: _tall, repositories: repositories);
    await _tap(tester, find.byType(ListTile).first);
    await _tap(tester, find.byTooltip('Edit'));

    repositories.appointments.listFailure = ApiFailure.network;
    await _tap(tester, find.text('Save'));
    expect(find.byType(SnackBar), findsNothing);
    await _tap(tester, find.byTooltip('Back'));

    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('the login returns to an editor left on another tab', (
    tester,
  ) async {
    final browser = FakeSessionBrowser()..fragment = '#/customers';
    final adapter = RecordingAdapter(status: 401);
    final session = SessionEndInterceptor(
      browser,
      Dio()..httpClientAdapter = adapter,
    );
    final repositories = _repositories()..edits = session.edits;
    await pumpApp(tester, size: _tall, repositories: repositories);
    await _tap(tester, find.byTooltip('New appointment'));
    await _tap(
      tester,
      find.widgetWithText(DropdownButtonFormField<String>, 'Assignee'),
    );
    await _tap(tester, find.text(otherUser.name).last);
    await _tap(tester, find.text('Customers'));

    (Dio()
          ..httpClientAdapter = adapter
          ..interceptors.add(session))
        .get<void>('http://localhost/api/v1/customers')
        .ignore();
    await tester.pumpAndSettle();
    expect(browser.reloads, 1);

    // The login comes back to the bare address.
    await tester.pumpWidget(const SizedBox());
    browser.fragment = '';
    final restarted = SessionEndInterceptor(browser, Dio())..restoreLocation();
    repositories.edits = restarted.edits;
    await _pumpAt(tester, repositories, browser.fragment.substring(1));

    expect(browser.fragment, '#/agenda/new');
    expect(find.text('New appointment'), findsOneWidget);
    expect(find.text(otherUser.name), findsOneWidget);
    expect(browser.storage, isNot(contains('session-end.edits')));
  });

  testWidgets('the login returns to the editor under the dog picker', (
    tester,
  ) async {
    final browser = FakeSessionBrowser()..fragment = '#/agenda/new/dogs';
    final session = SessionEndInterceptor(
      browser,
      Dio()..httpClientAdapter = RecordingAdapter(status: 401),
    );
    final repositories = _repositories()..edits = session.edits;
    await pumpApp(tester, size: _tall, repositories: repositories);
    await _tap(tester, find.byTooltip('New appointment'));
    await _tap(
      tester,
      find.widgetWithText(DropdownButtonFormField<String>, 'Assignee'),
    );
    await _tap(tester, find.text(otherUser.name).last);
    await _tap(tester, find.text('Add'));
    expect(find.text('Add a dog'), findsOneWidget);

    (Dio()
          ..httpClientAdapter = RecordingAdapter(status: 401)
          ..interceptors.add(session))
        .get<void>('http://localhost/api/v1/dogs')
        .ignore();
    await tester.pumpAndSettle();
    expect(browser.reloads, 1);

    await tester.pumpWidget(const SizedBox());
    browser.fragment = '';
    final restarted = SessionEndInterceptor(browser, Dio())..restoreLocation();
    repositories.edits = restarted.edits;
    await _pumpAt(tester, repositories, browser.fragment.substring(1));

    expect(browser.fragment, '#/agenda/new');
    expect(find.text('New appointment'), findsOneWidget);
    expect(find.text(otherUser.name), findsOneWidget);
  });

  testWidgets('the login returns to the new invoice with its selection', (
    tester,
  ) async {
    final browser = FakeSessionBrowser()
      ..fragment = '#/invoices/new/$customerId';
    final session = SessionEndInterceptor(
      browser,
      Dio()..httpClientAdapter = RecordingAdapter(status: 401),
    );
    final repositories = _repositories()..edits = session.edits;
    repositories.invoices.customersToBill = [buildBillableCustomer()];
    repositories.invoices.appointmentsToBill = [
      buildBillableAppointment(),
      buildBillableAppointment(id: 'appointment-2'),
    ];
    await pumpApp(tester, size: _tall, repositories: repositories);
    await _tap(tester, find.text('Invoices'));
    await _tap(tester, find.byTooltip('New invoice'));
    await _tap(tester, find.text(customerOne.name));
    await _tap(tester, find.byType(CheckboxListTile).first);
    expect(find.text('1 of 2 selected'), findsOneWidget);

    (Dio()
          ..httpClientAdapter = RecordingAdapter(status: 401)
          ..interceptors.add(session))
        .get<void>('http://localhost/api/v1/invoices')
        .ignore();
    await tester.pumpAndSettle();
    expect(browser.reloads, 1);

    await tester.pumpWidget(const SizedBox());
    browser.fragment = '';
    final restarted = SessionEndInterceptor(browser, Dio())..restoreLocation();
    repositories.edits = restarted.edits;
    await _pumpAt(tester, repositories, browser.fragment.substring(1));

    expect(browser.fragment, '#/invoices/new/$customerId');
    expect(find.text('1 of 2 selected'), findsOneWidget);
    expect(
      tester
          .widget<CheckboxListTile>(find.byType(CheckboxListTile).first)
          .value,
      isFalse,
    );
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
