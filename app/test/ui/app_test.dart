import 'package:che_gatto_guardi/data/session_edits.dart';
import 'package:che_gatto_guardi/ui/app.dart';
import 'package:che_gatto_guardi/ui/shell/shell_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../fake_push.dart';
import '../fake_repositories.dart';
import '../fake_session_browser.dart';
import '../fake_settings_repository.dart';
import '../fake_user_repository.dart';

const narrowSize = Size(400, 800);
const wideSize = Size(1200, 800);
const pixelRatio = 1.0;

const italianLocale = Locale('it');
const englishLocale = Locale('en');

Future<FakeUserRepository> pumpApp(
  WidgetTester tester, {
  Size size = narrowSize,
  Locale locale = englishLocale,
  bool failing = false,
  bool settingsFailing = false,
  FakeRepositories? repositories,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = pixelRatio;
  tester.platformDispatcher.localesTestValue = [locale];
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  final repository = FakeUserRepository()..failing = failing;
  final viewModel = ShellViewModel(
    repository,
    FakeSettingsRepository()..failing = settingsFailing,
  );
  await viewModel.load();
  final push = FakePush();
  await tester.pumpWidget(
    App(
      shellViewModel: viewModel,
      notificationsViewModel: push.viewModel,
      notifications: push.notifications,
      repositories: (repositories ?? FakeRepositories()).repositories,
    ),
  );
  await tester.pumpAndSettle();
  return repository;
}

void main() {
  testWidgets('shows the user name in the app bar', (tester) async {
    await pumpApp(tester);

    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text(fakeUserName),
      ),
      findsOneWidget,
    );
  });

  testWidgets('starts on the agenda destination', (tester) async {
    await pumpApp(tester);

    expect(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Agenda'),
      ),
      findsOneWidget,
    );
    expect(find.text('No appointments'), findsOneWidget);
  });

  testWidgets('navigation switches destinations', (tester) async {
    await pumpApp(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Customers'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Search customers'), findsOneWidget);
  });

  testWidgets('the address shows a pushed screen', (tester) async {
    final repositories = FakeRepositories();
    repositories.customers.customers = [customerOne];
    await pumpApp(tester, repositories: repositories);

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Customers'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(customerOne.name));
    await tester.pumpAndSettle();

    final router = GoRouter.of(tester.element(find.byType(NavigationBar)));
    expect(
      router.routeInformationProvider.value.uri.path,
      '/customers/${customerOne.id}',
    );
  });

  testWidgets('a restored assignee shows once the users are loaded', (
    tester,
  ) async {
    final browser = FakeSessionBrowser();
    final repositories = FakeRepositories()..edits = SessionEdits(browser);
    Map<String, Object?> view() => {
      'mode': 'day',
      'status': 'all',
      'date': DateTime(2026, 12, 23).toIso8601String(),
      'listFrom': null,
      'listTo': null,
      'userId': otherUser.id,
      'pending': false,
    };
    repositories.edits.register('agenda', view);
    repositories.edits.save();
    repositories.edits = SessionEdits(browser)..takeStored();

    await pumpApp(tester, repositories: repositories);

    expect(find.text(otherUser.name), findsOneWidget);
  });

  testWidgets('narrow width shows the navigation bar', (tester) async {
    await pumpApp(tester);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
  });

  testWidgets('wide width shows the navigation rail', (tester) async {
    await pumpApp(tester, size: wideSize);

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('renders Italian texts', (tester) async {
    await pumpApp(tester, locale: italianLocale);

    expect(find.text('Clienti'), findsOneWidget);
    expect(find.text('Nessun appuntamento'), findsOneWidget);
  });

  testWidgets('renders English texts', (tester) async {
    await pumpApp(tester, locale: englishLocale);

    expect(find.text('Customers'), findsOneWidget);
    expect(find.text('No appointments'), findsOneWidget);
  });

  testWidgets('falls back to Italian for an unsupported locale', (
    tester,
  ) async {
    await pumpApp(tester, locale: const Locale('fr'));

    expect(find.text('Nessun appuntamento'), findsOneWidget);
  });

  testWidgets('error shows a message and retry reloads the user', (
    tester,
  ) async {
    final repository = await pumpApp(tester, failing: true);

    expect(find.text('Unable to load the app data'), findsOneWidget);
    expect(find.text(fakeUserName), findsNothing);

    repository.failing = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Unable to load the app data'), findsNothing);
    expect(find.text(fakeUserName), findsOneWidget);
  });

  testWidgets('a failing settings load shows the error and no content', (
    tester,
  ) async {
    await pumpApp(tester, settingsFailing: true);

    expect(find.text('Unable to load the app data'), findsOneWidget);
    expect(find.text('No appointments'), findsNothing);
  });
}
