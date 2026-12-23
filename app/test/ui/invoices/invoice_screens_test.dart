import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/ui/app.dart';
import 'package:che_gatto_guardi/ui/core/calendar.dart';
import 'package:che_gatto_guardi/ui/core/money.dart';
import 'package:che_gatto_guardi/ui/invoices/invoice_discount.dart';
import 'package:che_gatto_guardi/ui/invoices/invoice_period.dart';
import 'package:che_gatto_guardi/ui/shell/shell_view_model.dart';
import 'package:che_gatto_guardi/ui/services/pricing_info_icon.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../fake_repositories.dart';
import '../../fake_user_repository.dart';

const phoneSize = Size(390, 1600);
const desktopSize = Size(1280, 1600);
const pixelRatio = 1.0;
const _percentInput = '10';
const _percentBasisPoints = 1000;
const _amountDiscountMinor = 150;
const _rowDiscountInput = '3';
const _rowDiscountMinor = 300;
const _reason = 'loyal customer';
const _earlyDay = '2';
const _lateDay = '28';
const _okLabel = 'OK';
const _novemberFrom = '2026-11-01';
const _novemberTo = '2026-11-30';
const _octoberFrom = '2026-10-01';
const _octoberTo = '2026-10-31';

class _Texts {
  const _Texts({
    required this.locale,
    required this.invoices,
    required this.draft,
    required this.sent,
    required this.paid,
    required this.all,
    required this.empty,
    required this.newInvoice,
    required this.chooseCustomer,
    required this.generate,
    required this.nothingToBill,
    required this.discountExceeds,
    required this.send,
    required this.pay,
    required this.deleteDraft,
    required this.globalDiscount,
    required this.editRowDiscount,
    required this.removeRow,
    required this.lastRowHint,
    required this.percent,
    required this.percentField,
    required this.reasonField,
    required this.reasonNeedsDiscount,
    required this.save,
    required this.cancel,
    required this.delete,
    required this.rows,
    required this.listPrice,
    required this.fixedPrice,
    required this.servicePrice,
    required this.quantity,
    required this.rangeFrom,
    required this.rangeTo,
    required this.rangeInverted,
    required this.notDraft,
    required this.kindAmount,
    required this.emptyAmount,
    required this.amountError,
    required this.percentValue,
    required this.amountValue,
    required this.kindNone,
    required this.periodRange,
  });

  final String locale;
  final String invoices;
  final String draft;
  final String sent;
  final String paid;
  final String all;
  final String empty;
  final String newInvoice;
  final String chooseCustomer;
  final String generate;
  final String nothingToBill;
  final String discountExceeds;
  final String send;
  final String pay;
  final String deleteDraft;
  final String globalDiscount;
  final String editRowDiscount;
  final String removeRow;
  final String lastRowHint;
  final String percent;
  final String percentField;
  final String reasonField;
  final String reasonNeedsDiscount;
  final String save;
  final String cancel;
  final String delete;
  final String rows;
  final String listPrice;
  final String fixedPrice;
  final String servicePrice;
  final String quantity;
  final String rangeFrom;
  final String rangeTo;
  final String rangeInverted;
  final String notDraft;
  final String kindAmount;
  final String emptyAmount;
  final String amountError;
  final String percentValue;
  final String amountValue;
  final String kindNone;
  final String periodRange;
}

const _english = _Texts(
  locale: 'en',
  invoices: 'Invoices',
  draft: 'Draft',
  sent: 'Sent',
  paid: 'Paid',
  all: 'All',
  empty: 'No invoices',
  newInvoice: 'Generate invoice',
  chooseCustomer: 'Choose a customer',
  generate: 'Generate',
  nothingToBill: 'No completed appointment to bill in the period',
  discountExceeds: 'The discount is larger than the amount it applies to',
  send: 'Mark as sent',
  pay: 'Mark as paid',
  deleteDraft: 'Delete draft',
  globalDiscount: 'Global discount',
  editRowDiscount: 'Edit discount',
  removeRow: 'Remove row',
  lastRowHint: 'The last row cannot be removed: delete the draft instead',
  percent: 'Percent',
  percentField: 'Percent (0-100)',
  reasonField: 'Reason',
  reasonNeedsDiscount: 'A reason needs a discount',
  save: 'Save',
  cancel: 'Cancel',
  delete: 'Delete',
  rows: 'Rows',
  listPrice: 'Dog price',
  fixedPrice: 'Fixed price',
  servicePrice: 'Service price',
  quantity: '1.25 h ×',
  rangeFrom: 'From',
  rangeTo: 'To',
  rangeInverted: 'The end date is before the start date',
  notDraft: 'Only a draft can be changed: reload the invoice',
  kindAmount: 'Amount',
  emptyAmount: '0.00',
  amountError: 'Enter an amount like 12.50',
  percentValue: '10.00',
  amountValue: '1.50',
  kindNone: 'No discount',
  periodRange: 'Custom range',
);

const _italian = _Texts(
  locale: 'it',
  invoices: 'Fatture',
  draft: 'Bozza',
  sent: 'Inviata',
  paid: 'Pagata',
  all: 'Tutte',
  empty: 'Nessuna fattura',
  newInvoice: 'Genera fattura',
  chooseCustomer: 'Scegli un cliente',
  generate: 'Genera',
  nothingToBill: 'Nessun appuntamento completato da fatturare nel periodo',
  discountExceeds: "Lo sconto supera l'importo a cui si applica",
  send: 'Segna come inviata',
  pay: 'Segna come pagata',
  deleteDraft: 'Elimina bozza',
  globalDiscount: 'Sconto complessivo',
  editRowDiscount: 'Modifica sconto',
  removeRow: 'Rimuovi riga',
  lastRowHint: "L'ultima riga non può essere rimossa: elimina la bozza",
  percent: 'Percentuale',
  percentField: 'Percentuale (0-100)',
  reasonField: 'Motivo',
  reasonNeedsDiscount: 'Il motivo richiede uno sconto',
  save: 'Salva',
  cancel: 'Annulla',
  delete: 'Elimina',
  rows: 'Righe',
  listPrice: 'Prezzo del cane',
  fixedPrice: 'Prezzo fisso',
  servicePrice: 'Prezzo del servizio',
  quantity: '1,25 h ×',
  rangeFrom: 'Dal',
  rangeTo: 'Al',
  rangeInverted: 'La data di fine è prima della data di inizio',
  notDraft: 'Solo una bozza può essere modificata: ricarica la fattura',
  kindAmount: 'Importo',
  emptyAmount: '0,00',
  amountError: 'Inserisci un importo come 12,50',
  percentValue: '10,00',
  amountValue: '1,50',
  kindNone: 'Nessuno sconto',
  periodRange: 'Intervallo',
);

class _Variant {
  const _Variant(this.name, this.size, this.texts);

  final String name;
  final Size size;
  final _Texts texts;
}

const _variants = [
  _Variant('phone italian', phoneSize, _italian),
  _Variant('phone english', phoneSize, _english),
  _Variant('desktop italian', desktopSize, _italian),
  _Variant('desktop english', desktopSize, _english),
];

Future<FakeRepositories> _pumpApp(
  WidgetTester tester,
  _Variant variant, {
  List<Invoice> invoices = const [],
}) async {
  tester.view.physicalSize = variant.size;
  tester.view.devicePixelRatio = pixelRatio;
  tester.platformDispatcher.localesTestValue = [Locale(variant.texts.locale)];
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  final fakes = FakeRepositories();
  fakes.invoices.invoices = invoices;
  fakes.dogs.dogsById = {dogId: dogOne, 'dog-2': dogWithoutPhoto};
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
  final navigation = find.byWidgetPredicate(
    (widget) => widget is NavigationBar || widget is NavigationRail,
  );
  await tester.tap(
    find.descendant(
      of: navigation,
      matching: find.text(variant.texts.invoices),
    ),
  );
  await tester.pumpAndSettle();
  return fakes;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _inDialog(Finder matching) =>
    find.descendant(of: find.byType(AlertDialog), matching: matching);

bool _enabled(WidgetTester tester, Finder finder) =>
    tester.widget<ButtonStyleButton>(finder).onPressed != null;

Future<void> _openDetail(WidgetTester tester, String customerName) =>
    _tap(tester, find.text(customerName));

void main() {
  for (final variant in _variants) {
    final texts = variant.texts;
    final locale = texts.locale;
    group(variant.name, () {
      testWidgets('the list shows customer, period, total and status', (
        tester,
      ) async {
        await _pumpApp(
          tester,
          variant,
          invoices: [
            buildInvoice(),
            buildInvoice(
              id: 'invoice-2',
              invoiceCustomerId: secondCustomerId,
              status: InvoiceStatus.paid,
              periodFrom: _octoberFrom,
              periodTo: _octoberTo,
            ),
          ],
        );

        expect(find.text(customerOne.name), findsOneWidget);
        expect(find.text(customerTwo.name), findsOneWidget);
        expect(
          find.text(formatInvoicePeriod(locale, _novemberFrom, _novemberTo)),
          findsOneWidget,
        );
        expect(
          find.text(formatInvoicePeriod(locale, _octoberFrom, _octoberTo)),
          findsOneWidget,
        );
        expect(
          find.text(
            formatMoney(
              locale,
              invoiceMoney(firstRowAmountMinor + secondRowAmountMinor),
            ),
          ),
          findsNWidgets(2),
        );
        expect(find.widgetWithText(Chip, texts.draft), findsOneWidget);
        expect(find.widgetWithText(Chip, texts.paid), findsOneWidget);
      });

      testWidgets('the status filter narrows the list', (tester) async {
        final fakes = await _pumpApp(
          tester,
          variant,
          invoices: [
            buildInvoice(),
            buildInvoice(
              id: 'invoice-2',
              invoiceCustomerId: secondCustomerId,
              status: InvoiceStatus.sent,
            ),
          ],
        );

        await _tap(tester, find.widgetWithText(ChoiceChip, texts.sent));

        expect(fakes.invoices.listCalls.last.status, InvoiceStatus.sent);
        expect(find.text(customerOne.name), findsNothing);
        expect(find.text(customerTwo.name), findsOneWidget);

        await _tap(tester, find.widgetWithText(ChoiceChip, texts.all));

        expect(find.text(customerOne.name), findsOneWidget);
      });

      testWidgets('an empty list says so', (tester) async {
        await _pumpApp(tester, variant);

        expect(find.text(texts.empty), findsOneWidget);
      });

      testWidgets('the customer filter reaches the repository', (tester) async {
        final fakes = await _pumpApp(
          tester,
          variant,
          invoices: [buildInvoice()],
        );

        await _tap(tester, find.byIcon(Icons.person));
        await _tap(tester, _inDialog(find.text(customerTwo.name)));

        expect(fakes.invoices.listCalls.last.customerId, secondCustomerId);
      });

      testWidgets('generating picks a customer and opens the new invoice', (
        tester,
      ) async {
        final fakes = await _pumpApp(tester, variant);
        await _tap(tester, find.byType(FloatingActionButton));

        final generateButton = find.widgetWithText(
          FilledButton,
          texts.generate,
        );
        expect(_enabled(tester, generateButton), isFalse);
        expect(
          find.text(
            DateFormat.yMMMM(locale).format(addMonths(DateTime.now(), -1)),
          ),
          findsOneWidget,
        );

        await _tap(tester, find.text(texts.chooseCustomer));
        await _tap(tester, _inDialog(find.text(customerOne.name)));
        expect(_enabled(tester, generateButton), isTrue);
        await _tap(tester, generateButton);

        final previousMonth = addMonths(DateTime.now(), -1);
        expect(fakes.invoices.generated.single.customerId, customerId);
        expect(
          fakes.invoices.generated.single.periodFrom,
          formatApiDate(previousMonth),
        );
        expect(
          fakes.invoices.generated.single.periodTo,
          formatApiDate(monthEnd(previousMonth)),
        );
        expect(find.text(texts.rows), findsOneWidget);
      });

      testWidgets('a nothing to bill answer is shown in the dialog', (
        tester,
      ) async {
        final fakes = await _pumpApp(tester, variant);
        fakes.invoices.failure = ApiFailure.invalid;
        fakes.invoices.failureCode = ProblemCode.nothingToBill;
        await _tap(tester, find.byType(FloatingActionButton));
        await _tap(tester, find.text(texts.chooseCustomer));
        await _tap(tester, _inDialog(find.text(customerOne.name)));

        await _tap(tester, find.widgetWithText(FilledButton, texts.generate));

        expect(find.text(texts.nothingToBill), findsOneWidget);
        expect(find.text(texts.rows), findsNothing);
      });

      testWidgets('a row priced by the service default says so', (
        tester,
      ) async {
        await _pumpApp(
          tester,
          variant,
          invoices: [
            buildInvoice(
              rows: [buildInvoiceRow(priceSource: PriceSource.default2)],
            ),
          ],
        );

        await _openDetail(tester, customerOne.name);

        expect(find.text(texts.servicePrice), findsOneWidget);
      });

      testWidgets('a discount above the amount shows its own message', (
        tester,
      ) async {
        final fakes = await _pumpApp(
          tester,
          variant,
          invoices: [buildInvoice()],
        );
        await _openDetail(tester, customerOne.name);
        fakes.invoices.writeFailure = ApiFailure.invalid;
        fakes.invoices.failureCode = ProblemCode.discountExceedsAmount;

        await _tap(tester, find.byTooltip(texts.editRowDiscount).first);
        await tester.enterText(
          _inDialog(find.byType(TextFormField)),
          _rowDiscountInput,
        );
        await _tap(tester, _inDialog(find.text(texts.save)));

        expect(find.text(texts.discountExceeds), findsOneWidget);
      });

      testWidgets('a draft shows its rows, totals and every action', (
        tester,
      ) async {
        await _pumpApp(
          tester,
          variant,
          invoices: [
            buildInvoice(
              rows: [
                buildInvoiceRow(priceSource: PriceSource.override),
                buildInvoiceRow(
                  id: 'row-2',
                  rowDogId: 'dog-2',
                  amountMinor: secondRowAmountMinor,
                  discountMinor: _rowDiscountMinor,
                ),
              ],
            ),
          ],
        );
        await _openDetail(tester, customerOne.name);

        expect(find.text(texts.rows), findsOneWidget);
        expect(find.text('Walk'), findsNWidgets(2));
        expect(find.textContaining(dogOne.name), findsOneWidget);
        expect(find.textContaining(dogWithoutPhoto.name), findsOneWidget);
        expect(find.textContaining(texts.quantity), findsNWidgets(2));
        expect(find.byType(PricingInfoIcon), findsNWidgets(2));
        expect(find.text(texts.fixedPrice), findsOneWidget);
        expect(find.text(texts.listPrice), findsOneWidget);
        expect(
          find.text(
            formatMoney(
              locale,
              invoiceMoney(firstRowAmountMinor + secondRowAmountMinor),
            ),
          ),
          findsNWidgets(2),
        );
        expect(find.byTooltip(texts.editRowDiscount), findsNWidgets(2));
        expect(find.byTooltip(texts.removeRow), findsNWidgets(2));
        expect(find.widgetWithText(FilledButton, texts.send), findsOneWidget);
        expect(
          find.widgetWithText(OutlinedButton, texts.globalDiscount),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(OutlinedButton, texts.deleteDraft),
          findsOneWidget,
        );
        expect(find.text(texts.lastRowHint), findsNothing);
      });

      testWidgets('the last row of a draft cannot be removed', (tester) async {
        await _pumpApp(
          tester,
          variant,
          invoices: [
            buildInvoice(rows: [buildInvoiceRow()]),
          ],
        );
        await _openDetail(tester, customerOne.name);

        expect(find.text(texts.lastRowHint), findsOneWidget);
        expect(
          tester
              .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.delete))
              .onPressed,
          isNull,
        );
      });

      testWidgets('removing a row asks for confirmation', (tester) async {
        final fakes = await _pumpApp(
          tester,
          variant,
          invoices: [buildInvoice()],
        );
        await _openDetail(tester, customerOne.name);

        await _tap(tester, find.byTooltip(texts.removeRow).last);
        await _tap(tester, _inDialog(find.text(texts.cancel)));
        expect(fakes.invoices.removedRows, isEmpty);

        await _tap(tester, find.byTooltip(texts.removeRow).last);
        await _tap(
          tester,
          _inDialog(find.widgetWithText(FilledButton, texts.removeRow)),
        );

        expect(fakes.invoices.removedRows, ['row-2']);
        expect(find.byTooltip(texts.removeRow), findsOneWidget);
      });

      testWidgets('a row discount is sent in minor units', (tester) async {
        final fakes = await _pumpApp(
          tester,
          variant,
          invoices: [buildInvoice()],
        );
        await _openDetail(tester, customerOne.name);

        await _tap(tester, find.byTooltip(texts.editRowDiscount).first);
        await tester.enterText(
          _inDialog(find.byType(TextFormField)),
          _rowDiscountInput,
        );
        await _tap(tester, _inDialog(find.text(texts.save)));

        final discount = fakes.invoices.updated.single.rowDiscounts!.single;
        expect(discount.rowId, 'row-1');
        expect(discount.discount.amountMinor, _rowDiscountMinor);
      });

      testWidgets('the row discount dialog is prefilled in the locale', (
        tester,
      ) async {
        await _pumpApp(tester, variant, invoices: [buildInvoice()]);
        await _openDetail(tester, customerOne.name);

        await _tap(tester, find.byTooltip(texts.editRowDiscount).first);

        expect(_inDialog(find.text(texts.emptyAmount)), findsOneWidget);
      });

      testWidgets('an invalid row discount is reported while typing', (
        tester,
      ) async {
        await _pumpApp(tester, variant, invoices: [buildInvoice()]);
        await _openDetail(tester, customerOne.name);
        await _tap(tester, find.byTooltip(texts.editRowDiscount).first);

        await tester.enterText(_inDialog(find.byType(TextFormField)), 'abc');
        await tester.pumpAndSettle();

        expect(find.text(texts.amountError), findsOneWidget);
      });

      for (final isPercent in [true, false]) {
        testWidgets(
          'the global discount is prefilled in the locale, percent $isPercent',
          (tester) async {
            await _pumpApp(
              tester,
              variant,
              invoices: [
                buildInvoice(
                  discount: isPercent
                      ? Discount.asPercentDiscount(
                          basisPoints: _percentBasisPoints,
                        )
                      : Discount.asAmountDiscount(
                          amount: invoiceMoney(_amountDiscountMinor),
                        ),
                ),
              ],
            );
            await _openDetail(tester, customerOne.name);

            await _tap(
              tester,
              find.widgetWithText(OutlinedButton, texts.globalDiscount),
            );

            expect(
              _inDialog(
                find.text(isPercent ? texts.percentValue : texts.amountValue),
              ),
              findsOneWidget,
            );
          },
        );
      }

      testWidgets('a global percent discount needs no reason to be valid', (
        tester,
      ) async {
        final fakes = await _pumpApp(
          tester,
          variant,
          invoices: [buildInvoice()],
        );
        await _openDetail(tester, customerOne.name);

        await _tap(
          tester,
          find.widgetWithText(OutlinedButton, texts.globalDiscount),
        );
        await _tap(
          tester,
          _inDialog(find.byType(DropdownButtonFormField<DiscountKind>)),
        );
        await _tap(tester, find.text(texts.percent).last);
        await tester.enterText(
          find.widgetWithText(TextFormField, texts.percentField),
          _percentInput,
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, texts.reasonField),
          _reason,
        );
        await _tap(tester, _inDialog(find.text(texts.save)));

        final input = fakes.invoices.updated.single;
        expect(
          (input.discount as PercentDiscount).basisPoints,
          _percentBasisPoints,
        );
        expect(input.discountReason, _reason);
      });

      testWidgets('a reason without a discount is rejected', (tester) async {
        final fakes = await _pumpApp(
          tester,
          variant,
          invoices: [buildInvoice()],
        );
        await _openDetail(tester, customerOne.name);

        await _tap(
          tester,
          find.widgetWithText(OutlinedButton, texts.globalDiscount),
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, texts.reasonField),
          _reason,
        );
        await _tap(tester, _inDialog(find.text(texts.save)));

        expect(find.text(texts.reasonNeedsDiscount), findsOneWidget);
        expect(fakes.invoices.updated, isEmpty);
      });

      testWidgets('switching the discount kind clears the typed value', (
        tester,
      ) async {
        await _pumpApp(tester, variant, invoices: [buildInvoice()]);
        await _openDetail(tester, customerOne.name);
        await _tap(
          tester,
          find.widgetWithText(OutlinedButton, texts.globalDiscount),
        );
        await _tap(
          tester,
          _inDialog(find.byType(DropdownButtonFormField<DiscountKind>)),
        );
        await _tap(tester, find.text(texts.percent).last);
        await tester.enterText(
          find.widgetWithText(TextFormField, texts.percentField),
          _percentInput,
        );

        await _tap(
          tester,
          _inDialog(find.byType(DropdownButtonFormField<DiscountKind>)),
        );
        await _tap(tester, find.text(texts.kindAmount).last);

        final value = tester.widget<TextFormField>(
          _inDialog(find.byType(TextFormField)).first,
        );
        expect(value.controller!.text, isEmpty);
        expect(find.text(texts.amountError), findsNothing);
      });

      testWidgets('choosing no discount removes it with its reason', (
        tester,
      ) async {
        final fakes = await _pumpApp(
          tester,
          variant,
          invoices: [
            buildInvoice(
              discount: Discount.asPercentDiscount(
                basisPoints: _percentBasisPoints,
              ),
              discountReason: _reason,
            ),
          ],
        );
        await _openDetail(tester, customerOne.name);
        await _tap(
          tester,
          find.widgetWithText(OutlinedButton, texts.globalDiscount),
        );
        await _tap(
          tester,
          _inDialog(find.byType(DropdownButtonFormField<DiscountKind>)),
        );
        await _tap(tester, find.text(texts.kindNone).last);
        await _tap(tester, _inDialog(find.text(texts.save)));

        expect(find.text(texts.reasonNeedsDiscount), findsNothing);
        final input = fakes.invoices.updated.single;
        expect((input.discount as PercentDiscount).basisPoints, 0);
        expect(input.discountReason, isEmpty);
      });

      testWidgets('the action buttons are disabled while a send is pending', (
        tester,
      ) async {
        final fakes = await _pumpApp(
          tester,
          variant,
          invoices: [buildInvoice()],
        );
        fakes.invoices.sendGate = Completer<void>();
        await _openDetail(tester, customerOne.name);
        final sendButton = find.widgetWithText(FilledButton, texts.send);

        await _tap(tester, sendButton);
        await _tap(
          tester,
          _inDialog(find.widgetWithText(FilledButton, texts.send)),
        );

        expect(_enabled(tester, sendButton), isFalse);
        expect(
          _enabled(
            tester,
            find.widgetWithText(OutlinedButton, texts.globalDiscount),
          ),
          isFalse,
        );

        fakes.invoices.sendGate!.complete();
        await tester.pumpAndSettle();

        expect(fakes.invoices.sentIds, hasLength(1));
      });

      testWidgets('an end date before the start date is explained', (
        tester,
      ) async {
        await _pumpApp(tester, variant);
        await _tap(tester, find.byType(FloatingActionButton));
        await _tap(tester, find.text(texts.chooseCustomer));
        await _tap(tester, _inDialog(find.text(customerOne.name)));
        await _tap(tester, find.text(texts.periodRange));
        expect(find.text(texts.rangeInverted), findsNothing);

        await _tap(tester, find.textContaining(texts.rangeFrom));
        await _tap(tester, find.text(_lateDay).last);
        await _tap(tester, find.text(_okLabel));
        await _tap(tester, find.textContaining(texts.rangeTo));
        await _tap(tester, find.text(_earlyDay).last);
        await _tap(tester, find.text(_okLabel));

        expect(find.text(texts.rangeInverted), findsOneWidget);
        expect(
          _enabled(tester, find.widgetWithText(FilledButton, texts.generate)),
          isFalse,
        );
      });

      testWidgets('a conflict reloads the invoice and keeps the message', (
        tester,
      ) async {
        final fakes = await _pumpApp(
          tester,
          variant,
          invoices: [buildInvoice()],
        );
        await _openDetail(tester, customerOne.name);
        fakes.invoices.invoices = [buildInvoice(status: InvoiceStatus.sent)];
        fakes.invoices.writeFailure = ApiFailure.conflict;
        fakes.invoices.failureCode = ProblemCode.invoiceNotDraft;

        await _tap(tester, find.widgetWithText(FilledButton, texts.send));
        await _tap(
          tester,
          _inDialog(find.widgetWithText(FilledButton, texts.send)),
        );

        expect(find.text(texts.notDraft), findsOneWidget);
        expect(find.widgetWithText(FilledButton, texts.pay), findsOneWidget);
        expect(find.widgetWithText(FilledButton, texts.send), findsNothing);
      });

      testWidgets('sending a draft leaves only the pay action', (tester) async {
        final fakes = await _pumpApp(
          tester,
          variant,
          invoices: [buildInvoice()],
        );
        await _openDetail(tester, customerOne.name);

        await _tap(tester, find.widgetWithText(FilledButton, texts.send));
        await _tap(
          tester,
          _inDialog(find.widgetWithText(FilledButton, texts.send)),
        );

        expect(fakes.invoices.sentIds, ['invoice-1']);
        expect(find.widgetWithText(FilledButton, texts.pay), findsOneWidget);
        expect(find.widgetWithText(FilledButton, texts.send), findsNothing);
        expect(find.byTooltip(texts.editRowDiscount), findsNothing);
      });

      testWidgets('deleting a draft returns to the list', (tester) async {
        final fakes = await _pumpApp(
          tester,
          variant,
          invoices: [buildInvoice()],
        );
        await _openDetail(tester, customerOne.name);

        await _tap(
          tester,
          find.widgetWithText(OutlinedButton, texts.deleteDraft),
        );
        await _tap(
          tester,
          _inDialog(find.widgetWithText(FilledButton, texts.delete)),
        );

        expect(fakes.invoices.deleted, ['invoice-1']);
        expect(find.text(texts.empty), findsOneWidget);
      });

      testWidgets('a sent invoice only offers to be paid', (tester) async {
        final fakes = await _pumpApp(
          tester,
          variant,
          invoices: [buildInvoice(status: InvoiceStatus.sent)],
        );
        await _openDetail(tester, customerOne.name);

        expect(find.widgetWithText(Chip, texts.sent), findsOneWidget);
        expect(find.byType(OutlinedButton), findsNothing);
        expect(find.byType(FilledButton), findsOneWidget);
        expect(find.byTooltip(texts.editRowDiscount), findsNothing);
        expect(find.byTooltip(texts.removeRow), findsNothing);

        await _tap(tester, find.widgetWithText(FilledButton, texts.pay));
        await _tap(
          tester,
          _inDialog(find.widgetWithText(FilledButton, texts.pay)),
        );

        expect(fakes.invoices.paidIds, ['invoice-1']);
        expect(find.widgetWithText(Chip, texts.paid), findsOneWidget);
        expect(find.byType(FilledButton), findsNothing);
      });

      testWidgets('a paid invoice is read only', (tester) async {
        await _pumpApp(
          tester,
          variant,
          invoices: [buildInvoice(status: InvoiceStatus.paid)],
        );
        await _openDetail(tester, customerOne.name);

        expect(find.widgetWithText(Chip, texts.paid), findsOneWidget);
        expect(find.byType(FilledButton), findsNothing);
        expect(find.byType(OutlinedButton), findsNothing);
        expect(find.byTooltip(texts.editRowDiscount), findsNothing);
        expect(find.byTooltip(texts.removeRow), findsNothing);
      });

      testWidgets('a global discount and its reason are shown', (tester) async {
        await _pumpApp(
          tester,
          variant,
          invoices: [
            buildInvoice(
              status: InvoiceStatus.sent,
              discount: Discount.asPercentDiscount(
                basisPoints: _percentBasisPoints,
              ),
              discountMinor: firstRowAmountMinor,
              discountReason: _reason,
            ),
          ],
        );
        await _openDetail(tester, customerOne.name);

        expect(find.textContaining(_reason), findsOneWidget);
        expect(
          find.text(formatMoney(locale, invoiceMoney(firstRowAmountMinor))),
          findsNWidgets(2),
        );
      });

      testWidgets('a failing load shows the error with a retry', (
        tester,
      ) async {
        final fakes = await _pumpApp(
          tester,
          variant,
          invoices: [buildInvoice()],
        );
        await _tap(tester, find.widgetWithText(ChoiceChip, texts.draft));
        fakes.invoices.listFailure = ApiFailure.network;

        await _tap(tester, find.widgetWithText(ChoiceChip, texts.paid));

        expect(find.byType(FilledButton), findsOneWidget);
        expect(find.text(customerOne.name), findsNothing);
      });
    });
  }
}
