import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/data/paging.dart';
import 'package:che_gatto_guardi/l10n/app_localizations.dart';
import 'package:che_gatto_guardi/ui/agenda/dog_picker_screen.dart';
import 'package:che_gatto_guardi/ui/core/limits.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../fake_repositories.dart';

const _open = 'open';
const _scrollStep = 500.0;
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

Finder _list() => find.descendant(
  of: find.byType(ListView),
  matching: find.byType(Scrollable),
);

class _Picker {
  List<DogSearchResult>? picked;
}

Future<_Picker> _pumpPicker(
  WidgetTester tester,
  FakeDogRepository dogs, {
  Set<String> excluded = const {},
}) async {
  final picker = _Picker();
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('it'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => Scaffold(body: child),
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => picker.picked = await showDogPicker(
            context,
            dogs: dogs,
            excludedDogIds: excluded,
          ),
          child: const Text(_open),
        ),
      ),
    ),
  );
  await tester.tap(find.text(_open));
  await tester.pumpAndSettle();
  return picker;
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

  testWidgets('dogs picked in two searches come back together', (tester) async {
    final picker = await _pumpPicker(tester, dogs);
    await _tap(tester, find.text('Anna Verdi'));
    dogs.searchResults = [dogOneResult];

    await _type(tester, ' Rex ');
    await _tap(tester, find.text('Rex'));
    await _tap(tester, find.text('Aggiungi 2 cani'));

    expect(dogs.searches.last.query, 'Rex');
    expect(picker.picked, [_namesakeResult, dogOneResult]);
  });

  testWidgets('a picked dog is marked', (tester) async {
    await _pumpPicker(tester, dogs);

    await _tap(tester, find.text('Anna Verdi'));

    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(find.text('Aggiungi 1 cane'), findsOneWidget);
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

  testWidgets('a search without results says so', (tester) async {
    dogs.searchResults = [];

    await _pumpPicker(tester, dogs);

    expect(find.text('Nessun cane'), findsOneWidget);
  });

  testWidgets('a network error offers a retry', (tester) async {
    dogs.failure = ApiFailure.network;
    await _pumpPicker(tester, dogs);
    dogs.failure = null;

    await _tap(tester, find.text('Riprova'));

    expect(find.text('Luna'), findsNWidgets(2));
  });

  testWidgets('the next page is loaded on request', (tester) async {
    dogs.searchResults = [
      for (var index = 0; index <= dogPageSize; index++)
        dogOneResult.copyWith(dog: dogOne.copyWith(id: 'many-$index')),
    ];
    await _pumpPicker(tester, dogs);
    final more = find.text('Carica altri');

    await tester.scrollUntilVisible(more, _scrollStep, scrollable: _list());
    await _tap(tester, more);

    expect(dogs.searches.last.offset, dogPageSize);
    expect(more, findsNothing);
  });

  testWidgets('a failing next page is reported', (tester) async {
    dogs.searchResults = [
      for (var index = 0; index <= dogPageSize; index++)
        dogOneResult.copyWith(dog: dogOne.copyWith(id: 'many-$index')),
    ];
    await _pumpPicker(tester, dogs);
    final more = find.text('Carica altri');
    await tester.scrollUntilVisible(more, _scrollStep, scrollable: _list());
    dogs.failure = ApiFailure.network;

    await _tap(tester, more);

    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('back returns nothing', (tester) async {
    final picker = await _pumpPicker(tester, dogs);
    await _tap(tester, find.text('Anna Verdi'));

    await _tap(tester, find.byIcon(Icons.arrow_back));

    expect(picker.picked, isNull);
    expect(find.text(_open), findsOneWidget);
  });
}
