// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'money.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Money _$MoneyFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['amount_minor', 'currency'],
    disallowNullValues: const ['amount_minor', 'currency'],
  );
  return Money(
    amountMinor: Money._read_amountMinor(json['amount_minor']),
    currency: json['currency'] as String,
    additionalProperties: Money._extras(json, 'additionalProperties') == null
        ? const {}
        : Money._readExtras(Money._extras(json, 'additionalProperties')),
  );
}

Map<String, dynamic> _$MoneyToJson(Money instance) => <String, dynamic>{
  'amount_minor': ?Money._write_amountMinor(instance.amountMinor),
  'currency': instance.currency,
};
