import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/ui/invoices/invoice_generate_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_repositories.dart';

const _failureCode = ProblemCode.nothingToBill;

void main() {
  late FakeInvoiceRepository invoices;
  late InvoiceGenerateViewModel viewModel;

  setUp(() {
    invoices = FakeInvoiceRepository();
    viewModel = InvoiceGenerateViewModel(
      invoices,
      today: DateTime(2026, 12, 20),
    );
  });

  test('the period defaults to the previous month', () {
    expect(viewModel.mode, PeriodMode.month);
    expect(viewModel.periodFrom, DateTime(2026, 11));
    expect(viewModel.periodTo, DateTime(2026, 11, 30));
  });

  test('january defaults to december of the previous year', () {
    final january = InvoiceGenerateViewModel(
      invoices,
      today: DateTime(2027, 1, 15),
    );

    expect(january.periodFrom, DateTime(2026, 12));
    expect(january.periodTo, DateTime(2026, 12, 31));
  });

  test('month navigation moves the period across a year end', () {
    viewModel.previousMonth();
    expect(viewModel.periodFrom, DateTime(2026, 10));
    expect(viewModel.periodTo, DateTime(2026, 10, 31));

    viewModel.nextMonth();
    viewModel.nextMonth();
    viewModel.nextMonth();
    expect(viewModel.periodFrom, DateTime(2027));
    expect(viewModel.periodTo, DateTime(2027, 1, 31));
  });

  test('a custom range overrides the month', () {
    viewModel.setMode(PeriodMode.range);
    viewModel.setRangeFrom(DateTime(2026, 11, 5, 14));
    viewModel.setRangeTo(DateTime(2026, 12, 3));

    expect(viewModel.periodFrom, DateTime(2026, 11, 5));
    expect(viewModel.periodTo, DateTime(2026, 12, 3));
  });

  test('generation needs a customer and a non inverted period', () {
    expect(viewModel.canGenerate, isFalse);

    viewModel.setCustomer(customerOne);
    expect(viewModel.canGenerate, isTrue);

    viewModel.setMode(PeriodMode.range);
    viewModel.setRangeFrom(DateTime(2026, 12, 10));
    viewModel.setRangeTo(DateTime(2026, 12, 9));
    expect(viewModel.canGenerate, isFalse);
  });

  test('an inverted custom range is reported', () {
    expect(viewModel.periodInverted, isFalse);

    viewModel.setMode(PeriodMode.range);
    viewModel.setRangeFrom(DateTime(2026, 12, 10));
    viewModel.setRangeTo(DateTime(2026, 12, 9));
    expect(viewModel.periodInverted, isTrue);

    viewModel.setRangeTo(DateTime(2026, 12, 10));
    expect(viewModel.periodInverted, isFalse);
  });

  test('generate sends the customer and the month dates', () async {
    viewModel.setCustomer(customerOne);

    final invoice = await viewModel.generate();

    expect(invoice, isNotNull);
    expect(invoices.generated.single.customerId, customerId);
    expect(invoices.generated.single.periodFrom, '2026-11-01');
    expect(invoices.generated.single.periodTo, '2026-11-30');
    expect(viewModel.error, isNull);
    expect(viewModel.generating, isFalse);
  });

  test('generate sends a custom range', () async {
    viewModel.setCustomer(customerOne);
    viewModel.setMode(PeriodMode.range);
    viewModel.setRangeFrom(DateTime(2026, 11, 5));
    viewModel.setRangeTo(DateTime(2026, 12, 3));

    await viewModel.generate();

    expect(invoices.generated.single.periodFrom, '2026-11-05');
    expect(invoices.generated.single.periodTo, '2026-12-03');
  });

  for (final failure in [
    ApiFailure.invalid,
    ApiFailure.conflict,
    ApiFailure.network,
    ApiFailure.server,
  ]) {
    test('a $failure failure is kept with its code', () async {
      invoices.failure = failure;
      invoices.failureCode = _failureCode;
      viewModel.setCustomer(customerOne);

      final invoice = await viewModel.generate();

      expect(invoice, isNull);
      expect(viewModel.error?.failure, failure);
      expect(viewModel.error?.code, _failureCode);
      expect(viewModel.generating, isFalse);
      expect(viewModel.canGenerate, isTrue);
    });
  }

  test('a new attempt clears the previous error', () async {
    invoices.failure = ApiFailure.invalid;
    viewModel.setCustomer(customerOne);
    await viewModel.generate();
    invoices.failure = null;

    await viewModel.generate();

    expect(viewModel.error, isNull);
  });
}
