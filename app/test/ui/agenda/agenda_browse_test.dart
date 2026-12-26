import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/l10n/app_localizations.dart';
import 'package:che_gatto_guardi/ui/agenda/agenda_screen.dart';
import 'package:che_gatto_guardi/ui/app.dart';
import 'package:che_gatto_guardi/ui/core/app_theme.dart';
import 'package:che_gatto_guardi/ui/core/calendar.dart';
import 'package:che_gatto_guardi/ui/core/layout.dart';
import 'package:che_gatto_guardi/ui/core/reload_on_return.dart';
import 'package:che_gatto_guardi/ui/shell/shell_view_model.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../fake_repositories.dart';
import '../../fake_user_repository.dart';

const _narrowPhone = Size(360, 844);
const _phone = Size(390, 844);
const _largeScale = 2.0;
const _desktop = Size(1280, 900);
const _locale = 'it';
const _pixelRatio = 1.0;
const _noonHour = 12;
const _pastDays = 3;
const _sameCustomerLabel = 'Rex, Luna (Mario Rossi)';

final _wednesday = DateTime(2026, 12, 23, _noonHour);

class _FailingPendingRepository extends FakeAppointmentRepository {
  bool failPending = true;

  @override
  Future<List<Appointment>> list({
    DateTime? from,
    DateTime? to,
    String? userId,
    AppointmentStatus? status,
    String? customerId,
  }) async {
    if (failPending && from == null) {
      throw const ApiException(ApiFailure.server);
    }
    return super.list(
      from: from,
      to: to,
      userId: userId,
      status: status,
      customerId: customerId,
    );
  }
}

DateTime _noonOf(DateTime day) =>
    dayStart(day).add(const Duration(hours: _noonHour));

void _useScreen(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = _pixelRatio;
  tester.platformDispatcher.localesTestValue = [const Locale(_locale)];
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
}

Future<FakeRepositories> _pumpApp(
  WidgetTester tester, {
  Size size = _phone,
  List<Appointment> appointments = const [],
}) async {
  _useScreen(tester, size);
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

Future<FakeRepositories> _pumpAgenda(
  WidgetTester tester, {
  required DateTime now,
  List<Appointment> appointments = const [],
  List<User> users = const [localUser, otherUser],
  Size size = _phone,
  DateTime Function()? clock,
  FakeAppointmentRepository? repository,
}) async {
  _useScreen(tester, size);
  final fakes = FakeRepositories();
  final source = repository ?? fakes.appointments;
  source.appointments = appointments;
  fakes.users.users = users;
  await tester.pumpWidget(
    MaterialApp(
      theme: buildLightTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: AgendaScreen(
        appointments: source,
        services: fakes.services,
        users: fakes.users,
        changes: const Stream<String>.empty(),
        edits: fakes.edits,
        dataChanges: fakes.dataChanges,
        now: clock ?? () => now,
        pageObserver: PageObserver(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return fakes;
}

Future<void> _resume(WidgetTester tester) async {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await tester.pumpAndSettle();
}

BoxDecoration? _badgeDecoration(WidgetTester tester, String day) {
  final container = tester.widget<Container>(
    find.ancestor(of: find.text(day), matching: find.byType(Container)).first,
  );
  return switch (container.decoration) {
    final BoxDecoration decoration => decoration,
    _ => null,
  };
}

void _useTextScale(WidgetTester tester, double scale) {
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Finder _cell(int day) => find.widgetWithText(InkWell, '$day');

Finder _dots(int day) => find.descendant(
  of: _cell(day),
  matching: find.byWidgetPredicate(
    (widget) => switch (widget) {
      Container(decoration: BoxDecoration(shape: BoxShape.circle)) => true,
      _ => false,
    },
  ),
);

BoxDecoration? _cellDecoration(WidgetTester tester, int day) {
  final container = tester.widget<Container>(
    find.descendant(of: _cell(day), matching: find.byType(Container)).first,
  );
  return switch (container.decoration) {
    final BoxDecoration decoration => decoration,
    _ => null,
  };
}

void _expectInside(WidgetTester tester, Finder inner, Finder outer) {
  final innerRect = tester.getRect(inner);
  final outerRect = tester.getRect(outer);
  expect(outerRect.expandToInclude(innerRect), outerRect);
}

void _expectOneLine(WidgetTester tester, String text) {
  final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
  expect(
    paragraph.size.width,
    greaterThanOrEqualTo(paragraph.getMaxIntrinsicWidth(double.infinity)),
  );
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _day(DateTime day, {required String count, bool isToday = false}) =>
    find.bySemanticsLabel(
      [
        DateFormat.MMMMEEEEd(_locale).format(day),
        if (isToday) 'Oggi',
        count,
      ].join(', '),
    );

void main() {
  final today = dayStart(DateTime.now());
  final past = _noonOf(addDays(today, -_pastDays));
  final future = _noonOf(addDays(today, 1));

  for (final size in [_phone, _desktop]) {
    group('list at width ${size.width}', () {
      testWidgets('the banner opens the past ones and goes back', (
        tester,
      ) async {
        await _pumpApp(
          tester,
          size: size,
          appointments: [
            buildAppointment(
              id: 'past',
              startAt: past,
              dogs: const [secondStop],
            ),
            buildAppointment(id: 'future', startAt: future),
          ],
        );
        await _tap(tester, find.text('Elenco'));

        await _tap(tester, find.text('1 passato da segnare'));

        expect(find.text('Luna (Mario Rossi)'), findsOneWidget);
        expect(find.text('Rex (Mario Rossi)'), findsNothing);

        await _tap(tester, find.text("Torna all'elenco"));

        expect(find.text('Rex (Mario Rossi)'), findsOneWidget);
        expect(find.text('1 passato da segnare'), findsOneWidget);
      });

      testWidgets('there is no banner without past ones', (tester) async {
        await _pumpApp(
          tester,
          size: size,
          appointments: [buildAppointment(startAt: future)],
        );

        await _tap(tester, find.text('Elenco'));

        expect(find.textContaining('da segnare'), findsNothing);
      });

      testWidgets('an active filter is visible and can be cleared', (
        tester,
      ) async {
        final fakes = await _pumpApp(
          tester,
          size: size,
          appointments: [buildAppointment(startAt: future)],
        );
        await _tap(tester, find.text('Elenco'));
        expect(find.text('Assegnatario'), findsNothing);

        await _tap(tester, find.text('Filtri'));
        await _tap(tester, find.text('Tutti gli assegnatari'));
        await _tap(tester, find.text(otherUserName).last);
        await _tap(tester, find.text('Chiudi'));

        expect(find.text('Filtri (1)'), findsOneWidget);
        expect(fakes.appointments.listCalls.last.userId, otherUserId);

        await _tap(tester, find.text('Filtri (1)'));
        await _tap(tester, find.text('Rimuovi filtri'));
        await _tap(tester, find.text('Chiudi'));

        expect(find.text('Filtri'), findsOneWidget);
        expect(fakes.appointments.listCalls.last.userId, isNull);
      });
    });
  }

  group('list', () {
    for (final several in [true, false]) {
      testWidgets('names the assignee when there are several: $several', (
        tester,
      ) async {
        await _pumpAgenda(
          tester,
          now: _wednesday,
          users: several ? [localUser, otherUser] : [localUser],
          appointments: [buildAppointment(startAt: _wednesday)],
        );

        await _tap(tester, find.text('Elenco'));

        expect(
          find.text(fakeUserName),
          several ? findsOneWidget : findsNothing,
        );
      });
    }

    testWidgets('counts every active filter on the button', (tester) async {
      await _pumpAgenda(tester, now: _wednesday);
      await _tap(tester, find.text('Elenco'));

      await _tap(tester, find.text('Filtri'));
      await _tap(tester, find.text('Tutti'));
      await _tap(tester, find.text('Completato').last);
      await _tap(tester, find.text('Tutti gli assegnatari'));
      await _tap(tester, find.text(otherUserName).last);
      expect(find.text('Fino al'), findsOneWidget);
      await _tap(tester, find.text('Chiudi'));

      expect(find.text('Filtri (2)'), findsOneWidget);
    });

    testWidgets('a failing counter keeps the list', (tester) async {
      await _pumpAgenda(
        tester,
        now: _wednesday,
        appointments: [buildAppointment(startAt: _wednesday)],
        repository: _FailingPendingRepository(),
      );

      await _tap(tester, find.text('Elenco'));

      expect(find.textContaining('· Walk'), findsOneWidget);
      expect(find.text('Impossibile controllare i passati'), findsOneWidget);
      expect(find.text('Riprova'), findsOneWidget);
    });

    testWidgets('a failing reload on a new day is reported', (tester) async {
      var now = _wednesday;
      final fakes = await _pumpAgenda(
        tester,
        now: _wednesday,
        clock: () => now,
      );
      await _tap(tester, find.text('Elenco'));
      now = DateTime(2026, 12, 24, _noonHour);
      fakes.appointments.listFailure = ApiFailure.network;

      await _resume(tester);

      expect(find.text('Impossibile raggiungere il server'), findsOneWidget);
    });

    testWidgets('retrying the past ones asks again', (tester) async {
      final repository = _FailingPendingRepository();
      await _pumpAgenda(
        tester,
        now: _wednesday,
        appointments: [buildAppointment(startAt: DateTime(2026, 12, 20))],
        repository: repository,
      );
      await _tap(tester, find.text('Elenco'));
      expect(find.byType(SnackBar), findsNothing);

      await _tap(tester, find.text('Riprova'));

      expect(find.text('Errore del server, riprova più tardi'), findsOneWidget);

      repository.failPending = false;
      await _tap(tester, find.text('Riprova'));

      expect(find.text('1 passato da segnare'), findsOneWidget);
    });

    testWidgets('only today is highlighted', (tester) async {
      await _pumpAgenda(
        tester,
        now: _wednesday,
        appointments: [
          buildAppointment(id: 'today', startAt: _wednesday),
          buildAppointment(id: 'next', startAt: DateTime(2026, 12, 24, 9)),
        ],
      );

      await _tap(tester, find.text('Elenco'));

      expect(_badgeDecoration(tester, '23'), isNotNull);
      expect(_badgeDecoration(tester, '24'), isNull);
    });

    testWidgets('the system back is not held in the normal views', (
      tester,
    ) async {
      await _pumpApp(tester);
      expect(await tester.binding.handlePopRoute(), isFalse);

      await _tap(tester, find.text('Elenco'));

      expect(await tester.binding.handlePopRoute(), isFalse);
    });

    testWidgets('the add button keeps today outside the month', (tester) async {
      await _pumpApp(tester);
      await _tap(tester, find.byTooltip('Successivo'));

      await _tap(tester, find.byType(FloatingActionButton));

      expect(find.text(DateFormat.yMd(_locale).format(today)), findsWidgets);
    });

    testWidgets('coming back on a new day reloads', (tester) async {
      var now = _wednesday;
      await _pumpAgenda(
        tester,
        now: _wednesday,
        clock: () => now,
        appointments: [buildAppointment(startAt: _wednesday)],
      );
      await _tap(tester, find.text('Elenco'));
      now = DateTime(2026, 12, 24, _noonHour);

      await _resume(tester);

      expect(find.text('Da oggi, 24 dic'), findsOneWidget);
      expect(find.text('1 passato da segnare'), findsOneWidget);
    });

    testWidgets('groups dogs by customer and names only other states', (
      tester,
    ) async {
      await _pumpApp(
        tester,
        appointments: [
          buildAppointment(
            startAt: future,
            status: AppointmentStatus.cancelled,
            dogs: const [secondStop, firstStop],
          ),
        ],
      );

      await _tap(tester, find.text('Elenco'));

      expect(find.text(_sameCustomerLabel), findsOneWidget);
      expect(find.text('Annullato'), findsOneWidget);
    });

    testWidgets('names the month when it changes and marks today', (
      tester,
    ) async {
      await _pumpAgenda(
        tester,
        now: _wednesday,
        appointments: [
          buildAppointment(id: 'today', startAt: _wednesday),
          buildAppointment(id: 'january', startAt: DateTime(2027, 1, 4)),
        ],
      );

      await _tap(tester, find.text('Elenco'));

      expect(find.text('Da oggi, 23 dic'), findsOneWidget);
      expect(find.text('gennaio 2027'), findsOneWidget);
      expect(find.text('dicembre 2026'), findsNothing);
      expect(
        find.bySemanticsLabel('Oggi, mercoledì 23 dicembre'),
        findsOneWidget,
      );
    });

    testWidgets('the start date can be moved back and reset to today', (
      tester,
    ) async {
      await _pumpAgenda(
        tester,
        now: _wednesday,
        appointments: [buildAppointment(startAt: DateTime(2026, 12, 15))],
      );
      await _tap(tester, find.text('Elenco'));
      expect(find.text('Nessun appuntamento'), findsOneWidget);

      await _tap(tester, find.text('Da oggi, 23 dic'));
      await _tap(tester, find.text('15'));
      await _tap(tester, find.text('OK'));

      expect(find.text('Dal 15/12/2026'), findsOneWidget);
      expect(find.textContaining('· Walk'), findsOneWidget);

      await _tap(tester, find.text('Oggi'));

      expect(find.text('Da oggi, 23 dic'), findsOneWidget);
    });

    testWidgets('a start past the end drops the end and its count', (
      tester,
    ) async {
      await _pumpAgenda(
        tester,
        now: _wednesday,
        appointments: [buildAppointment(startAt: DateTime(2026, 12, 29, 9))],
      );
      await _tap(tester, find.text('Elenco'));
      await _tap(tester, find.text('Filtri'));
      await _tap(tester, find.text('Fino al'));
      await _tap(tester, find.text('24'));
      await _tap(tester, find.text('OK'));
      await _tap(tester, find.text('Chiudi'));
      expect(find.text('Nessun appuntamento'), findsOneWidget);
      expect(find.text('Filtri (1)'), findsOneWidget);

      await _tap(tester, find.text('Da oggi, 23 dic'));
      await _tap(tester, find.text('28'));
      await _tap(tester, find.text('OK'));

      expect(find.textContaining('· Walk'), findsOneWidget);
      expect(find.text('Filtri'), findsOneWidget);
    });

    testWidgets('the end cannot be picked before the start', (tester) async {
      await _pumpAgenda(tester, now: _wednesday);
      await _tap(tester, find.text('Elenco'));
      await _tap(tester, find.text('Da oggi, 23 dic'));
      await _tap(tester, find.text('28'));
      await _tap(tester, find.text('OK'));
      await _tap(tester, find.text('Filtri'));

      await _tap(tester, find.text('Fino al'));

      final picker = tester.widget<DatePickerDialog>(
        find.byType(DatePickerDialog),
      );
      expect(picker.firstDate, DateTime(2026, 12, 28));
      expect(picker.initialDate, DateTime(2026, 12, 28));
    });

    testWidgets('the end picker opens after the day passed the end', (
      tester,
    ) async {
      var now = _wednesday;
      await _pumpAgenda(tester, now: _wednesday, clock: () => now);
      await _tap(tester, find.text('Elenco'));
      await _tap(tester, find.text('Filtri'));
      await _tap(tester, find.text('Fino al'));
      await _tap(tester, find.text('OK'));
      now = DateTime(2026, 12, 24, _noonHour);

      await _tap(tester, find.text('Fino al: 23/12/2026'));

      final picker = tester.widget<DatePickerDialog>(
        find.byType(DatePickerDialog),
      );
      expect(picker.initialDate, dayStart(now));
      expect(picker.firstDate, dayStart(now));
    });

    testWidgets('a multi-day appointment shows its dates', (tester) async {
      await _pumpAgenda(
        tester,
        now: _wednesday,
        appointments: [
          buildAppointment(
            startAt: _wednesday,
            length: const Duration(days: _pastDays),
          ),
        ],
      );

      await _tap(tester, find.text('Elenco'));

      expect(find.textContaining('23 dic 12:00–26 dic 12:00'), findsOneWidget);
    });

    testWidgets('tapping an entry opens the appointment', (tester) async {
      await _pumpApp(tester, appointments: [buildAppointment(startAt: future)]);
      await _tap(tester, find.text('Elenco'));

      await _tap(tester, find.textContaining('· Walk'));

      expect(find.text('Apri percorso'), findsOneWidget);
    });
  });

  group('view selector', () {
    for (final locale in ['it', 'en']) {
      for (final scale in [1.0, 1.1, 2.0]) {
        testWidgets('stays on one line in $locale at $scale', (tester) async {
          _useTextScale(tester, scale);
          await _pumpApp(tester, size: _narrowPhone);
          tester.platformDispatcher.localesTestValue = [Locale(locale)];
          await tester.pumpAndSettle();

          final labels = locale == 'it'
              ? ['Giorno', 'Settimana', 'Mese', 'Elenco']
              : ['Day', 'Week', 'Month', 'List'];
          for (final label in labels) {
            _expectOneLine(tester, label);
          }
        });
      }
    }
  });

  group('large text', () {
    for (final size in [_narrowPhone, _phone]) {
      testWidgets('keeps the list day readable at ${size.width}', (
        tester,
      ) async {
        _useTextScale(tester, _largeScale);
        final fakes = await _pumpAgenda(tester, size: size, now: _wednesday);
        fakes.appointments.appointments = [
          buildAppointment(startAt: _wednesday),
        ];

        await _tap(tester, find.text('Elenco'));

        _expectOneLine(tester, '23');
        _expectInside(
          tester,
          find.text('23'),
          find.ancestor(of: find.text('23'), matching: find.byType(Container)),
        );
      });

      testWidgets('keeps the month readable at ${size.width}', (tester) async {
        _useTextScale(tester, _largeScale);
        final fakes = await _pumpAgenda(tester, size: size, now: _wednesday);
        fakes.appointments.appointments = [
          buildAppointment(
            startAt: _wednesday,
            status: AppointmentStatus.noShow,
          ),
        ];

        await _tap(tester, find.text('Mese'));

        _expectInside(tester, find.text('23'), _cell(23));
        _expectInside(tester, _dots(23), _cell(23));
        _expectOneLine(tester, 'dom');
        expect(
          tester.getRect(find.text('dom')).width,
          lessThanOrEqualTo((size.width - pagePadding * 2) / daysPerWeek),
        );
        _expectOneLine(tester, 'dicembre 2026');
        await tester.ensureVisible(find.text('Non presentato'));
        _expectOneLine(tester, 'Non presentato');
        expect(
          tester.getSize(find.text('Walk')).width,
          greaterThan(tester.getSize(find.text('Walk')).height),
        );
      });
    }
  });

  group('pending view', () {
    Future<void> openPending(WidgetTester tester) async {
      await _pumpApp(
        tester,
        appointments: [
          buildAppointment(id: 'past', startAt: past),
          buildAppointment(
            id: 'older',
            startAt: _noonOf(addDays(today, -_pastDays * 2)),
            dogs: const [secondStop],
          ),
        ],
      );
      await _tap(tester, find.text('Elenco'));
      await _tap(tester, find.text('2 passati da segnare'));
    }

    testWidgets('says where it is and has no forward arrow', (tester) async {
      await openPending(tester);

      expect(find.text('Passati da segnare'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right), findsNothing);
    });

    testWidgets('the system back returns to the list', (tester) async {
      await openPending(tester);

      final handled = await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(handled, isTrue);
      expect(find.text('2 passati da segnare'), findsOneWidget);
    });

    testWidgets('groups each one under its day', (tester) async {
      await openPending(tester);
      final older = addDays(today, -_pastDays * 2);
      final newer = addDays(today, -_pastDays);

      double top(Finder finder) => tester.getTopLeft(finder).dy;
      final olderTop = top(find.text('${older.day}'));
      final newerTop = top(find.text('${newer.day}'));

      expect(olderTop, lessThan(top(find.text('Luna (Mario Rossi)'))));
      expect(top(find.text('Luna (Mario Rossi)')), lessThan(newerTop));
      expect(newerTop, lessThan(top(find.text('Rex (Mario Rossi)'))));
    });
  });

  group('month', () {
    testWidgets('marks each day of a multi-day appointment', (tester) async {
      await _pumpAgenda(
        tester,
        now: _wednesday,
        appointments: [
          buildAppointment(
            startAt: _wednesday,
            length: const Duration(days: 1),
          ),
        ],
      );

      await _tap(tester, find.text('Mese'));

      expect(
        _day(_wednesday, count: '1 appuntamento', isToday: true),
        findsOneWidget,
      );
      expect(
        _day(DateTime(2026, 12, 24), count: '1 appuntamento'),
        findsOneWidget,
      );
      expect(
        _day(DateTime(2026, 12, 25), count: 'nessun appuntamento'),
        findsOneWidget,
      );
      expect(find.textContaining('24 dic'), findsWidgets);
    });

    testWidgets('reaches another month and comes back to today', (
      tester,
    ) async {
      await _pumpAgenda(
        tester,
        now: _wednesday,
        appointments: [buildAppointment(startAt: DateTime(2027, 2, 10, 9))],
      );
      await _tap(tester, find.text('Mese'));
      expect(find.text('dicembre 2026'), findsOneWidget);

      await _tap(tester, find.byTooltip('Successivo'));
      await _tap(tester, find.byTooltip('Successivo'));
      await _tap(tester, _day(DateTime(2027, 2, 10), count: '1 appuntamento'));

      expect(find.text('Walk'), findsOneWidget);

      await _tap(tester, find.text('Oggi'));

      expect(find.text('dicembre 2026'), findsOneWidget);
      expect(find.text('Mer 23 dic'), findsOneWidget);
    });

    testWidgets('an empty day creates an appointment on that date', (
      tester,
    ) async {
      final chosen = DateTime(today.year, today.month + 1, 2);
      await _pumpApp(tester);
      await _tap(tester, find.text('Mese'));
      await _tap(tester, find.byTooltip('Successivo'));
      await _tap(tester, _day(chosen, count: 'nessun appuntamento'));
      expect(find.text('Nessun appuntamento'), findsOneWidget);

      await _tap(tester, find.text('Crea qui'));

      expect(find.text('Nuovo appuntamento'), findsOneWidget);
      expect(find.text(DateFormat.yMd(_locale).format(chosen)), findsWidgets);
    });

    for (final (count, dots) in [(0, 0), (1, 1), (4, 3)]) {
      testWidgets('$count appointments draw $dots dots', (tester) async {
        await _pumpAgenda(
          tester,
          now: _wednesday,
          appointments: [
            for (var index = 0; index < count; index++)
              buildAppointment(id: '$index', startAt: _wednesday),
          ],
        );

        await _tap(tester, find.text('Mese'));

        expect(_dots(23), findsNWidgets(dots));
      });
    }

    testWidgets('the days sit under their weekday', (tester) async {
      await _pumpAgenda(tester, now: _wednesday);

      await _tap(tester, find.text('Mese'));

      double center(String text) => tester.getCenter(find.text(text)).dx;
      expect(center('1'), moreOrLessEquals(center('mar')));
      expect(center('7'), moreOrLessEquals(center('lun')));
      expect(center('27'), moreOrLessEquals(center('dom')));
    });

    testWidgets('highlights today and the chosen day', (tester) async {
      await _pumpAgenda(tester, now: _wednesday);
      await _tap(tester, find.text('Mese'));

      await _tap(tester, _cell(15));

      expect(_cellDecoration(tester, 15)?.color, isNotNull);
      expect(_cellDecoration(tester, 15)?.border, isNull);
      expect(_cellDecoration(tester, 23)?.color, isNull);
      expect(_cellDecoration(tester, 23)?.border, isNotNull);
    });

    testWidgets('a busy day has no create button', (tester) async {
      await _pumpAgenda(
        tester,
        now: _wednesday,
        appointments: [
          buildAppointment(startAt: _wednesday, status: AppointmentStatus.done),
        ],
      );

      await _tap(tester, find.text('Mese'));

      expect(find.text('Crea qui'), findsNothing);
      expect(find.text('Completato'), findsOneWidget);
    });

    testWidgets('a day with only cancelled ones can be filled', (tester) async {
      await _pumpAgenda(
        tester,
        now: _wednesday,
        appointments: [
          buildAppointment(
            startAt: _wednesday,
            status: AppointmentStatus.cancelled,
          ),
        ],
      );

      await _tap(tester, find.text('Mese'));

      expect(_dots(23), findsNothing);
      expect(
        _day(_wednesday, count: 'nessun appuntamento', isToday: true),
        findsOneWidget,
      );
      expect(find.text('Annullato'), findsOneWidget);
      expect(find.text('Crea qui'), findsOneWidget);
      expect(find.text('Nessun appuntamento'), findsNothing);
    });

    testWidgets('the add button uses the chosen day', (tester) async {
      final chosen = DateTime(today.year, today.month + 1, 2);
      await _pumpApp(tester);
      await _tap(tester, find.text('Mese'));
      await _tap(tester, find.byTooltip('Successivo'));
      await _tap(tester, _cell(chosen.day));

      await _tap(tester, find.byType(FloatingActionButton));

      expect(find.text(DateFormat.yMd(_locale).format(chosen)), findsWidgets);
    });

    testWidgets('tapping an appointment opens it', (tester) async {
      await _pumpApp(
        tester,
        appointments: [buildAppointment(startAt: _noonOf(today))],
      );
      await _tap(tester, find.text('Mese'));

      await _tap(tester, find.text('Walk'));

      expect(find.text('Apri percorso'), findsOneWidget);
    });

    testWidgets('shows an active assignee filter', (tester) async {
      await _pumpAgenda(tester, now: _wednesday);
      await _tap(tester, find.text('Mese'));

      await _tap(tester, find.byTooltip('Filtri'));
      expect(find.text('Stato'), findsNothing);
      await _tap(tester, find.text('Tutti gli assegnatari'));
      await _tap(tester, find.text(otherUserName).last);
      await _tap(tester, find.text('Chiudi'));

      expect(find.byTooltip('Filtri (1)'), findsOneWidget);
      expect(
        find.descendant(of: find.byType(Badge), matching: find.text('1')),
        findsOneWidget,
      );
    });

    testWidgets('a failing month shows the error and retries', (tester) async {
      final fakes = await _pumpAgenda(tester, now: _wednesday);
      fakes.appointments.listFailure = ApiFailure.network;
      await _tap(tester, find.text('Mese'));
      expect(find.text('Impossibile raggiungere il server'), findsOneWidget);

      fakes.appointments.listFailure = null;
      await _tap(tester, find.text('Riprova'));

      expect(find.text('Crea qui'), findsOneWidget);
    });
  });
}
