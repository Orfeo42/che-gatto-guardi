import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/ui/app.dart';
import 'package:che_gatto_guardi/ui/core/amount_field.dart';
import 'package:che_gatto_guardi/ui/core/calendar.dart';
import 'package:che_gatto_guardi/ui/core/limits.dart';
import 'package:che_gatto_guardi/ui/core/money.dart';
import 'package:che_gatto_guardi/ui/shell/shell_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../fake_repositories.dart';
import '../../fake_settings_repository.dart';
import '../../fake_user_repository.dart';

const phoneSize = Size(390, 1600);
const desktopSize = Size(1280, 1600);
const pixelRatio = 1.0;
const _noonHour = 12;
const _pastDays = 3;
const _dogLabel = 'Rex (Mario Rossi)';
const _secondDogLabel = 'Luna (Mario Rossi)';
const _secondStopOrder = 2;
const _thirdStopOrder = 3;
const _typedPrice = '6';
const _singleLineMaxHeight = 24.0;
const _discountText = '1';
const _tooHighDiscountText = '20';
const _discountMinor = 100;
const _groomingService = Service(
  id: 'service-3',
  name: 'Grooming',
  pricing: ServicePricing.unit,
  billingStepMinutes: defaultBillingStepMinutes,
  defaultPrice: Money(amountMinor: walkDefaultPriceMinor, currency: 'EUR'),
);
const _noonRange = '12:00–13:00';
const _pickedDay = 15;
const _otherPickedDay = 16;
const _walkByDay = Service(
  id: serviceId,
  name: 'Walk',
  pricing: ServicePricing.daily,
  billingStepMinutes: defaultBillingStepMinutes,
  defaultPrice: Money(amountMinor: walkDefaultPriceMinor, currency: 'EUR'),
);

class _Texts {
  const _Texts({
    required this.locale,
    required this.day,
    required this.week,
    required this.list,
    required this.next,
    required this.previous,
    required this.noAppointments,
    required this.scheduled,
    required this.done,
    required this.markDone,
    required this.markNoShow,
    required this.reopen,
    required this.cancelAppointment,
    required this.startHint,
    required this.invoiced,
    required this.edit,
    required this.editTitle,
    required this.newTitle,
    required this.save,
    required this.required,
    required this.noServices,
    required this.openRoute,
    required this.dogs,
    required this.add,
    required this.newAddress,
    required this.dogsSearch,
    required this.confirmDogs,
    required this.alreadyAdded,
    required this.startDate,
    required this.endDate,
    required this.boarding,
    required this.listLine,
    required this.customLine,
    required this.defaultLine,
    required this.lookupHelper,
    required this.savedHelper,
    required this.hourUnit,
    required this.dayUnit,
    required this.appointmentUnit,
    required this.priceLabel,
    required this.discountLabel,
    required this.dogSource,
    required this.serviceSource,
    required this.instead,
    required this.insteadDaily,
    required this.chooseService,
    required this.totalPending,
    required this.totalLoading,
    required this.tooHigh,
    required this.price,
    required this.savedPrice,
    required this.savedDiscount,
    required this.savedInstead,
    required this.endBeforeStart,
    required this.amountError,
    required this.plainCalculations,
    required this.total,
    required this.discountedTotal,
  });

  final String locale;
  final String day;
  final String week;
  final String list;
  final String next;
  final String previous;
  final String noAppointments;
  final String scheduled;
  final String done;
  final String markDone;
  final String markNoShow;
  final String reopen;
  final String cancelAppointment;
  final String startHint;
  final String invoiced;
  final String edit;
  final String editTitle;
  final String newTitle;
  final String save;
  final String required;
  final String noServices;
  final String openRoute;
  final String dogs;
  final String add;
  final String newAddress;
  final String dogsSearch;
  final List<String> confirmDogs;
  final String alreadyAdded;
  final String startDate;
  final String endDate;
  final String boarding;
  final String listLine;
  final String customLine;
  final String defaultLine;
  final String lookupHelper;
  final String savedHelper;
  final String hourUnit;
  final String dayUnit;
  final String appointmentUnit;
  final String priceLabel;
  final String discountLabel;
  final String dogSource;
  final String serviceSource;
  final String instead;
  final String insteadDaily;
  final String chooseService;
  final String totalPending;
  final String totalLoading;
  final String tooHigh;
  final String price;
  final String savedPrice;
  final String savedDiscount;
  final String savedInstead;
  final String endBeforeStart;
  final String amountError;
  final Map<ServicePricing, String> plainCalculations;
  final String total;
  final String discountedTotal;
}

const _english = _Texts(
  locale: 'en',
  day: 'Day',
  week: 'Week',
  list: 'List',
  next: 'Next',
  previous: 'Previous',
  noAppointments: 'No appointments',
  scheduled: 'Scheduled',
  done: 'Done',
  markDone: 'Mark as done',
  markNoShow: 'Mark as no-show',
  reopen: 'Reopen',
  cancelAppointment: 'Cancel appointment',
  startHint: 'Available once the appointment has started',
  invoiced: 'The appointment is already on an invoice: it cannot be reopened',
  edit: 'Edit',
  editTitle: 'Edit appointment',
  newTitle: 'New appointment',
  save: 'Save',
  required: 'Required',
  noServices: 'No services yet: create one in the Services tab first',
  openRoute: 'Open route',
  dogs: 'Dogs',
  add: 'Add',
  newAddress: 'New address',
  dogsSearch: 'Search dogs or customers',
  confirmDogs: ['Add 1 dog', 'Add 2 dogs'],
  alreadyAdded: 'Already added',
  startDate: 'Start date',
  endDate: 'End date',
  boarding: 'Boarding',
  listLine: 'Price: €12.50 / day · Dog price',
  customLine: 'Price: €20.00 / hour · Fixed price',
  defaultLine: 'Price: €5.00 / hour · Service price',
  lookupHelper: "Empty: the dog's price or the service default is used",
  savedHelper: 'Saved price · Dog price',
  hourUnit: '$testCurrency / hour',
  dayUnit: '$testCurrency / day',
  appointmentUnit: '$testCurrency / appointment',
  priceLabel: 'Price',
  discountLabel: 'Discount',
  dogSource: 'Dog price',
  serviceSource: 'Service price',
  instead: 'Instead of €5.00 / hour',
  insteadDaily: 'Instead of €5.00 / day',
  chooseService: 'Choose a service first',
  totalPending: 'The total appears when start and end are set',
  totalLoading: 'Calculating the total…',
  tooHigh: 'The discount is larger than the amount it applies to',
  price: '5.00',
  savedPrice: '20.00',
  savedDiscount: '3.00',
  savedInstead: 'Instead of €12.50 / hour',
  endBeforeStart: 'End must be after start',
  amountError: 'Enter an amount like 12.50',
  plainCalculations: {
    ServicePricing.unit: '2 × €5.00',
    ServicePricing.hourly: '2 h × €5.00',
    ServicePricing.daily: '2 d × €5.00',
  },
  total: 'Total €10.00',
  discountedTotal: 'Total €9.00',
);

const _italian = _Texts(
  locale: 'it',
  day: 'Giorno',
  week: 'Settimana',
  list: 'Elenco',
  next: 'Successivo',
  previous: 'Precedente',
  noAppointments: 'Nessun appuntamento',
  scheduled: 'Programmato',
  done: 'Completato',
  markDone: 'Segna come completato',
  markNoShow: 'Segna come non presentato',
  reopen: 'Riapri',
  cancelAppointment: 'Annulla appuntamento',
  startHint: "Disponibile dopo l'inizio dell'appuntamento",
  invoiced: "L'appuntamento è già in una fattura: non può essere riaperto",
  edit: 'Modifica',
  editTitle: 'Modifica appuntamento',
  newTitle: 'Nuovo appuntamento',
  save: 'Salva',
  required: 'Obbligatorio',
  noServices: 'Nessun servizio: crea prima un servizio nella sezione Servizi',
  openRoute: 'Apri percorso',
  dogs: 'Cani',
  add: 'Aggiungi',
  newAddress: 'Nuovo indirizzo',
  dogsSearch: 'Cerca un cane o un cliente',
  confirmDogs: ['Aggiungi 1 cane', 'Aggiungi 2 cani'],
  alreadyAdded: 'Già aggiunto',
  startDate: 'Data inizio',
  endDate: 'Data fine',
  boarding: 'Boarding',
  listLine: 'Prezzo: 12,50\u00a0€ / giorno · Prezzo del cane',
  customLine: 'Prezzo: 20,00\u00a0€ / ora · Prezzo fisso',
  defaultLine: 'Prezzo: 5,00\u00a0€ / ora · Prezzo del servizio',
  lookupHelper:
      'Vuoto: si usa il prezzo del cane o quello predefinito del servizio',
  savedHelper: 'Prezzo salvato · Prezzo del cane',
  hourUnit: '$testCurrency / ora',
  dayUnit: '$testCurrency / giorno',
  appointmentUnit: '$testCurrency / appuntamento',
  priceLabel: 'Prezzo',
  discountLabel: 'Sconto',
  dogSource: 'Prezzo del cane',
  serviceSource: 'Prezzo del servizio',
  instead: 'Al posto di 5,00\u00a0€ / ora',
  insteadDaily: 'Al posto di 5,00\u00a0€ / giorno',
  chooseService: 'Scegli prima un servizio',
  totalPending: 'Il totale compare quando inizio e fine sono impostati',
  totalLoading: 'Calcolo del totale…',
  tooHigh: "Lo sconto supera l'importo a cui si applica",
  price: '5,00',
  savedPrice: '20,00',
  savedDiscount: '3,00',
  savedInstead: 'Al posto di 12,50\u00a0€ / ora',
  endBeforeStart: "La fine deve essere dopo l'inizio",
  amountError: 'Inserisci un importo come 12,50',
  plainCalculations: {
    ServicePricing.unit: '2 × 5,00\u00a0€',
    ServicePricing.hourly: '2 h × 5,00\u00a0€',
    ServicePricing.daily: '2 gg × 5,00\u00a0€',
  },
  total: 'Totale 10,00\u00a0€',
  discountedTotal: 'Totale 9,00\u00a0€',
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

DateTime _noonOf(DateTime day) =>
    dayStart(day).add(const Duration(hours: _noonHour));

Future<FakeRepositories> _pumpApp(
  WidgetTester tester,
  _Variant variant, {
  List<Appointment> appointments = const [],
}) async {
  tester.view.physicalSize = variant.size;
  tester.view.devicePixelRatio = pixelRatio;
  tester.platformDispatcher.localesTestValue = [Locale(variant.texts.locale)];
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  final fakes = FakeRepositories();
  fakes.appointments.appointments = appointments;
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
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _amountField(String label) => find.widgetWithText(AmountField, label);

InputDecoration _decoration(WidgetTester tester, Finder field) => tester
    .widget<TextField>(
      find.descendant(of: field, matching: find.byType(TextField)),
    )
    .decoration!;

double _opacityOf(WidgetTester tester, String text) => tester
    .widget<Opacity>(
      find.ancestor(of: find.text(text), matching: find.byType(Opacity)).first,
    )
    .opacity;

Future<void> _pickDogs(
  WidgetTester tester,
  _Texts texts,
  List<String> names,
) async {
  for (final name in names) {
    await _tap(tester, find.widgetWithText(ListTile, name));
  }
  await _tap(tester, find.text(texts.confirmDogs[names.length - 1]));
}

Future<FakeRepositories> _openEditor(
  WidgetTester tester,
  _Variant variant, {
  required List<AppointmentDog> dogs,
  ServicePricing pricing = ServicePricing.hourly,
  PriceSource source = PriceSource.list,
  ServicePricing? appliedPricing,
  List<Service>? services,
  ApiFailure? previewFailure,
  Completer<void>? gate,
  Duration length = const Duration(hours: 1),
}) async {
  final fakes = await _pumpApp(
    tester,
    variant,
    appointments: [
      buildAppointment(
        startAt: _noonOf(dayStart(DateTime.now())),
        length: length,
        dogs: dogs,
      ),
    ],
  );
  fakes.appointments.previewPricing = pricing;
  fakes.appointments.previewSource = source;
  fakes.appointments.previewAppliedPricing = appliedPricing ?? pricing;
  fakes.appointments.previewAppliedSource = source;
  fakes.appointments.previewFailure = previewFailure;
  if (gate != null) {
    fakes.appointments.previewGates.add(gate);
  }
  fakes.services.services = services ?? fakes.services.services;
  await _tap(tester, find.textContaining('· Walk'));
  await _tap(tester, find.byTooltip(variant.texts.edit));
  return fakes;
}

Future<void> _type(WidgetTester tester, Finder field, String text) async {
  await tester.enterText(
    find.descendant(of: field, matching: find.byType(TextFormField)),
    text,
  );
  await tester.pump(previewDebounce);
  await tester.pumpAndSettle();
}

void main() {
  final today = dayStart(DateTime.now());
  final yesterday = addDays(today, -1);
  final tomorrow = addDays(today, 1);

  for (final variant in _variants) {
    final texts = variant.texts;
    group(variant.name, () {
      testWidgets('day view shows the appointments of the day', (tester) async {
        await _pumpApp(
          tester,
          variant,
          appointments: [
            buildAppointment(
              startAt: _noonOf(today),
              dogs: const [secondStop, firstStop],
            ),
            buildAppointment(id: 'other-day', startAt: _noonOf(tomorrow)),
          ],
        );

        expect(find.text('$_noonRange · Walk'), findsOneWidget);
        expect(find.text(_dogLabel), findsOneWidget);
        expect(find.text(_secondDogLabel), findsOneWidget);
        expect(
          tester.getTopLeft(find.text(_dogLabel)).dy,
          lessThan(tester.getTopLeft(find.text(_secondDogLabel)).dy),
        );
        expect(find.text(fakeUserName), findsWidgets);
        expect(find.text(texts.scheduled), findsOneWidget);
        expect(find.text(texts.day), findsOneWidget);
        expect(find.byType(FloatingActionButton), findsOneWidget);
      });

      testWidgets('day view navigation moves to another day', (tester) async {
        await _pumpApp(
          tester,
          variant,
          appointments: [buildAppointment(startAt: _noonOf(tomorrow))],
        );
        expect(find.text(texts.noAppointments), findsOneWidget);

        await _tap(tester, find.byTooltip(texts.next));

        expect(find.text('$_noonRange · Walk'), findsOneWidget);

        await _tap(tester, find.byTooltip(texts.previous));

        expect(find.text(texts.noAppointments), findsOneWidget);
      });

      testWidgets('week view shows the range and the appointments', (
        tester,
      ) async {
        await _pumpApp(
          tester,
          variant,
          appointments: [buildAppointment(startAt: _noonOf(today))],
        );

        await _tap(tester, find.text(texts.week));

        final first = weekStart(today);
        final format = DateFormat.yMd(texts.locale);
        expect(
          find.text(
            '${format.format(first)}–${format.format(addDays(first, daysPerWeek - 1))}',
          ),
          findsOneWidget,
        );
        expect(find.text('$_noonRange · Walk'), findsOneWidget);
      });

      testWidgets('list view shows the appointments from today', (
        tester,
      ) async {
        await _pumpApp(
          tester,
          variant,
          appointments: [
            buildAppointment(
              id: 'ended',
              startAt: _noonOf(addDays(today, -_pastDays)),
              dogs: const [secondStop],
            ),
            buildAppointment(
              id: 'upcoming',
              startAt: _noonOf(addDays(today, _pastDays)),
            ),
          ],
        );

        await _tap(tester, find.text(texts.list));

        expect(find.text(_dogLabel), findsOneWidget);
        expect(find.text(_secondDogLabel), findsNothing);
        expect(find.text(texts.scheduled), findsNothing);
      });

      testWidgets('an empty agenda says so', (tester) async {
        await _pumpApp(tester, variant);

        expect(find.text(texts.noAppointments), findsOneWidget);
      });

      testWidgets('a failing load shows the error with a retry', (
        tester,
      ) async {
        final fakes = await _pumpApp(tester, variant);
        fakes.appointments.listFailure = ApiFailure.network;

        await _tap(tester, find.text(texts.week));

        expect(find.byType(FilledButton), findsOneWidget);
        expect(find.text(texts.noAppointments), findsNothing);
      });

      testWidgets('detail before the start disables done and no-show', (
        tester,
      ) async {
        await _pumpApp(
          tester,
          variant,
          appointments: [buildAppointment(startAt: _noonOf(tomorrow))],
        );
        await _tap(tester, find.byTooltip(texts.next));

        await _tap(tester, find.text('$_noonRange · Walk'));

        expect(find.text(texts.openRoute), findsOneWidget);
        expect(find.text(_dogLabel), findsOneWidget);
        expect(find.textContaining('Via Roma 1'), findsOneWidget);
        expect(find.text(texts.startHint), findsOneWidget);
        expect(
          tester
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, texts.markDone),
              )
              .onPressed,
          isNull,
        );
        expect(
          tester
              .widget<OutlinedButton>(
                find.widgetWithText(OutlinedButton, texts.markNoShow),
              )
              .onPressed,
          isNull,
        );
        expect(find.text(texts.cancelAppointment), findsOneWidget);
        expect(find.text(texts.reopen), findsNothing);
        expect(find.byTooltip(texts.edit), findsOneWidget);
      });

      testWidgets('detail after the start marks the appointment done', (
        tester,
      ) async {
        final fakes = await _pumpApp(
          tester,
          variant,
          appointments: [buildAppointment(startAt: _noonOf(yesterday))],
        );
        await _tap(tester, find.byTooltip(texts.previous));
        await _tap(tester, find.text('$_noonRange · Walk'));
        expect(find.text(texts.startHint), findsNothing);

        await _tap(tester, find.text(texts.markDone));

        expect(fakes.appointments.doneIds, ['appointment-1']);
        expect(find.text(texts.done), findsOneWidget);
        expect(find.text(texts.reopen), findsOneWidget);
        expect(find.text(texts.markDone), findsNothing);
        expect(find.byTooltip(texts.edit), findsNothing);
      });

      testWidgets(
        'a done appointment offers reopen and reports an invoiced one',
        (tester) async {
          final fakes = await _pumpApp(
            tester,
            variant,
            appointments: [
              buildAppointment(
                startAt: _noonOf(today),
                status: AppointmentStatus.done,
              ),
            ],
          );
          await _tap(tester, find.text('$_noonRange · Walk'));
          expect(find.text(texts.reopen), findsOneWidget);
          fakes.appointments.failure = ApiFailure.conflict;
          fakes.appointments.failureCode = ProblemCode.appointmentInvoiced;

          await _tap(tester, find.text(texts.reopen));

          expect(find.text(texts.invoiced), findsOneWidget);
          expect(find.text(texts.done), findsOneWidget);
        },
      );

      testWidgets('cancelling asks for confirmation', (tester) async {
        final fakes = await _pumpApp(
          tester,
          variant,
          appointments: [buildAppointment(startAt: _noonOf(today))],
        );
        await _tap(tester, find.text('$_noonRange · Walk'));

        await _tap(tester, find.text(texts.cancelAppointment));
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(fakes.appointments.cancelled, isEmpty);

        await _tap(
          tester,
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text(texts.cancelAppointment),
          ),
        );

        expect(fakes.appointments.cancelled, ['appointment-1']);
      });

      testWidgets('the editor is filled from the appointment and saves it', (
        tester,
      ) async {
        final fakes = await _pumpApp(
          tester,
          variant,
          appointments: [
            buildAppointment(
              startAt: _noonOf(today),
              dogs: const [firstStop, secondStop],
            ),
          ],
        );
        await _tap(tester, find.text('$_noonRange · Walk'));

        await _tap(tester, find.byTooltip(texts.edit));

        expect(find.text(texts.editTitle), findsOneWidget);
        expect(find.text(_dogLabel), findsOneWidget);
        expect(find.text(_secondDogLabel), findsOneWidget);
        expect(find.text(texts.savedPrice), findsOneWidget);
        expect(find.text(texts.savedDiscount), findsOneWidget);

        await _tap(tester, find.text(texts.save));

        final input = fakes.appointments.updated.single;
        expect(fakes.appointments.updatedIds, ['appointment-1']);
        expect(input.dogs[0].addressId, defaultAddress.id);
        expect(input.dogs[1].addressId, otherAddress.id);
        expect(input.dogs[0].newAddress, isNull);
        expect(input.dogs[1].stopOrder, _secondStopOrder);
        expect(
          input.dogs[1].priceOverride?.amountMinor,
          secondStop.price.amountMinor,
        );
        expect(
          input.dogs[1].discount?.amountMinor,
          secondStop.discount.amountMinor,
        );
        expect(find.text(texts.editTitle), findsNothing);
        expect(find.text(texts.openRoute), findsOneWidget);
      });

      testWidgets('detail shows each saved price with unit and source', (
        tester,
      ) async {
        await _pumpApp(
          tester,
          variant,
          appointments: [
            buildAppointment(
              startAt: _noonOf(today),
              dogs: [
                firstStop.copyWith(pricing: ServicePricing.daily),
                secondStop,
                firstStop.copyWith(
                  dogId: 'dog-3',
                  dogName: 'Fido',
                  stopOrder: _thirdStopOrder,
                  price: walkService.defaultPrice,
                  priceSource: PriceSource.default2,
                ),
              ],
            ),
          ],
        );

        await _tap(tester, find.text('$_noonRange · Walk'));

        expect(find.text(texts.listLine), findsOneWidget);
        expect(find.text(texts.customLine), findsOneWidget);
        expect(find.text(texts.defaultLine), findsOneWidget);
      });

      testWidgets('the editor explains an empty custom price', (tester) async {
        await _openEditor(
          tester,
          variant,
          dogs: [
            firstStop.copyWith(pricing: ServicePricing.daily),
            secondStop,
          ],
          pricing: ServicePricing.daily,
        );
        final firstPrice = _amountField(texts.priceLabel).first;

        expect(find.text(texts.savedHelper), findsOneWidget);
        expect(find.text(texts.insteadDaily), findsOneWidget);
        expect(find.text(texts.lookupHelper), findsNothing);
        expect(find.text(texts.savedPrice), findsOneWidget);
        expect(_decoration(tester, firstPrice).hintText, texts.price);
        expect(_decoration(tester, firstPrice).suffixText, texts.dayUnit);

        await _tap(tester, find.text('Walk').last);
        await _tap(tester, find.text(texts.boarding).last);

        expect(find.text(texts.savedPrice), findsNothing);
        expect(find.text(texts.savedHelper), findsNothing);
        expect(find.text(texts.dogSource), findsNWidgets(2));

        await _tap(tester, find.text(texts.boarding).last);
        await _tap(tester, find.text('Walk').last);

        expect(find.text(texts.savedPrice), findsOneWidget);
        expect(find.text(texts.savedHelper), findsOneWidget);
      });

      testWidgets('a typed custom price says what it refers to', (
        tester,
      ) async {
        final fakes = await _openEditor(
          tester,
          variant,
          dogs: [secondStop.copyWith(pricing: ServicePricing.daily)],
          pricing: ServicePricing.daily,
          source: PriceSource.default2,
        );
        fakes.services.services = [walkService, _groomingService];
        final price = _amountField(texts.priceLabel);

        expect(find.text(texts.dayUnit), findsOneWidget);
        expect(
          tester.getSize(find.text(texts.dayUnit)).height,
          lessThanOrEqualTo(_singleLineMaxHeight),
        );
        expect(find.text(texts.insteadDaily), findsOneWidget);

        await _type(tester, price, '');

        expect(find.text(texts.dayUnit), findsOneWidget);
        expect(find.text(texts.serviceSource), findsOneWidget);
        expect(_decoration(tester, price).hintText, texts.price);

        await _type(tester, price, _typedPrice);

        expect(find.text(texts.insteadDaily), findsOneWidget);
        expect(find.text(texts.dayUnit), findsOneWidget);
      });

      testWidgets('a new dog shows the unit of the selected service', (
        tester,
      ) async {
        final fakes = await _pumpApp(tester, variant);
        await _tap(tester, find.byType(FloatingActionButton));
        await _tap(tester, find.text(texts.add));
        await _pickDogs(tester, texts, ['Rex']);
        final price = _amountField(texts.priceLabel);

        expect(find.text(texts.chooseService), findsOneWidget);
        expect(_decoration(tester, price).hintText, isNull);
        expect(_decoration(tester, price).suffixText, isNull);
        expect(fakes.appointments.previewed, isEmpty);

        await _tap(tester, find.byType(DropdownButtonFormField<String>).first);
        await _tap(tester, find.text('Walk').last);

        expect(find.text(texts.hourUnit), findsOneWidget);
        expect(find.text(texts.serviceSource), findsOneWidget);
        expect(find.text(texts.totalPending), findsOneWidget);
        expect(_decoration(tester, price).hintText, texts.price);

        await _type(tester, price, _typedPrice);

        expect(find.text(texts.instead), findsOneWidget);
        expect(find.text(texts.hourUnit), findsOneWidget);
      });

      testWidgets('the editor labels the amounts with the served currency', (
        tester,
      ) async {
        await _openEditor(tester, variant, dogs: const [firstStop]);
        final discount = _amountField(texts.discountLabel);

        expect(_decoration(tester, discount).suffixText, testCurrency);
        expect(find.textContaining('($testCurrency)'), findsNothing);
        expect(find.textContaining('(EUR)'), findsNothing);
      });

      for (final pricing in ServicePricing.values) {
        testWidgets('the total is shown for the ${pricing.name} pricing', (
          tester,
        ) async {
          await _openEditor(
            tester,
            variant,
            dogs: const [firstStop],
            pricing: pricing,
          );

          expect(find.text(texts.plainCalculations[pricing]!), findsOneWidget);
          expect(find.text(texts.total), findsOneWidget);

          await _type(tester, _amountField(texts.discountLabel), _discountText);

          final discount = formatMoney(
            texts.locale,
            const Money(amountMinor: _discountMinor, currency: testCurrency),
          );
          expect(
            find.text('${texts.plainCalculations[pricing]!} − $discount'),
            findsOneWidget,
          );
          expect(find.text(texts.discountedTotal), findsOneWidget);
        });
      }

      testWidgets('a discount larger than the amount is reported in red', (
        tester,
      ) async {
        await _openEditor(tester, variant, dogs: const [firstStop]);

        await _type(
          tester,
          _amountField(texts.discountLabel),
          _tooHighDiscountText,
        );

        final message = tester.widget<Text>(find.text(texts.tooHigh));
        expect(
          message.style?.color,
          Theme.of(tester.element(find.text(texts.tooHigh))).colorScheme.error,
        );
        expect(find.text(texts.total), findsNothing);
      });

      testWidgets('the old total is dimmed while waiting for an answer', (
        tester,
      ) async {
        final fakes = await _openEditor(
          tester,
          variant,
          dogs: [
            firstStop.copyWith(
              discount: const Money(
                amountMinor: _discountMinor,
                currency: 'EUR',
              ),
            ),
          ],
        );
        final gate = Completer<void>();
        fakes.appointments.previewGates.add(gate);
        final size = tester.getSize(find.byType(Card));
        expect(_opacityOf(tester, texts.discountedTotal), 1);

        await _type(tester, _amountField(texts.discountLabel), '');

        expect(_opacityOf(tester, texts.discountedTotal), staleOpacity);
        expect(tester.getSize(find.byType(Card)), size);

        gate.complete();
        await tester.pumpAndSettle();

        expect(find.text(texts.discountedTotal), findsNothing);
        expect(_opacityOf(tester, texts.total), 1);
      });

      testWidgets('a waiting new dog shows that the total is coming', (
        tester,
      ) async {
        final fakes = await _openEditor(
          tester,
          variant,
          dogs: const [firstStop],
        );
        final gate = Completer<void>();
        fakes.appointments.previewGates.add(gate);

        await _tap(tester, find.text(texts.add));
        await _pickDogs(tester, texts, ['Luna']);

        expect(find.text(texts.totalLoading), findsOneWidget);

        gate.complete();
        await tester.pumpAndSettle();

        expect(find.text(texts.totalLoading), findsNothing);
        expect(find.text(texts.total), findsNWidgets(2));
      });

      testWidgets('a failed preview keeps the saved price and saves', (
        tester,
      ) async {
        final fakes = await _openEditor(
          tester,
          variant,
          dogs: const [firstStop],
          previewFailure: ApiFailure.server,
        );
        final price = _amountField(texts.priceLabel);

        expect(find.text(texts.savedHelper), findsOneWidget);
        expect(find.text(texts.lookupHelper), findsNothing);
        expect(
          _decoration(tester, price).hintText,
          formatAmountInput(texts.locale, firstStopPriceMinor),
        );
        expect(_decoration(tester, price).suffixText, texts.hourUnit);
        expect(find.text(texts.total), findsNothing);
        expect(find.byType(SnackBar), findsNothing);

        await _tap(tester, find.text(texts.save));

        expect(fakes.appointments.updated, hasLength(1));
      });

      testWidgets('a failed preview shows no price for an added dog', (
        tester,
      ) async {
        await _openEditor(
          tester,
          variant,
          dogs: const [firstStop],
          previewFailure: ApiFailure.server,
        );

        await _tap(tester, find.text(texts.add));
        await _pickDogs(tester, texts, ['Luna']);
        final added = _amountField(texts.priceLabel).last;

        expect(find.text(texts.lookupHelper), findsOneWidget);
        expect(_decoration(tester, added).hintText, isNull);
        expect(_decoration(tester, added).suffixText, texts.hourUnit);
      });

      testWidgets('the saved price stays while waiting for an answer', (
        tester,
      ) async {
        final fakes = await _openEditor(
          tester,
          variant,
          dogs: const [firstStop],
          gate: Completer<void>(),
        );
        final price = _amountField(texts.priceLabel);
        final saved = formatAmountInput(texts.locale, firstStopPriceMinor);
        void expectSaved() {
          expect(find.text(texts.savedHelper), findsOneWidget);
          expect(find.text(texts.lookupHelper), findsNothing);
          expect(_decoration(tester, price).hintText, saved);
        }

        expectSaved();

        fakes.appointments.previewGates.add(Completer<void>());
        await _tap(tester, find.text(texts.startDate));
        final otherDay = today.day == _pickedDay ? _otherPickedDay : _pickedDay;
        await _tap(tester, find.text('$otherDay').last);
        await _tap(tester, find.text('OK'));

        expect(find.text(texts.totalLoading), findsOneWidget);
        expectSaved();
      });

      testWidgets('a typed price without an answer names the saved one', (
        tester,
      ) async {
        await _openEditor(
          tester,
          variant,
          dogs: const [firstStop],
          previewFailure: ApiFailure.server,
        );

        await _type(tester, _amountField(texts.priceLabel), _typedPrice);

        expect(find.textContaining(texts.savedInstead), findsOneWidget);
      });

      testWidgets('a custom price keeps its unit and names the other one', (
        tester,
      ) async {
        await _openEditor(
          tester,
          variant,
          dogs: const [secondStop],
          pricing: ServicePricing.daily,
          appliedPricing: ServicePricing.hourly,
          services: const [_walkByDay, boardingService],
        );
        final price = _amountField(texts.priceLabel);

        expect(_decoration(tester, price).suffixText, texts.hourUnit);
        expect(find.text(texts.insteadDaily), findsOneWidget);
        expect(
          find.text(
            '${texts.plainCalculations[ServicePricing.hourly]!} − '
            '${formatMoney(texts.locale, secondStop.discount)}',
          ),
          findsNothing,
        );
        expect(find.textContaining('2 h × '), findsOneWidget);
      });

      testWidgets('without an answer the unit follows the custom price', (
        tester,
      ) async {
        await _openEditor(
          tester,
          variant,
          dogs: const [secondStop],
          services: const [_walkByDay, boardingService],
          previewFailure: ApiFailure.server,
        );
        final price = _amountField(texts.priceLabel);
        expect(_decoration(tester, price).suffixText, texts.hourUnit);

        await _type(tester, price, '');
        expect(_decoration(tester, price).suffixText, texts.dayUnit);

        await _type(tester, price, _typedPrice);
        expect(_decoration(tester, price).suffixText, texts.hourUnit);
      });

      for (final invalid in ['abc', '1.234,50']) {
        for (final isPrice in [true, false]) {
          testWidgets(
            'the invalid ${isPrice ? 'price' : 'discount'} "$invalid" '
            'hides only its total',
            (tester) async {
              await _openEditor(
                tester,
                variant,
                dogs: [
                  firstStop,
                  secondStop.copyWith(discount: noDiscount),
                ],
              );
              final block = find.byKey(const ValueKey('total-$dogId'));
              final height = tester.getSize(block).height;
              expect(find.text(texts.total), findsNWidgets(2));

              await _type(
                tester,
                _amountField(isPrice ? texts.priceLabel : texts.discountLabel)
                    .first,
                invalid,
              );

              expect(find.text(texts.amountError), findsOneWidget);
              expect(find.text(texts.total), findsOneWidget);
              expect(
                find.descendant(of: block, matching: find.text(texts.total)),
                findsNothing,
              );
              expect(tester.getSize(block).height, height);
            },
          );
        }
      }

      testWidgets('an end that is not after the start is explained', (
        tester,
      ) async {
        await _openEditor(
          tester,
          variant,
          dogs: const [firstStop],
          length: Duration.zero,
        );

        expect(find.text(texts.endBeforeStart), findsOneWidget);
        expect(find.text(texts.totalPending), findsNothing);
      });

      testWidgets('price and discount stack only on a narrow screen', (
        tester,
      ) async {
        await _openEditor(tester, variant, dogs: const [firstStop]);

        final price = tester.getTopLeft(_amountField(texts.priceLabel));
        final discount = tester.getTopLeft(_amountField(texts.discountLabel));

        if (variant.size == phoneSize) {
          expect(discount.dy, greaterThan(price.dy));
        } else {
          expect(discount.dy, price.dy);
        }
      });

      testWidgets('a new appointment requires the times', (tester) async {
        final fakes = await _pumpApp(tester, variant);

        await _tap(tester, find.byType(FloatingActionButton));
        expect(find.text(texts.newTitle), findsOneWidget);
        await _tap(tester, find.text(texts.save));

        expect(find.text(texts.required), findsWidgets);
        expect(fakes.appointments.created, isEmpty);
      });

      testWidgets('the editor shows start and end date fields', (tester) async {
        await _pumpApp(tester, variant);

        await _tap(tester, find.byType(FloatingActionButton));

        expect(find.text(texts.startDate), findsOneWidget);
        expect(find.text(texts.endDate), findsOneWidget);
      });

      testWidgets('the editor without services shows a hint and cannot save', (
        tester,
      ) async {
        final fakes = await _pumpApp(tester, variant);
        fakes.services.services = [];

        await _tap(tester, find.byType(FloatingActionButton));

        expect(find.text(texts.noServices), findsOneWidget);
        expect(
          tester
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, texts.save),
              )
              .onPressed,
          isNull,
        );
      });

      testWidgets('a dog is added through the picker without duplicates', (
        tester,
      ) async {
        await _pumpApp(tester, variant);
        await _tap(tester, find.byType(FloatingActionButton));

        await _tap(tester, find.text(texts.add));
        expect(find.text(texts.dogsSearch), findsOneWidget);
        await _pickDogs(tester, texts, ['Rex']);

        expect(find.text(_dogLabel), findsOneWidget);
        expect(find.textContaining('Via Roma 1'), findsOneWidget);

        await _tap(tester, find.text(texts.add));
        expect(find.text(texts.alreadyAdded), findsOneWidget);
        await _pickDogs(tester, texts, ['Luna']);

        expect(find.text(_secondDogLabel), findsOneWidget);
        expect(find.text(_dogLabel), findsOneWidget);
      });

      testWidgets('several dogs are added with one confirmation', (
        tester,
      ) async {
        await _pumpApp(tester, variant);
        await _tap(tester, find.byType(FloatingActionButton));
        await _tap(tester, find.text(texts.add));

        await _pickDogs(tester, texts, ['Rex', 'Luna']);

        expect(find.text(_dogLabel), findsOneWidget);
        expect(find.text(_secondDogLabel), findsOneWidget);
      });

      testWidgets('leaving the picker with the system back adds no dog', (
        tester,
      ) async {
        await _pumpApp(tester, variant);
        await _tap(tester, find.byType(FloatingActionButton));
        await _tap(tester, find.text(texts.add));
        await _tap(tester, find.text('Rex'));

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();

        expect(find.text(texts.newTitle), findsOneWidget);
        expect(find.text(_dogLabel), findsNothing);
      });

      testWidgets('the address selector offers the new address entry', (
        tester,
      ) async {
        await _pumpApp(tester, variant);
        await _tap(tester, find.byType(FloatingActionButton));
        await _tap(tester, find.text(texts.add));
        await _pickDogs(tester, texts, ['Rex']);

        await _tap(tester, find.textContaining('Via Roma 1'));

        expect(find.text('Office: Via Po 2, Torino'), findsOneWidget);
        expect(find.text(texts.newAddress), findsOneWidget);
      });
    });
  }
}
