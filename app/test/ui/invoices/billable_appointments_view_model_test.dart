import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/data/session_edits.dart';
import 'package:che_gatto_guardi/ui/core/load_status.dart';
import 'package:che_gatto_guardi/ui/invoices/billable_appointments_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_repositories.dart';
import '../../fake_session_browser.dart';

const _firstId = 'appointment-1';
const _secondId = 'appointment-2';
const _thirdId = 'appointment-3';

final _november = buildBillableAppointment();
final _december = buildBillableAppointment(
  id: _secondId,
  serviceDate: '2026-12-05',
  amountMinor: secondRowAmountMinor,
);
final _laterDecember = buildBillableAppointment(
  id: _thirdId,
  serviceDate: '2026-12-09',
  amountMinor: secondRowAmountMinor,
);

void main() {
  late FakeInvoiceRepository invoices;
  late FakeCustomerRepository customers;
  late BillableAppointmentsViewModel viewModel;

  setUp(() {
    invoices = FakeInvoiceRepository();
    customers = FakeCustomerRepository();
    invoices.appointmentsToBill = [_november, _december];
    viewModel = BillableAppointmentsViewModel(
      customerId,
      invoices,
      customers,
      edits: SessionEdits(null),
    );
  });

  Future<void> refuse() async {
    invoices.writeFailure = ApiFailure.conflict;
    invoices.failureCode = ProblemCode.appointmentNotBillable;
    await viewModel.create();
  }

  test('every appointment is selected at the start', () async {
    await viewModel.load();

    expect(viewModel.customerName, customerOne.name);
    expect(viewModel.selectedCount, 2);
    expect(
      viewModel.selectedTotal,
      invoiceMoney(firstRowAmountMinor + secondRowAmountMinor),
    );
    expect(viewModel.canCreate, isTrue);
    expect(invoices.billableRequests, [customerId]);
  });

  test('the appointments are grouped by month', () async {
    invoices.appointmentsToBill = [_november, _december, _laterDecember];

    await viewModel.load();

    expect(viewModel.months.map((month) => month.month), [
      DateTime(2026, 11),
      DateTime(2026, 12),
    ]);
    expect(viewModel.months.last.appointments, [_december, _laterDecember]);
  });

  test('leaving one out changes the count and the total', () async {
    await viewModel.load();

    viewModel.setSelected(_firstId, selected: false);

    expect(viewModel.selectedCount, 1);
    expect(viewModel.selectedTotal, invoiceMoney(secondRowAmountMinor));

    viewModel.setSelected(_firstId, selected: true);
    expect(viewModel.selectedCount, 2);
  });

  test('nothing can be created with nothing selected', () async {
    await viewModel.load();
    viewModel.setSelected(_firstId, selected: false);
    viewModel.setSelected(_secondId, selected: false);

    final invoice = await viewModel.create();

    expect(invoice, isNull);
    expect(viewModel.canCreate, isFalse);
    expect(viewModel.selectedTotal, invoiceMoney(0));
    expect(invoices.generated, isEmpty);
  });

  test('the shown total is sent with the selection', () async {
    await viewModel.load();
    viewModel.setSelected(_firstId, selected: false);

    await viewModel.create();

    expect(
      invoices.generated.single.expectedTotal,
      invoiceMoney(secondRowAmountMinor),
    );
  });

  test('a changed total reloads and keeps the ones left out', () async {
    invoices.appointmentsToBill = [_november, _december, _laterDecember];
    await viewModel.load();
    viewModel.setSelected(_firstId, selected: false);
    invoices.writeFailure = ApiFailure.conflict;
    invoices.failureCode = ProblemCode.invoiceTotalChanged;

    expect(await viewModel.create(), isNull);

    expect(viewModel.error?.code, ProblemCode.invoiceTotalChanged);
    expect(invoices.billableRequests, hasLength(2));
    expect(viewModel.isSelected(_firstId), isFalse);
    expect(viewModel.selectedCount, 2);
  });

  test('changing the selection clears the creation error', () async {
    await viewModel.load();
    invoices.writeFailure = ApiFailure.network;
    await viewModel.create();

    viewModel.setSelected(_firstId, selected: false);

    expect(viewModel.error, isNull);
  });

  test('refreshes at the same time ask the server once', () async {
    await viewModel.load();

    await Future.wait([viewModel.refresh(), viewModel.refresh()]);

    expect(invoices.billableRequests, hasLength(2));
  });

  test('a failed refresh keeps the list and the selection', () async {
    await viewModel.load();
    viewModel.setSelected(_firstId, selected: false);
    invoices.failure = ApiFailure.network;

    await viewModel.refresh();

    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.reloadFailure, ApiFailure.network);
    expect(viewModel.appointments, hasLength(2));
    expect(viewModel.selectedCount, 1);
  });

  test('there is no total across different currencies', () async {
    invoices.appointmentsToBill = [
      _november,
      buildBillableAppointment(id: _secondId, currency: 'CHF'),
    ];

    await viewModel.load();

    expect(viewModel.selectedTotal, isNull);
    expect(viewModel.canCreate, isFalse);
    expect(await viewModel.create(), isNull);
    expect(invoices.generated, isEmpty);
  });

  test('create sends only the selected appointments', () async {
    await viewModel.load();
    viewModel.setSelected(_firstId, selected: false);

    final invoice = await viewModel.create();

    expect(invoice, isNotNull);
    expect(invoices.generated.single.customerId, customerId);
    expect(invoices.generated.single.appointmentIds, [_secondId]);
  });

  test('a second tap while saving creates nothing', () async {
    invoices.generateGate = Completer<void>();
    await viewModel.load();

    final first = viewModel.create();
    expect(viewModel.saving, isTrue);
    expect(viewModel.canCreate, isFalse);
    final second = await viewModel.create();
    viewModel.setSelected(_firstId, selected: false);
    invoices.generateGate!.complete();

    expect(second, isNull);
    expect(await first, isNotNull);
    expect(invoices.generated, hasLength(1));
    expect(viewModel.selectedCount, 2);
    expect(viewModel.canCreate, isFalse);
  });

  test('a refused appointment reloads and keeps the ones left out', () async {
    invoices.appointmentsToBill = [_november, _december, _laterDecember];
    await viewModel.load();
    viewModel.setSelected(_firstId, selected: false);
    invoices.appointmentsToBill = [_november, _laterDecember];

    await refuse();

    expect(viewModel.error?.code, ProblemCode.appointmentNotBillable);
    expect(viewModel.appointments, [_november, _laterDecember]);
    expect(viewModel.isSelected(_firstId), isFalse);
    expect(viewModel.selectedCount, 1);
    expect(viewModel.saving, isFalse);
    expect(viewModel.canCreate, isTrue);
  });

  test('a failed reload after a refusal can be retried', () async {
    await viewModel.load();
    viewModel.setSelected(_firstId, selected: false);
    invoices.writeFailure = ApiFailure.conflict;
    invoices.failureCode = ProblemCode.appointmentNotBillable;
    invoices.generateGate = Completer<void>();

    final creation = viewModel.create();
    invoices.failure = ApiFailure.network;
    invoices.generateGate!.complete();
    await creation;
    expect(viewModel.status, LoadStatus.error);
    expect(viewModel.canCreate, isFalse);

    invoices.failure = null;
    await viewModel.load();

    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.isSelected(_firstId), isFalse);
  });

  test('a network failure on create keeps the list for a retry', () async {
    await viewModel.load();
    invoices.writeFailure = ApiFailure.network;

    expect(await viewModel.create(), isNull);
    expect(viewModel.error?.failure, ApiFailure.network);
    expect(viewModel.canCreate, isTrue);
    expect(invoices.billableRequests, hasLength(2));

    invoices.writeFailure = null;
    expect(await viewModel.create(), isNotNull);
    expect(viewModel.error, isNull);
  });

  test('a network failure on load can be retried', () async {
    invoices.failure = ApiFailure.network;
    await viewModel.load();
    expect(viewModel.status, LoadStatus.error);
    expect(viewModel.failure, ApiFailure.network);
    expect(viewModel.canCreate, isFalse);

    invoices.failure = null;
    await viewModel.load();

    expect(viewModel.status, LoadStatus.loaded);
    expect(viewModel.selectedCount, 2);
  });

  group('across a login', () {
    late FakeSessionBrowser browser;
    late SessionEdits edits;

    setUp(() {
      browser = FakeSessionBrowser();
      edits = SessionEdits(browser);
    });

    void reload([String fragment = '#/invoices/new/$customerId']) {
      browser.fragment = fragment;
      edits = SessionEdits(browser)..takeStored();
    }

    Future<BillableAppointmentsViewModel> open() async {
      final viewModel = BillableAppointmentsViewModel(
        customerId,
        invoices,
        customers,
        edits: edits,
      );
      await viewModel.load();
      return viewModel;
    }

    test('an unticked appointment is still unticked', () async {
      final before = await open();
      before.setSelected(_firstId, selected: false);
      edits.save();
      before.dispose();
      reload();

      final after = await open();

      expect(after.isSelected(_firstId), isFalse);
      expect(after.selectedCount, 1);
      expect(browser.storage, isEmpty);
      after.dispose();
    });

    for (final appointmentFirst in [true, false]) {
      final order = appointmentFirst ? 'after' : 'before';
      test(
        'the selection made $order an open appointment is dropped',
        () async {
          Map<String, Object?> draft() => {'start': 540};
          void openAppointment() =>
              edits.register('appointment:new', draft, address: '/agenda/new');
          if (appointmentFirst) {
            openAppointment();
          }
          final before = await open();
          before.setSelected(_firstId, selected: false);
          if (!appointmentFirst) {
            openAppointment();
          }

          expect(edits.save(), '/agenda/new');
          before.dispose();
          reload('#/agenda/new');

          expect(edits.take('appointment:new'), draft());
          final after = await open();
          expect(after.selectedCount, 2);
          after.dispose();
        },
      );
    }

    test('the login does not return to the selection', () async {
      final viewModel = await open();
      viewModel.setSelected(_firstId, selected: false);

      expect(edits.save(), isNull);
      viewModel.dispose();
    });

    test('nothing is stored with every appointment ticked', () async {
      final viewModel = await open();

      edits.save();

      expect(browser.storage, isEmpty);
      viewModel.dispose();
    });

    test('nothing is stored after the invoice was created', () async {
      final viewModel = await open();
      viewModel.setSelected(_firstId, selected: false);
      expect(await viewModel.create(), isNotNull);

      edits.save();

      expect(browser.storage, isEmpty);
      viewModel.dispose();
    });

    test(
      'the selection is stored while the invoice is being created',
      () async {
        invoices.generateGate = Completer<void>();
        final before = await open();
        before.setSelected(_firstId, selected: false);
        final creation = before.create();

        edits.save();
        invoices.generateGate!.complete();
        await creation;
        before.dispose();
        reload();
        final after = await open();

        expect(after.isSelected(_firstId), isFalse);
        after.dispose();
      },
    );

    test('stored values of another shape are dropped', () async {
      edits.register(
        'new-invoice:$customerId',
        () => {
          'excluded': [_firstId, 1],
        },
        address: '/invoices/new/$customerId',
      );
      edits.save();
      reload();

      final viewModel = await open();

      expect(viewModel.selectedCount, 2);
      viewModel.dispose();
    });
  });
}
