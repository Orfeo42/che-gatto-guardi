// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'invoice_row_discount.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

InvoiceRowDiscount _$InvoiceRowDiscountFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['amount_minor', 'currency'],
    disallowNullValues: const ['amount_minor', 'currency'],
  );
  return InvoiceRowDiscount(
    amountMinor: InvoiceRowDiscount._read_amountMinor(json['amount_minor']),
    currency: json['currency'] as String,
    additionalProperties:
        InvoiceRowDiscount._extras(json, 'additionalProperties') == null
        ? const {}
        : InvoiceRowDiscount._readExtras(
            InvoiceRowDiscount._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$InvoiceRowDiscountToJson(
  InvoiceRowDiscount instance,
) => <String, dynamic>{
  'amount_minor': ?InvoiceRowDiscount._write_amountMinor(instance.amountMinor),
  'currency': instance.currency,
};
