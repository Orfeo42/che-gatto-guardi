// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'billable_customer_total.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BillableCustomerTotal _$BillableCustomerTotalFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['amount_minor', 'currency'],
    disallowNullValues: const ['amount_minor', 'currency'],
  );
  return BillableCustomerTotal(
    amountMinor: BillableCustomerTotal._read_amountMinor(json['amount_minor']),
    currency: json['currency'] as String,
    additionalProperties:
        BillableCustomerTotal._extras(json, 'additionalProperties') == null
        ? const {}
        : BillableCustomerTotal._readExtras(
            BillableCustomerTotal._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$BillableCustomerTotalToJson(
  BillableCustomerTotal instance,
) => <String, dynamic>{
  'amount_minor': ?BillableCustomerTotal._write_amountMinor(
    instance.amountMinor,
  ),
  'currency': instance.currency,
};
