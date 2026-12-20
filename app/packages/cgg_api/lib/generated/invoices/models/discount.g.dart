// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'discount.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PercentDiscount _$PercentDiscountFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['basis_points'],
    disallowNullValues: const ['basis_points'],
  );
  return PercentDiscount(
    basisPoints: PercentDiscount._read_basisPoints(json['basis_points']),
    additionalProperties:
        PercentDiscount._extras(json, 'additionalProperties') == null
        ? const {}
        : PercentDiscount._readExtras(
            PercentDiscount._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PercentDiscountToJson(PercentDiscount instance) =>
    <String, dynamic>{
      'basis_points': ?PercentDiscount._write_basisPoints(instance.basisPoints),
    };

AmountDiscount _$AmountDiscountFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['amount'],
    disallowNullValues: const ['amount'],
  );
  return AmountDiscount(
    amount: Money.fromJson(json['amount'] as Map<String, dynamic>),
    additionalProperties:
        AmountDiscount._extras(json, 'additionalProperties') == null
        ? const {}
        : AmountDiscount._readExtras(
            AmountDiscount._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AmountDiscountToJson(AmountDiscount instance) =>
    <String, dynamic>{'amount': instance.amount.toJson()};
