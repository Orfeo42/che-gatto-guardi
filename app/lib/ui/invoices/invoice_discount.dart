import 'package:cgg_api/generated/exports.dart';

import '../core/money.dart';

enum DiscountKind { none, percent, amount }

enum DiscountError {
  invalidValue,
  percentOutOfRange,
  exceedsSubtotal,
  reasonWithoutDiscount,
}

DiscountError? validateGlobalDiscount({
  required DiscountKind kind,
  required String value,
  required String reason,
  required int subtotalMinor,
}) {
  final hasReason = reason.trim().isNotEmpty;
  if (kind == DiscountKind.none) {
    return hasReason ? DiscountError.reasonWithoutDiscount : null;
  }
  final parsed = parseAmountMinor(value);
  if (parsed == null) {
    return DiscountError.invalidValue;
  }
  if (kind == DiscountKind.percent && parsed > basisPointsPerUnit) {
    return DiscountError.percentOutOfRange;
  }
  if (kind == DiscountKind.amount && parsed > subtotalMinor) {
    return DiscountError.exceedsSubtotal;
  }
  if (parsed == 0 && hasReason) {
    return DiscountError.reasonWithoutDiscount;
  }
  return null;
}

InvoiceUpdateInput buildGlobalDiscountUpdate({
  required DiscountKind kind,
  required String value,
  required String reason,
  required String currency,
}) {
  final parsed = kind == DiscountKind.none ? 0 : parseAmountMinor(value)!;
  return InvoiceUpdateInput(
    discount: switch (kind) {
      DiscountKind.amount => Discount.asAmountDiscount(
        amount: Money(amountMinor: parsed, currency: currency),
      ),
      DiscountKind.percent ||
      DiscountKind.none => Discount.asPercentDiscount(basisPoints: parsed),
    },
    discountReason: reason.trim(),
  );
}
