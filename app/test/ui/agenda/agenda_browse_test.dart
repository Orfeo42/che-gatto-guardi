import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/l10n/app_localizations.dart';
import 'package:che_gatto_guardi/ui/agenda/agenda_screen.dart';
import 'package:che_gatto_guardi/ui/app.dart';
import 'package:che_gatto_guardi/ui/core/calendar.dart';
import 'package:che_gatto_guardi/ui/shell/shell_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../fake_repositories.dart';
import '../../fake_user_repository.dart';

const _phone = Size(390, 844);
const _desktop = Size(1280, 900);
const _locale = 'it';
const _pixelRatio = 1.0;
const _noonHour = 12;
const _pastDays = 3;
const _sameCustomerLabel = 'Rex, Luna (Mario Rossi)';

final _wednesday = DateTime(2026, 12, 23, _noonHour);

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
}) async {
  _useScreen(tester, _phone);
  final fakes = FakeRepositories();
  fakes.appointments.appointments = appointments;
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: AgendaScreen(
        appointments: fakes.appointments,
        services: fakes.services,
        users: fakes.users,
        changes: const Stream<String>.empty(),
        now: () => now,
      ),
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
