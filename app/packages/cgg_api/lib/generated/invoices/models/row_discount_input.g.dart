// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'row_discount_input.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RowDiscountInput _$RowDiscountInputFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['row_id', 'discount'],
    disallowNullValues: const ['row_id', 'discount'],
  );
  return RowDiscountInput(
    rowId: json['row_id'] as String,
    discount: Money.fromJson(json['discount'] as Map<String, dynamic>),
    additionalProperties:
        RowDiscountInput._extras(json, 'additionalProperties') == null
        ? const {}
        : RowDiscountInput._readExtras(
            RowDiscountInput._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$RowDiscountInputToJson(RowDiscountInput instance) =>
    <String, dynamic>{
      'row_id': instance.rowId,
      'discount': instance.discount.toJson(),
    };
