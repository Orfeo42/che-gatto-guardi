import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/ui/invoices/invoice_discount.dart';
import 'package:flutter_test/flutter_test.dart';

const _subtotalMinor = 5000;
const _currency = 'EUR';
const _percentBasisPoints = 1250;
const _fullBasisPoints = 10000;
const _amountInputMinor = 750;

DiscountError? _validate(
  DiscountKind kind,
  String value, [
  String reason = '',
]) => validateGlobalDiscount(
  kind: kind,
  value: value,
  reason: reason,
  subtotalMinor: _subtotalMinor,
);

void main() {
  group('validateGlobalDiscount', () {
    test('no discount and no reason is valid', () {
      expect(_validate(DiscountKind.none, ''), isNull);
    });

    test('a reason needs a discount', () {
      expect(
        _validate(DiscountKind.none, '', 'because'),
        DiscountError.reasonWithoutDiscount,
      );
      expect(
        _validate(DiscountKind.percent, '0', 'because'),
        DiscountError.reasonWithoutDiscount,
      );
      expect(
        _validate(DiscountKind.amount, '0,00', 'because'),
        DiscountError.reasonWithoutDiscount,
      );
    });

    test('a percent goes from 0 to 100 with two decimals', () {
      expect(_validate(DiscountKind.percent, '0'), isNull);
      expect(_validate(DiscountKind.percent, '12.5', 'loyal'), isNull);
      expect(_validate(DiscountKind.percent, '100'), isNull);
      expect(_validate(DiscountKind.percent, '100.00'), isNull);
      expect(
        _validate(DiscountKind.percent, '100.01'),
        DiscountError.percentOutOfRange,
      );
      expect(
        _validate(DiscountKind.percent, '101'),
        DiscountError.percentOutOfRange,
      );
      expect(
        _validate(DiscountKind.percent, '12.345'),
        DiscountError.invalidValue,
      );
      expect(_validate(DiscountKind.percent, '-1'), DiscountError.invalidValue);
      expect(_validate(DiscountKind.percent, ''), DiscountError.invalidValue);
    });

    test('an amount cannot exceed the subtotal', () {
      expect(_validate(DiscountKind.amount, '50.00'), isNull);
      expect(
        _validate(DiscountKind.amount, '50.01'),
        DiscountError.exceedsSubtotal,
      );
      expect(_validate(DiscountKind.amount, 'abc'), DiscountError.invalidValue);
    });
  });

  group('buildGlobalDiscountUpdate', () {
    InvoiceUpdateInput build(DiscountKind kind, String value, String reason) =>
        buildGlobalDiscountUpdate(
          kind: kind,
          value: value,
          reason: reason,
          currency: _currency,
        );

    test('a percent becomes basis points', () {
      final input = build(DiscountKind.percent, '12,5', ' loyal ');

      expect(
        (input.discount as PercentDiscount).basisPoints,
        _percentBasisPoints,
      );
      expect(input.discountReason, 'loyal');
    });

    test('a whole percent becomes basis points', () {
      final input = build(DiscountKind.percent, '100', '');

      expect((input.discount as PercentDiscount).basisPoints, _fullBasisPoints);
    });

    test('an amount becomes minor units in the invoice currency', () {
      final input = build(DiscountKind.amount, '7.50', 'promo');

      final amount = (input.discount as AmountDiscount).amount;
      expect(amount.amountMinor, _amountInputMinor);
      expect(amount.currency, _currency);
      expect(input.discountReason, 'promo');
    });

    test('no discount sends a zero percent and an empty reason', () {
      final input = build(DiscountKind.none, 'ignored', '');

      expect((input.discount as PercentDiscount).basisPoints, 0);
      expect(input.discountReason, '');
    });
  });
}
