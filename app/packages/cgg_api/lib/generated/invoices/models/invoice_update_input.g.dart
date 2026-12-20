// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'invoice_update_input.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

InvoiceUpdateInput _$InvoiceUpdateInputFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    disallowNullValues: const ['discount', 'discount_reason', 'row_discounts'],
  );
  return InvoiceUpdateInput(
    discount: json['discount'] == null
        ? null
        : Discount.fromJson(json['discount'] as Map<String, dynamic>),
    discountReason: json['discount_reason'] as String?,
    rowDiscounts: (json['row_discounts'] as List<dynamic>?)
        ?.map((e) => RowDiscountInput.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        InvoiceUpdateInput._extras(json, 'additionalProperties') == null
        ? const {}
        : InvoiceUpdateInput._readExtras(
            InvoiceUpdateInput._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$InvoiceUpdateInputToJson(InvoiceUpdateInput instance) =>
    <String, dynamic>{
      'discount': ?instance.discount?.toJson(),
      'discount_reason': ?instance.discountReason,
      'row_discounts': ?instance.rowDiscounts?.map((e) => e.toJson()).toList(),
    };
