import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/data/paging.dart';
import 'package:che_gatto_guardi/data/session_edits.dart';
import 'package:che_gatto_guardi/l10n/app_localizations.dart';
import 'package:che_gatto_guardi/ui/agenda/appointment_editor_view_model.dart';
import 'package:che_gatto_guardi/ui/agenda/dog_picker_link.dart';
import 'package:che_gatto_guardi/ui/agenda/dog_picker_screen.dart';
import 'package:che_gatto_guardi/ui/core/failure_message.dart';
import 'package:che_gatto_guardi/ui/core/limits.dart';
import 'package:che_gatto_guardi/ui/dogs/dog_photo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../fake_repositories.dart';
import '../../fake_user_repository.dart';

const _open = 'open';
const _pickerRoute = 'picker';
const _scrollStep = 500.0;
const _dragDistance = 200.0;
const _locale = Locale('it');
const _lowScreen = Size(844, 334);
const _keyboardHeight = 200.0;
const _namesakeResult = DogSearchResult(
  dog: Dog(
    id: 'dog-3',
    customerId: secondCustomerId,
    name: 'Luna',
    breed: null,
    notes: null,
    photoUrl: null,
  ),
  customerName: 'Anna Verdi',
);

Finder _scrollable() => find.descendant(
  of: find.byType(CustomScrollView),
  matching: find.byType(Scrollable).first,
);

Future<AppointmentEditorViewModel> _pumpPicker(
  WidgetTester tester,
  FakeDogRepository dogs, {
  FakeAddressRepository? addresses,
  Set<String> excluded = const {},
}) async {
  final repository = addresses ?? FakeAddressRepository();
  final editor = AppointmentEditorViewModel(
    null,
    FakeAppointmentRepository(),
    FakeServiceRepository(),
    FakeUserRepository(),
    repository,
    currency: 'EUR',
    locale: _locale.languageCode,
    edits: SessionEdits(null),
  );
  addTearDown(editor.dispose);
  editor.addDogs([
    for (final result in dogs.searchResults)
      if (excluded.contains(result.dog.id))
        (result: result, addresses: const []),
  ]);
  final link = DogPickerLink()..attach(editor);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => TextButton(
          onPressed: () => context.push<void>('/$_pickerRoute'),
          child: const Text(_open),
        ),
        routes: [
          GoRoute(
            path: _pickerRoute,
            builder: (context, state) =>
                DogPickerScreen(dogs: dogs, addresses: repository, link: link),
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MaterialApp.router(
      locale: _locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => Scaffold(body: child),
      routerConfig: router,
    ),
  );
  await tester.tap(find.text(_open));
  await tester.pumpAndSettle();
  return editor;
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pump(searchDebounce);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

bool _confirmEnabled(WidgetTester tester) =>
    tester.widget<FilledButton>(find.byType(FilledButton)).enabled;

String _message(ApiFailure failure) =>
    failure.message(lookupAppLocalizations(_locale));

List<DogSearchResult> _twoPages() => [
  for (var index = 0; index <= dogPageSize; index++)
    dogOneResult.copyWith(dog: dogOne.copyWith(id: 'many-$index')),
];

void main() {
  late FakeDogRepository dogs;

  setUp(() {
    dogs = FakeDogRepository()
      ..searchResults = [dogWithoutPhotoResult, _namesakeResult];
  });

  testWidgets('dogs with the same name show their customers', (tester) async {
    await _pumpPicker(tester, dogs);

    expect(find.text('Luna'), findsNWidgets(2));
    expect(find.text('Mario Rossi'), findsOneWidget);
    expect(find.text('Anna Verdi'), findsOneWidget);
    expect(find.text('Puoi scrivere anche il nome del cliente.'), findsOne);
    expect(_confirmEnabled(tester), isFalse);
  });

  testWidgets('the photo of the dog is shown in its row', (tester) async {
    dogs.searchResults = [dogOneResult];

    await _pumpPicker(tester, dogs);

    expect(tester.widget<DogPhoto>(find.byType(DogPhoto)).url, photoUrl);
  });

  testWidgets('dogs picked in two searches are added together', (tester) async {
    final editor = await _pumpPicker(tester, dogs);
    await _tap(tester, find.text('Anna Verdi'));
    dogs.searchResults = [dogOneResult];

    await _type(tester, ' Rex ');
    await _tap(tester, find.text('Rex'));
    await _tap(tester, find.text('Aggiungi 2 cani'));

    expect(dogs.searches.last.query, 'Rex');
    expect(
      [for (final dog in editor.dogs) dog.dogId],
      [_namesakeResult.dog.id, dogId],
    );
    expect(find.text(_open), findsOneWidget);
  });

  testWidgets('a picked dog is marked and announced as selected', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pumpPicker(tester, dogs);
    final row = find.widgetWithText(ListTile, 'Anna Verdi');

    await _tap(tester, row);

    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(find.text('Aggiungi 1 cane'), findsOneWidget);
    expect(tester.getSemantics(row), isSemantics(isSelected: true));
    semantics.dispose();
  });

  testWidgets('the customer of a picked dog stays grey', (tester) async {
    await _pumpPicker(tester, dogs);

    await _tap(tester, find.text('Anna Verdi'));

    final name = find.text('Anna Verdi');
    final rendered = tester.widget<RichText>(
      find.descendant(of: name, matching: find.byType(RichText)),
    );
    expect(
      rendered.text.style?.color,
      Theme.of(tester.element(name)).colorScheme.onSurfaceVariant,
    );
  });

  testWidgets('a dog already on the appointment cannot be picked', (
    tester,
  ) async {
    await _pumpPicker(tester, dogs, excluded: {dogWithoutPhoto.id});

    await _tap(tester, find.text('Mario Rossi'));

    expect(find.text('Già aggiunto'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsNothing);
    expect(_confirmEnabled(tester), isFalse);
  });

  testWidgets('the screen waits for the addresses before closing', (
    tester,
  ) async {
    final addresses = FakeAddressRepository()..listGate = Completer<void>();
    final editor = await _pumpPicker(tester, dogs, addresses: addresses);
    await _tap(tester, find.text('Anna Verdi'));

    await tester.tap(find.text('Aggiungi 1 cane'));
    await tester.pump();

    expect(_confirmEnabled(tester), isFalse);
    expect(
      find.descendant(
        of: find.byType(FilledButton),
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    expect(editor.dogs, isEmpty);

    addresses.listGate!.complete();
    await tester.pumpAndSettle();

    expect(editor.dogs.single.addressId, defaultAddress.id);
    expect(find.text(_open), findsOneWidget);
  });

  testWidgets('a failed confirmation keeps the selection and says why', (
    tester,
  ) async {
    final addresses = FakeAddressRepository()..failure = ApiFailure.network;
    final editor = await _pumpPicker(tester, dogs, addresses: addresses);
    await _tap(tester, find.text('Anna Verdi'));

    await _tap(tester, find.text('Aggiungi 1 cane'));

    expect(find.text(_message(ApiFailure.network)), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(_confirmEnabled(tester), isTrue);
    expect(editor.dogs, isEmpty);
  });

  testWidgets('leaving while the addresses load adds nothing', (tester) async {
    final addresses = FakeAddressRepository()..listGate = Completer<void>();
    final editor = await _pumpPicker(tester, dogs, addresses: addresses);
    await _tap(tester, find.text('Anna Verdi'));
    await tester.tap(find.text('Aggiungi 1 cane'));
    await tester.pump();

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pump();
    addresses.listGate!.complete();
    await tester.pumpAndSettle();

    expect(editor.dogs, isEmpty);
    expect(find.text(_open), findsOneWidget);
  });

  testWidgets('a search without results says so', (tester) async {
    dogs.searchResults = [];

    await _pumpPicker(tester, dogs);

    expect(find.text('Nessun cane'), findsOneWidget);
  });

  testWidgets('a failed search is shown and retried as typed', (tester) async {
    await _pumpPicker(tester, dogs);
    dogs.failure = ApiFailure.network;
    await _type(tester, 'Luna');
    expect(find.text(_message(ApiFailure.network)), findsOneWidget);
    dogs.failure = null;

    await _tap(tester, find.text('Riprova'));

    expect(dogs.searches.last.query, 'Luna');
    expect(find.widgetWithText(ListTile, 'Luna'), findsNWidgets(2));
  });

  testWidgets('the next page is loaded on request', (tester) async {
    dogs.searchResults = _twoPages();
    await _pumpPicker(tester, dogs);
    final more = find.text('Carica altri');

    await tester.scrollUntilVisible(
      more,
      _scrollStep,
      scrollable: _scrollable(),
    );
    await _tap(tester, more);

    expect(dogs.searches.last.offset, dogPageSize);
    expect(more, findsNothing);
  });

  testWidgets('a failing next page is reported', (tester) async {
    dogs.searchResults = _twoPages();
    await _pumpPicker(tester, dogs);
    final more = find.text('Carica altri');
    await tester.scrollUntilVisible(
      more,
      _scrollStep,
      scrollable: _scrollable(),
    );
    dogs.failure = ApiFailure.network;

    await _tap(tester, more);

    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('a low screen with the keyboard stays usable', (tester) async {
    tester.view.physicalSize = _lowScreen;
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: _keyboardHeight);
    addTearDown(tester.view.reset);
    final editor = await _pumpPicker(tester, dogs);
    final row = find.text('Anna Verdi');

    await tester.drag(_scrollable(), const Offset(0, -_dragDistance));
    await tester.pumpAndSettle();
    await _tap(tester, row);
    final confirm = find.text('Aggiungi 1 cane');
    expect(
      tester.getRect(confirm).bottom,
      lessThan(_lowScreen.height - _keyboardHeight),
    );
    await _tap(tester, confirm);

    expect(editor.dogs, hasLength(1));
  });

  testWidgets('back adds nothing', (tester) async {
    final editor = await _pumpPicker(tester, dogs);
    await _tap(tester, find.text('Anna Verdi'));

    await _tap(tester, find.byIcon(Icons.arrow_back));

    expect(editor.dogs, isEmpty);
    expect(find.text(_open), findsOneWidget);
  });
}
