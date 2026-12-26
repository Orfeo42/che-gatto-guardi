import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/ui/app.dart';
import 'package:che_gatto_guardi/ui/core/amount_field.dart';
import 'package:che_gatto_guardi/ui/core/limits.dart';
import 'package:che_gatto_guardi/ui/shell/shell_view_model.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:che_gatto_guardi/data/api_exception.dart';

import '../fake_repositories.dart';
import '../fake_user_repository.dart';

const phoneSize = Size(390, 1600);
const desktopSize = Size(1280, 800);
const pixelRatio = 1.0;

class _Variant {
  const _Variant(this.name, this.size, this.locale, this.texts);

  final String name;
  final Size size;
  final Locale locale;
  final _Texts texts;
}

class _Texts {
  const _Texts({
    required this.customers,
    required this.services,
    required this.defaultLabel,
    required this.addresses,
    required this.dogs,
    required this.prices,
    required this.price,
    required this.walkDefault,
    required this.boardingDefault,
    required this.priceHint,
    required this.delete,
    required this.conflict,
    required this.defaultAddressInUse,
    required this.required,
    required this.newCustomer,
    required this.save,
    required this.removePhoto,
    required this.pricingHourly,
    required this.listedPrices,
    required this.amount,
    required this.walkHint,
    required this.boardingHint,
    required this.hourUnit,
    required this.dayUnit,
  });

  final String customers;
  final String services;
  final String defaultLabel;
  final String addresses;
  final String dogs;
  final String prices;
  final String price;
  final String walkDefault;
  final String boardingDefault;
  final String priceHint;
  final String delete;
  final String conflict;
  final String defaultAddressInUse;
  final String required;
  final String newCustomer;
  final String save;
  final String removePhoto;
  final String pricingHourly;
  final List<String> listedPrices;
  final String amount;
  final String walkHint;
  final String boardingHint;
  final String hourUnit;
  final String dayUnit;
}

const _english = _Texts(
  customers: 'Customers',
  services: 'Services',
  defaultLabel: 'Default',
  addresses: 'Addresses',
  dogs: 'Dogs',
  prices: 'Prices',
  price: '12.50',
  walkDefault: '€5.00 / hour',
  boardingDefault: '€30.00 / day',
  priceHint: 'A dog price is an exception to the default price of the service',
  delete: 'Delete',
  conflict: 'This conflicts with existing data: the name is already taken or the item is still in use',
  defaultAddressInUse: 'The default address cannot be deleted while the customer has other addresses',
  required: 'Required',
  newCustomer: 'New customer',
  save: 'Save',
  removePhoto: 'Remove photo',
  pricingHourly: 'Hourly price',
  listedPrices: ['Walk: €15.00 / hour', 'Walk: €12.50 / hour'],
  amount: 'Amount',
  walkHint: '5.00',
  boardingHint: '30.00',
  hourUnit: '€ / hour',
  dayUnit: '€ / day',
);

const _italian = _Texts(
  customers: 'Clienti',
  services: 'Servizi',
  defaultLabel: 'Predefinito',
  addresses: 'Indirizzi',
  dogs: 'Cani',
  prices: 'Prezzi',
  price: '12,50',
  walkDefault: '5,00\u00a0€ / ora',
  boardingDefault: '30,00\u00a0€ / giorno',
  priceHint:
      "Il prezzo di un cane è un'eccezione al prezzo predefinito del servizio",
  delete: 'Elimina',
  conflict: "Conflitto con i dati esistenti: il nome è già in uso o l'elemento è ancora utilizzato",
  defaultAddressInUse: "L'indirizzo predefinito non può essere eliminato finché il cliente ha altri indirizzi",
  required: 'Obbligatorio',
  newCustomer: 'Nuovo cliente',
  save: 'Salva',
  removePhoto: 'Rimuovi foto',
  pricingHourly: 'Prezzo orario',
  listedPrices: ['Walk: 15,00\u00a0€ / ora', 'Walk: 12,50\u00a0€ / ora'],
  amount: 'Importo',
  walkHint: '5,00',
  boardingHint: '30,00',
  hourUnit: '€ / ora',
  dayUnit: '€ / giorno',
);

const _variants = [
  _Variant('phone italian', phoneSize, Locale('it'), _italian),
  _Variant('phone english', phoneSize, Locale('en'), _english),
  _Variant('desktop italian', desktopSize, Locale('it'), _italian),
  _Variant('desktop english', desktopSize, Locale('en'), _english),
];

Future<FakeRepositories> _pumpApp(WidgetTester tester, _Variant variant) async {
  tester.view.physicalSize = variant.size;
  tester.view.devicePixelRatio = pixelRatio;
  tester.platformDispatcher.localesTestValue = [variant.locale];
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  final fakes = FakeRepositories();
  final shell = ShellViewModel(FakeUserRepository(), fakes.settings);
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

Future<void> _openTab(WidgetTester tester, String label) async {
  final navigation = find.byWidgetPredicate(
    (widget) => widget is NavigationBar || widget is NavigationRail,
  );
  await tester.tap(find.descendant(of: navigation, matching: find.text(label)));
  await tester.pumpAndSettle();
}

void main() {
  for (final variant in _variants) {
    final texts = variant.texts;
    group(variant.name, () {
      testWidgets('customer list shows names and phone', (tester) async {
        await _pumpApp(tester, variant);
        await _openTab(tester, texts.customers);

        expect(find.text('Mario Rossi'), findsOneWidget);
        expect(find.text('3331234567'), findsOneWidget);
        expect(find.text('Anna Verdi'), findsOneWidget);
      });

      testWidgets('customer detail shows contact, addresses and dogs', (
        tester,
      ) async {
        await _pumpApp(tester, variant);
        await _openTab(tester, texts.customers);
        await tester.tap(find.text('Mario Rossi'));
        await tester.pumpAndSettle();

        expect(find.text('mario@example.com'), findsOneWidget);
        expect(find.text(texts.addresses), findsOneWidget);
        expect(find.text('Home'), findsOneWidget);
        expect(find.text('Office'), findsOneWidget);
        expect(find.text(texts.defaultLabel), findsOneWidget);
        expect(find.text(texts.dogs), findsOneWidget);
        expect(find.text('Rex'), findsOneWidget);
        expect(find.text('Luna'), findsOneWidget);
        final thumbnail = tester.widget<Image>(find.byType(Image));
        expect((thumbnail.image as NetworkImage).url, photoUrl);
      });

      testWidgets('dog detail shows the photo section and prices', (
        tester,
      ) async {
        await _pumpApp(tester, variant);
        await _openTab(tester, texts.customers);
        await tester.tap(find.text('Mario Rossi'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Rex'));
        await tester.pumpAndSettle();

        expect(find.text(texts.removePhoto), findsOneWidget);
        final photo = tester.widget<Image>(find.byType(Image));
        expect((photo.image as NetworkImage).url, photoUrl);
        expect(find.text(texts.prices), findsOneWidget);
        expect(find.text(texts.priceHint), findsOneWidget);
        expect(find.textContaining(texts.price), findsOneWidget);
        expect(find.textContaining('Walk'), findsNWidgets(2));
      });

      testWidgets('dog prices show the unit of their service', (tester) async {
        await _pumpApp(tester, variant);
        await _openTab(tester, texts.customers);
        await tester.tap(find.text('Mario Rossi'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Rex'));
        await tester.pumpAndSettle();

        for (final listed in texts.listedPrices) {
          expect(find.text(listed), findsOneWidget);
        }
      });

      testWidgets('the price form follows the selected service', (
        tester,
      ) async {
        await _pumpApp(tester, variant);
        await _openTab(tester, texts.customers);
        await tester.tap(find.text('Mario Rossi'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Rex'));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.add));
        await tester.pumpAndSettle();
        InputDecoration decoration() => tester
            .widget<TextField>(
              find.descendant(
                of: find.widgetWithText(AmountField, texts.amount),
                matching: find.byType(TextField),
              ),
            )
            .decoration!;

        expect(decoration().hintText, isNull);
        expect(decoration().suffixText, isNull);

        await tester.tap(find.byType(DropdownButtonFormField<Service>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Walk').last);
        await tester.pumpAndSettle();

        expect(decoration().hintText, texts.walkHint);
        expect(decoration().suffixText, texts.hourUnit);

        await tester.tap(find.byType(DropdownButtonFormField<Service>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Boarding').last);
        await tester.pumpAndSettle();

        expect(decoration().hintText, texts.boardingHint);
        expect(decoration().suffixText, texts.dayUnit);
      });

      testWidgets('services list shows name and pricing', (tester) async {
        await _pumpApp(tester, variant);
        await _openTab(tester, texts.services);

        expect(find.text('Walk'), findsOneWidget);
        expect(find.text(texts.pricingHourly), findsOneWidget);
        expect(find.text(texts.walkDefault), findsOneWidget);
        expect(find.text(texts.boardingDefault), findsOneWidget);
        expect(find.text('Boarding'), findsOneWidget);
      });

      testWidgets('deleting a customer in use shows the conflict message', (
        tester,
      ) async {
        final fakes = await _pumpApp(tester, variant);
        await _openTab(tester, texts.customers);
        await tester.tap(find.text('Mario Rossi'));
        await tester.pumpAndSettle();
        fakes.customers.failure = ApiFailure.conflict;

        await tester.tap(find.byIcon(Icons.delete));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, texts.delete));
        await tester.pumpAndSettle();

        expect(find.text(texts.conflict), findsOneWidget);
      });

      testWidgets('deleting the default address shows its own message', (
        tester,
      ) async {
        final fakes = await _pumpApp(tester, variant);
        await _openTab(tester, texts.customers);
        await tester.tap(find.text('Mario Rossi'));
        await tester.pumpAndSettle();
        fakes.addresses.failure = ApiFailure.conflict;
        fakes.addresses.failureCode = ProblemCode.defaultAddressInUse;

        await tester.tap(
          find.descendant(
            of: find.widgetWithText(ListTile, 'Office'),
            matching: find.byIcon(Icons.more_vert),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(texts.delete));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, texts.delete));
        await tester.pumpAndSettle();

        expect(find.text(texts.defaultAddressInUse), findsOneWidget);
        expect(find.text(texts.conflict), findsNothing);
      });

      testWidgets('the customer form validates required fields', (
        tester,
      ) async {
        final fakes = await _pumpApp(tester, variant);
        await _openTab(tester, texts.customers);
        await tester.tap(find.byIcon(Icons.add));
        await tester.pumpAndSettle();
        expect(find.text(texts.newCustomer), findsOneWidget);

        await tester.tap(find.text(texts.save));
        await tester.pumpAndSettle();

        expect(find.text(texts.required), findsOneWidget);
        expect(fakes.customers.created, isEmpty);
      });
    });
  }

  testWidgets('searching reloads the customers with the query', (tester) async {
    final fakes = await _pumpApp(tester, _variants[1]);
    await _openTab(tester, 'Customers');

    await tester.enterText(find.byType(TextField), '  ann ');
    await tester.pump(searchDebounce);
    await tester.pumpAndSettle();

    expect(fakes.customers.queries.last, 'ann');
  });

  testWidgets('the customer form trims text before sending', (tester) async {
    final fakes = await _pumpApp(tester, _variants[1]);
    await _openTab(tester, 'Customers');
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, '  Gianni  ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(fakes.customers.created.single.name, 'Gianni');
  });

  testWidgets('the default address menu has no delete entry', (tester) async {
    await _pumpApp(tester, _variants[1]);
    await _openTab(tester, 'Customers');
    await tester.tap(find.text('Mario Rossi'));
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Home'),
        matching: find.byIcon(Icons.more_vert),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Delete'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Office'),
        matching: find.byIcon(Icons.more_vert),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('the price form shows a hint and cannot save without services', (
    tester,
  ) async {
    final fakes = await _pumpApp(tester, _variants[1]);
    fakes.services.services = [];
    await _openTab(tester, 'Customers');
    await tester.tap(find.text('Mario Rossi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rex'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    expect(
      find.text('No services yet: create one in the Services tab first'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save'))
          .onPressed,
      isNull,
    );
  });
}
