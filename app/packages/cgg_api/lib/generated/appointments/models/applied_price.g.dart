// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'applied_price.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AppliedPrice _$AppliedPriceFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['price', 'price_source', 'pricing'],
    disallowNullValues: const ['price', 'price_source', 'pricing'],
  );
  return AppliedPrice(
    price: Money.fromJson(json['price'] as Map<String, dynamic>),
    priceSource: AppliedPrice._read_priceSource(json['price_source']),
    pricing: AppliedPrice._read_pricing(json['pricing']),
    additionalProperties:
        AppliedPrice._extras(json, 'additionalProperties') == null
        ? const {}
        : AppliedPrice._readExtras(
            AppliedPrice._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AppliedPriceToJson(AppliedPrice instance) =>
    <String, dynamic>{
      'price': instance.price.toJson(),
      'price_source': ?AppliedPrice._write_priceSource(instance.priceSource),
      'pricing': ?AppliedPrice._write_pricing(instance.pricing),
    };
