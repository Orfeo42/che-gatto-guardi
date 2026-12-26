import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/ui/app.dart';
import 'package:che_gatto_guardi/ui/core/money.dart';
import 'package:che_gatto_guardi/ui/invoices/invoice_paths.dart';
import 'package:che_gatto_guardi/ui/shell/shell_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../fake_repositories.dart';
import '../../fake_user_repository.dart';

const _phoneSize = Size(390, 844);
const _desktopSize = Size(1280, 900);
const _pixelRatio = 1.0;
const _secondId = 'appointment-2';
const _newAmountMinor = 4000;
const _otherCurrency = 'CHF';
const _hugeAmountMinor = 99999999999;
const _longName =
    'Maria Antonietta Vittoria Alessandra della Rovere Montefeltro Sforza';
const _longService = 'Pensione completa con passeggiata serale al parco';
const _manyDogs = [
  'Argo',
  'Briciola',
  'Cannella',
  'Dante',
  'Ettore',
  'Fulmine',
  'Ginevra',
  'Hachiko',
];

class _Texts {
  const _Texts({
    required this.locale,
    required this.invoices,
    required this.newInvoice,
    required this.billableCustomers,
    required this.nothingToBill,
    required this.customerNothingToBill,
    required this.summary,
    required this.singleDay,
    required this.firstMonth,
    required this.secondMonth,
    required this.bothSelected,
    required this.oneSelected,
    required this.noneSelected,
    required this.createDraft,
    required this.notBillable,
    required this.network,
    required this.retry,
    required this.back,
    required this.rows,
    required this.deleteDraft,
    required this.delete,
    required this.mixedCurrencies,
    required this.unconfirmed,
    required this.totalChanged,
    required this.agenda,
  });

  final String locale;
  final String invoices;
  final String newInvoice;
  final String billableCustomers;
  final String nothingToBill;
  final String customerNothingToBill;
  final String summary;
  final String singleDay;
  final String firstMonth;
  final String secondMonth;
  final String bothSelected;
  final String oneSelected;
  final String noneSelected;
  final String createDraft;
  final String notBillable;
  final String network;
  final String retry;
  final String back;
  final String rows;
  final String deleteDraft;
  final String delete;
  final String mixedCurrencies;
  final String unconfirmed;
  final String totalChanged;
  final String agenda;
}

const _english = _Texts(
  locale: 'en',
  invoices: 'Invoices',
  newInvoice: 'New invoice',
  billableCustomers: 'Customers with work to bill',
  nothingToBill: 'There is nothing to bill',
  customerNothingToBill: 'There is nothing left to bill for this customer',
  summary: '2 appointments, since Nov 12',
  singleDay: '1 appointment, Nov 12',
  firstMonth: 'November',
  secondMonth: 'December',
  bothSelected: '2 of 2 selected',
  oneSelected: '1 of 2 selected',
  noneSelected: '0 of 2 selected',
  createDraft: 'Create draft',
  notBillable:
      'No new draft was created: a selected appointment cannot be billed '
      'anymore. Check the updated list and the invoices',
  network: 'Unable to reach the server',
  retry: 'Retry',
  back: 'Back',
  rows: 'Rows',
  deleteDraft: 'Delete draft',
  delete: 'Delete',
  mixedCurrencies: 'The currency does not match the required one',
  unconfirmed:
      'The server did not answer: the draft may have been created. Check the '
      'invoices too before trying again',
  totalChanged:
      'The amounts have changed: check the total again before creating the '
      'draft',
  agenda: 'Agenda',
);

const _italian = _Texts(
  locale: 'it',
  invoices: 'Fatture',
  newInvoice: 'Nuova fattura',
  billableCustomers: 'Clienti con lavori da fatturare',
  nothingToBill: "Non c'è niente da fatturare",
  customerNothingToBill: "Non c'è più niente da fatturare per questo cliente",
  summary: '2 appuntamenti, dal 12 nov',
  singleDay: '1 appuntamento, 12 nov',
  firstMonth: 'Novembre',
  secondMonth: 'Dicembre',
  bothSelected: '2 di 2 selezionati',
  oneSelected: '1 di 2 selezionati',
  noneSelected: '0 di 2 selezionati',
  createDraft: 'Crea bozza',
  notBillable:
      'Nessuna nuova bozza creata: un appuntamento selezionato non è più '
      "fatturabile. Controlla l'elenco aggiornato e le fatture",
  network: 'Impossibile raggiungere il server',
  retry: 'Riprova',
  back: 'Indietro',
  rows: 'Righe',
  deleteDraft: 'Elimina bozza',
  delete: 'Elimina',
  mixedCurrencies: 'La valuta non corrisponde a quella richiesta',
  unconfirmed:
      'Il server non ha risposto: la bozza potrebbe essere stata creata. '
      'Controlla anche tra le fatture prima di riprovare',
  totalChanged:
      'Gli importi sono cambiati: ricontrolla il totale prima di creare la '
      'bozza',
  agenda: 'Agenda',
);

class _Variant {
  const _Variant(this.name, this.size, this.texts);

  final String name;
  final Size size;
  final _Texts texts;
}

const _variants = [
  _Variant('phone italian', _phoneSize, _italian),
  _Variant('phone english', _phoneSize, _english),
  _Variant('desktop italian', _desktopSize, _italian),
  _Variant('desktop english', _desktopSize, _english),
];

final _today = DateTime.now();
final _november = buildBillableAppointment(
  serviceDate: '${_today.year}-11-12',
  dogNames: ['Luna', 'Rex'],
);
final _december = buildBillableAppointment(
  id: _secondId,
  serviceDate: '${_today.year}-12-05',
  serviceName: 'Boarding',
  amountMinor: secondRowAmountMinor,
);
final _customer = buildBillableCustomer(
  firstServiceDate: '${_today.year}-11-12',
  lastServiceDate: '${_today.year}-12-05',
);

Future<FakeRepositories> _pumpApp(
  WidgetTester tester,
  _Variant variant, {
  List<BillableCustomer>? customers,
  List<BillableAppointment>? appointments,
  String? route,
}) async {
  tester.view.physicalSize = variant.size;
  tester.view.devicePixelRatio = _pixelRatio;
  tester.platformDispatcher.localesTestValue = [Locale(variant.texts.locale)];
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  if (route != null) {
    tester.platformDispatcher.defaultRouteNameTestValue = route;
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
  }
  final fakes = FakeRepositories();
  fakes.invoices.customersToBill = customers ?? [_customer];
  fakes.invoices.appointmentsToBill = appointments ?? [_november, _december];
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
  if (route != null) {
    return fakes;
  }
  await _tap(tester, _destination(variant.texts.invoices));
  return fakes;
}

Finder _destination(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is NavigationBar || widget is NavigationRail,
  ),
  matching: find.text(label),
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _openCustomers(WidgetTester tester) =>
    _tap(tester, find.byType(FloatingActionButton));

Future<void> _openCustomer(WidgetTester tester, {String? name}) async {
  await _openCustomers(tester);
  await _tap(tester, find.text(name ?? _customer.customerName));
}

Finder _createButton(_Texts texts) =>
    find.widgetWithText(FilledButton, texts.createDraft);

bool _canCreate(WidgetTester tester, _Texts texts) =>
    tester.widget<FilledButton>(_createButton(texts)).onPressed != null;

String _money(_Texts texts, int amountMinor) =>
    formatMoney(texts.locale, invoiceMoney(amountMinor));

void main() {
  for (final variant in _variants) {
    final texts = variant.texts;
    group(variant.name, () {
      testWidgets('lists a customer with both dogs and the total', (
        tester,
      ) async {
        await _pumpApp(tester, variant);

        await _openCustomers(tester);

        expect(find.text(texts.newInvoice), findsOneWidget);
        expect(find.text(texts.billableCustomers), findsOneWidget);
        expect(find.text(_customer.customerName), findsOneWidget);
        expect(find.text('Luna, Rex'), findsOneWidget);
        expect(find.text(texts.summary), findsOneWidget);
        expect(
          find.text(_money(texts, firstRowAmountMinor + secondRowAmountMinor)),
          findsOneWidget,
        );
      });

      testWidgets('a single day has no since and no total when unknown', (
        tester,
      ) async {
        await _pumpApp(
          tester,
          variant,
          customers: [
            buildBillableCustomer(
              appointmentCount: 1,
              firstServiceDate: '${_today.year}-11-12',
              lastServiceDate: '${_today.year}-11-12',
              totalMinor: null,
            ),
          ],
        );

        await _openCustomers(tester);

        expect(find.text(texts.singleDay), findsOneWidget);
        expect(find.textContaining('€'), findsNothing);
      });

      testWidgets('says when there is nothing to bill', (tester) async {
        await _pumpApp(tester, variant, customers: []);

        await _openCustomers(tester);

        expect(find.text(texts.nothingToBill), findsOneWidget);
      });

      testWidgets('the customer list can be retried after a network error', (
        tester,
      ) async {
        final fakes = await _pumpApp(tester, variant);
        fakes.invoices.failure = ApiFailure.network;
        await _openCustomers(tester);
        expect(find.text(texts.network), findsOneWidget);

        fakes.invoices.failure = null;
        await _tap(tester, find.text(texts.retry));

        expect(find.text(_customer.customerName), findsOneWidget);
      });

      testWidgets('the work is grouped by month and all selected', (
        tester,
      ) async {
        await _pumpApp(tester, variant);

        await _openCustomer(tester);

        expect(find.text(customerOne.name), findsOneWidget);
        expect(find.text(texts.firstMonth), findsOneWidget);
        expect(find.text(texts.secondMonth), findsOneWidget);
        expect(find.text(texts.bothSelected), findsOneWidget);
        expect(
          tester
              .widgetList<Checkbox>(find.byType(Checkbox))
              .map((checkbox) => checkbox.value),
          [true, true],
        );
        expect(
          find.text(_money(texts, firstRowAmountMinor + secondRowAmountMinor)),
          findsOneWidget,
        );
      });

      testWidgets('leaving work out changes the total until nothing is left', (
        tester,
      ) async {
        await _pumpApp(tester, variant);
        await _openCustomer(tester);

        await _tap(tester, find.textContaining('Walk'));

        expect(find.text(texts.oneSelected), findsOneWidget);
        expect(
          find.text(_money(texts, secondRowAmountMinor)),
          findsNWidgets(2),
        );

        await _tap(tester, find.textContaining('Boarding'));

        expect(find.text(texts.noneSelected), findsOneWidget);
        expect(find.text(_money(texts, 0)), findsOneWidget);
        expect(_canCreate(tester, texts), isFalse);
      });

      testWidgets('creating the draft opens it and back shows the list', (
        tester,
      ) async {
        final fakes = await _pumpApp(tester, variant);
        await _openCustomer(tester);
        await _tap(tester, find.textContaining('Walk'));

        await _tap(tester, _createButton(texts));

        expect(fakes.invoices.generated.single.appointmentIds, [_secondId]);
        expect(find.text(texts.rows), findsOneWidget);

        await _tap(tester, find.byTooltip(texts.back));

        expect(find.byType(FloatingActionButton), findsOneWidget);
        expect(find.text(customerOne.name), findsOneWidget);
      });

      testWidgets('a draft created after a reload opens and is listed', (
        tester,
      ) async {
        final fakes = await _pumpApp(
          tester,
          variant,
          route: billableCustomerPath(customerId),
        );
        expect(find.text(texts.bothSelected), findsOneWidget);

        await _tap(tester, _createButton(texts));

        expect(fakes.invoices.generated, hasLength(1));
        expect(find.text(texts.rows), findsOneWidget);

        await _tap(tester, find.byTooltip(texts.back));

        expect(find.byType(FloatingActionButton), findsOneWidget);
        expect(find.text(customerOne.name), findsOneWidget);
      });

      testWidgets('a new draft that is deleted leaves the list', (
        tester,
      ) async {
        await _pumpApp(tester, variant);
        await _openCustomer(tester);
        await _tap(tester, _createButton(texts));

        await tester.ensureVisible(find.text(texts.deleteDraft));
        await _tap(tester, find.text(texts.deleteDraft));
        await _tap(
          tester,
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text(texts.delete),
          ),
        );

        expect(find.byType(FloatingActionButton), findsOneWidget);
        expect(find.text(customerOne.name), findsNothing);
      });

      testWidgets('there is no way out while the draft is being created', (
        tester,
      ) async {
        final fakes = await _pumpApp(tester, variant);
        fakes.invoices.generateGate = Completer<void>();
        await _openCustomer(tester);
        await tester.tap(_createButton(texts));
        await tester.pump();

        await tester.tap(find.byTooltip(texts.back));
        await tester.binding.handlePopRoute();
        await tester.pump(const Duration(seconds: 1));

        expect(find.text(texts.bothSelected), findsOneWidget);

        fakes.invoices.generateGate!.complete();
        await tester.pumpAndSettle();
        expect(find.text(texts.rows), findsOneWidget);
      });

      testWidgets('after a failed creation it is possible to go back', (
        tester,
      ) async {
        final fakes = await _pumpApp(tester, variant);
        fakes.invoices.generateGate = Completer<void>();
        fakes.invoices.writeFailure = ApiFailure.network;
        await _openCustomer(tester);
        await tester.tap(_createButton(texts));
        await tester.pump();

        fakes.invoices.generateGate!.complete();
        await tester.pumpAndSettle();
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();

        expect(find.text(texts.billableCustomers), findsOneWidget);
        await _tap(tester, find.byTooltip(texts.back));
        expect(find.byType(FloatingActionButton), findsOneWidget);
      });

      testWidgets('the shown total is sent', (tester) async {
        final fakes = await _pumpApp(tester, variant);
        await _openCustomer(tester);
        await _tap(tester, find.textContaining('Walk'));

        await _tap(tester, _createButton(texts));

        expect(
          fakes.invoices.generated.single.expectedTotal,
          invoiceMoney(secondRowAmountMinor),
        );
      });

      testWidgets('changed amounts are explained and reloaded', (tester) async {
        final fakes = await _pumpApp(tester, variant);
        await _openCustomer(tester);
        await _tap(tester, find.textContaining('Walk'));
        fakes.invoices.writeFailure = ApiFailure.conflict;
        fakes.invoices.failureCode = ProblemCode.invoiceTotalChanged;
        fakes.invoices.appointmentsToBill = [
          _november,
          buildBillableAppointment(
            id: _secondId,
            serviceDate: '${_today.year}-12-05',
            serviceName: 'Boarding',
            amountMinor: _newAmountMinor,
          ),
        ];

        await _tap(tester, _createButton(texts));

        expect(find.text(texts.totalChanged), findsOneWidget);
        expect(find.text(texts.oneSelected), findsOneWidget);
        expect(find.text(_money(texts, _newAmountMinor)), findsNWidgets(2));

        await _tap(tester, find.textContaining('Walk'));

        expect(find.text(texts.totalChanged), findsNothing);
      });

      testWidgets('mixed currencies cannot be billed together', (tester) async {
        await _pumpApp(
          tester,
          variant,
          appointments: [
            _november,
            buildBillableAppointment(id: _secondId, currency: _otherCurrency),
          ],
        );

        await _openCustomer(tester);

        expect(find.text(texts.mixedCurrencies), findsOneWidget);
        expect(_canCreate(tester, texts), isFalse);
      });

      testWidgets('a lost answer sends to the invoices and reloads', (
        tester,
      ) async {
        final fakes = await _pumpApp(tester, variant);
        await _openCustomer(tester);
        fakes.invoices.writeFailure = ApiFailure.network;
        fakes.invoices.appointmentsToBill = [];

        await _tap(tester, _createButton(texts));

        expect(find.text(texts.unconfirmed), findsOneWidget);
        expect(find.text(texts.customerNothingToBill), findsOneWidget);
        expect(_createButton(texts), findsNothing);
      });

      testWidgets('coming back to the tab reloads the work once', (
        tester,
      ) async {
        final fakes = await _pumpApp(tester, variant);
        await _openCustomer(tester);
        await _tap(tester, find.textContaining('Walk'));
        await _tap(tester, _destination(texts.agenda));
        fakes.invoices.appointmentsToBill = [_december];

        await tester.tap(_destination(texts.invoices));
        await tester.pump();
        expect(find.byType(CircularProgressIndicator), findsNothing);
        await tester.pumpAndSettle();

        expect(fakes.invoices.billableRequests, hasLength(2));
        expect(find.textContaining('Walk'), findsNothing);
        expect(find.textContaining('Boarding'), findsOneWidget);
      });

      testWidgets('a failed reload of the work is shown on the tab', (
        tester,
      ) async {
        final fakes = await _pumpApp(tester, variant);
        await _openCustomer(tester);
        await _tap(tester, _destination(texts.agenda));
        fakes.invoices.failure = ApiFailure.network;

        await _tap(tester, _destination(texts.invoices));

        expect(find.text(texts.network), findsOneWidget);
        expect(find.text(texts.bothSelected), findsOneWidget);
      });

      testWidgets('the work is not reloaded while the draft is being saved', (
        tester,
      ) async {
        final fakes = await _pumpApp(tester, variant);
        fakes.invoices.generateGate = Completer<void>();
        await _openCustomer(tester);
        await tester.tap(_createButton(texts));
        await tester.pump();

        await tester.tap(_destination(texts.agenda));
        await tester.pump(const Duration(seconds: 1));
        await tester.tap(_destination(texts.invoices));
        await tester.pump(const Duration(seconds: 1));

        expect(fakes.invoices.billableRequests, hasLength(1));
        fakes.invoices.generateGate!.complete();
        await tester.pumpAndSettle();
        expect(find.text(texts.rows), findsOneWidget);
      });

      testWidgets('coming back to the tab keeps what was left out', (
        tester,
      ) async {
        await _pumpApp(tester, variant);
        await _openCustomer(tester);
        await _tap(tester, find.textContaining('Walk'));

        await _tap(tester, _destination(texts.agenda));
        await _tap(tester, _destination(texts.invoices));

        expect(find.text(texts.oneSelected), findsOneWidget);
      });

      testWidgets('coming back to the tab reloads the customers once', (
        tester,
      ) async {
        final fakes = await _pumpApp(tester, variant);
        await _openCustomers(tester);
        final requests = fakes.invoices.customerRequests;
        await _tap(tester, _destination(texts.agenda));
        fakes.invoices.customersToBill = [];

        await _tap(tester, _destination(texts.invoices));

        expect(fakes.invoices.customerRequests, requests + 1);
        expect(find.text(texts.nothingToBill), findsOneWidget);
      });

      testWidgets('going back reloads the customers once', (tester) async {
        final fakes = await _pumpApp(tester, variant);
        await _openCustomer(tester);
        final requests = fakes.invoices.customerRequests;
        fakes.invoices.customersToBill = [];

        await _tap(tester, find.byTooltip(texts.back));

        expect(fakes.invoices.customerRequests, requests + 1);
        expect(find.text(texts.nothingToBill), findsOneWidget);
      });

      testWidgets('a failed reload of the customers is shown', (tester) async {
        final fakes = await _pumpApp(tester, variant);
        await _openCustomer(tester);
        fakes.invoices.failure = ApiFailure.network;

        await _tap(tester, find.byTooltip(texts.back));

        expect(find.text(texts.network), findsOneWidget);
        expect(find.text(_customer.customerName), findsOneWidget);
      });

      testWidgets('work of another year shows the year', (tester) async {
        final year = _today.year - 1;
        await _pumpApp(
          tester,
          variant,
          customers: [
            buildBillableCustomer(
              firstServiceDate: '$year-11-12',
              lastServiceDate: '$year-12-05',
            ),
          ],
          appointments: [buildBillableAppointment(serviceDate: '$year-12-05')],
        );
        await _openCustomers(tester);
        expect(find.textContaining('$year'), findsOneWidget);

        await _tap(tester, find.text(_customer.customerName));

        expect(find.text('${texts.secondMonth} $year'), findsOneWidget);
        expect(
          find.textContaining('$year · Walk', findRichText: true),
          findsOneWidget,
        );
      });

      for (final reloaded in [false, true]) {
        testWidgets('a draft saved on another tab does not move the user, '
            'opened from the route $reloaded', (tester) async {
          final fakes = await _pumpApp(
            tester,
            variant,
            route: reloaded ? billableCustomerPath(customerId) : null,
          );
          if (!reloaded) {
            await _openCustomer(tester);
          }
          fakes.invoices.generateGate = Completer<void>();
          await tester.tap(_createButton(texts));
          await tester.pump();
          await _tap(tester, _destination(texts.agenda));

          fakes.invoices.generateGate!.complete();
          await tester.pumpAndSettle();

          expect(find.byType(FloatingActionButton), findsOneWidget);
          expect(find.text(texts.rows), findsNothing);
          expect(find.text(texts.billableCustomers), findsNothing);

          await _tap(tester, _destination(texts.invoices));

          expect(find.byType(FloatingActionButton), findsOneWidget);
          expect(find.text(customerOne.name), findsOneWidget);
          expect(find.text(texts.billableCustomers), findsNothing);

          await _tap(tester, find.text(customerOne.name));
          expect(find.text(texts.rows), findsOneWidget);
          await _tap(tester, find.byTooltip(texts.back));

          expect(find.byType(FloatingActionButton), findsOneWidget);
          expect(find.text(texts.billableCustomers), findsNothing);
          expect(find.text(texts.newInvoice), findsNothing);
          expect(find.text(texts.createDraft), findsNothing);
          expect(tester.takeException(), isNull);
        });
      }

      testWidgets('a double tap creates one draft', (tester) async {
        final fakes = await _pumpApp(tester, variant);
        fakes.invoices.generateGate = Completer<void>();
        await _openCustomer(tester);

        await tester.tap(_createButton(texts));
        await tester.tap(_createButton(texts));
        await tester.pump();

        expect(_canCreate(tester, texts), isFalse);
        fakes.invoices.generateGate!.complete();
        await tester.pumpAndSettle();
        expect(fakes.invoices.generated, hasLength(1));
        expect(find.text(texts.rows), findsOneWidget);
      });

      testWidgets('refused work is explained and the list reloaded', (
        tester,
      ) async {
        final fakes = await _pumpApp(tester, variant);
        await _openCustomer(tester);
        await _tap(tester, find.textContaining('Walk'));
        fakes.invoices.writeFailure = ApiFailure.conflict;
        fakes.invoices.failureCode = ProblemCode.appointmentNotBillable;

        await _tap(tester, _createButton(texts));

        expect(find.text(texts.notBillable), findsOneWidget);
        expect(find.text(texts.oneSelected), findsOneWidget);
        expect(find.text(texts.rows), findsNothing);
        expect(fakes.invoices.billableRequests, hasLength(2));
      });

      testWidgets('refused work with nothing left says both', (tester) async {
        final fakes = await _pumpApp(tester, variant);
        await _openCustomer(tester);
        fakes.invoices.writeFailure = ApiFailure.conflict;
        fakes.invoices.failureCode = ProblemCode.appointmentNotBillable;
        fakes.invoices.appointmentsToBill = [];

        await _tap(tester, _createButton(texts));

        expect(find.text(texts.notBillable), findsOneWidget);
        expect(find.text(texts.customerNothingToBill), findsOneWidget);
        expect(_createButton(texts), findsNothing);
      });

      testWidgets('the work can be retried after a network error', (
        tester,
      ) async {
        final fakes = await _pumpApp(tester, variant);
        await _openCustomers(tester);
        fakes.invoices.failure = ApiFailure.network;
        await _tap(tester, find.text(_customer.customerName));
        expect(find.text(texts.network), findsOneWidget);
        expect(_createButton(texts), findsNothing);

        fakes.invoices.failure = null;
        await _tap(tester, find.text(texts.retry));

        expect(find.text(texts.bothSelected), findsOneWidget);
      });

      testWidgets('a network error on create allows another try', (
        tester,
      ) async {
        final fakes = await _pumpApp(tester, variant);
        await _openCustomer(tester);
        fakes.invoices.writeFailure = ApiFailure.network;

        await _tap(tester, _createButton(texts));
        expect(find.text(texts.unconfirmed), findsOneWidget);

        fakes.invoices.writeFailure = null;
        await _tap(tester, _createButton(texts));

        expect(find.text(texts.rows), findsOneWidget);
      });

      testWidgets('long names, many dogs and huge amounts do not overflow', (
        tester,
      ) async {
        await _pumpApp(
          tester,
          variant,
          customers: [
            buildBillableCustomer(
              name: _longName,
              dogNames: _manyDogs,
              totalMinor: _hugeAmountMinor,
            ),
          ],
          appointments: [
            buildBillableAppointment(
              serviceName: _longService,
              dogNames: _manyDogs,
              amountMinor: _hugeAmountMinor,
            ),
          ],
        );

        await _openCustomer(tester, name: _longName);

        expect(tester.takeException(), isNull);
        expect(find.text(_money(texts, _hugeAmountMinor)), findsNWidgets(2));
      });
    });
  }
}
