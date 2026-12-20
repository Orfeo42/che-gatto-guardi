// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'invoice_row.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$InvoiceRow {


/// Create a copy of InvoiceRow
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$InvoiceRowCopyWith<InvoiceRow> get copyWith => _$InvoiceRowCopyWithImpl<InvoiceRow>(this as InvoiceRow, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as InvoiceRow;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is InvoiceRow&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.appointmentId, _this.appointmentId) || other.appointmentId == _this.appointmentId)&&(identical(other.dogId, _this.dogId) || other.dogId == _this.dogId)&&(identical(other.serviceDate, _this.serviceDate) || other.serviceDate == _this.serviceDate)&&(identical(other.serviceName, _this.serviceName) || other.serviceName == _this.serviceName)&&(identical(other.pricing, _this.pricing) || other.pricing == _this.pricing)&&(identical(other.qty, _this.qty) || other.qty == _this.qty)&&(identical(other.unitPrice, _this.unitPrice) || other.unitPrice == _this.unitPrice)&&(identical(other.priceSource, _this.priceSource) || other.priceSource == _this.priceSource)&&(identical(other.discount, _this.discount) || other.discount == _this.discount)&&(identical(other.amount, _this.amount) || other.amount == _this.amount)&&const DeepCollectionEquality().equals(other.additionalProperties, _this.additionalProperties));
}


@override
int get hashCode {
  final _this = this as InvoiceRow;
  return Object.hash(runtimeType,_this.id,_this.appointmentId,_this.dogId,_this.serviceDate,_this.serviceName,_this.pricing,_this.qty,_this.unitPrice,_this.priceSource,_this.discount,_this.amount,const DeepCollectionEquality().hash(_this.additionalProperties));
}

@override
String toString() {
  final _this = this as InvoiceRow;
  return 'InvoiceRow(id: ${_this.id}, appointmentId: ${_this.appointmentId}, dogId: ${_this.dogId}, serviceDate: ${_this.serviceDate}, serviceName: ${_this.serviceName}, pricing: ${_this.pricing}, qty: ${_this.qty}, unitPrice: ${_this.unitPrice}, priceSource: ${_this.priceSource}, discount: ${_this.discount}, amount: ${_this.amount}, additionalProperties: ${_this.additionalProperties})';
}


}

/// @nodoc
abstract mixin class $InvoiceRowCopyWith<$Res>  {
  factory $InvoiceRowCopyWith(InvoiceRow value, $Res Function(InvoiceRow) _then) = _$InvoiceRowCopyWithImpl;
@useResult
$Res call({
@JsonKey(required: true, disallowNullValue: true) String id,@JsonKey(name: "appointment_id", required: true, disallowNullValue: true) String appointmentId,@JsonKey(name: "dog_id", required: true, disallowNullValue: true) String dogId,@JsonKey(name: "service_date", required: true, disallowNullValue: true) String serviceDate,@JsonKey(name: "service_name", required: true, disallowNullValue: true) String serviceName,@JsonKey(required: true, disallowNullValue: true, fromJson: InvoiceRow._read_pricing, toJson: InvoiceRow._write_pricing) ServicePricing pricing,@JsonKey(required: true, fromJson: InvoiceRow._read_qty, toJson: InvoiceRow._write_qty) Quantity qty,@JsonKey(name: "unit_price", required: true, disallowNullValue: true) Money unitPrice,@JsonKey(name: "price_source", required: true, disallowNullValue: true, fromJson: InvoiceRow._read_priceSource, toJson: InvoiceRow._write_priceSource) PriceSource priceSource,@JsonKey(required: true) InvoiceRowDiscount? discount,@JsonKey(required: true, disallowNullValue: true) Money amount,@JsonKey(readValue: InvoiceRow._extras, fromJson: InvoiceRow._readExtras, includeToJson: false) Map<String, Object?> additionalProperties
});


$QuantityCopyWith<$Res> get qty;$MoneyCopyWith<$Res> get unitPrice;$InvoiceRowDiscountCopyWith<$Res>? get discount;$MoneyCopyWith<$Res> get amount;

}
/// @nodoc
class _$InvoiceRowCopyWithImpl<$Res>
    implements $InvoiceRowCopyWith<$Res> {
  _$InvoiceRowCopyWithImpl(this._self, this._then);

  final InvoiceRow _self;
  final $Res Function(InvoiceRow) _then;

/// Create a copy of InvoiceRow
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? appointmentId = null,Object? dogId = null,Object? serviceDate = null,Object? serviceName = null,Object? pricing = null,Object? qty = null,Object? unitPrice = null,Object? priceSource = null,Object? discount = freezed,Object? amount = null,Object? additionalProperties = null,}) {
  return _then(InvoiceRow(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,appointmentId: null == appointmentId ? _self.appointmentId : appointmentId // ignore: cast_nullable_to_non_nullable
as String,dogId: null == dogId ? _self.dogId : dogId // ignore: cast_nullable_to_non_nullable
as String,serviceDate: null == serviceDate ? _self.serviceDate : serviceDate // ignore: cast_nullable_to_non_nullable
as String,serviceName: null == serviceName ? _self.serviceName : serviceName // ignore: cast_nullable_to_non_nullable
as String,pricing: null == pricing ? _self.pricing : pricing // ignore: cast_nullable_to_non_nullable
as ServicePricing,qty: null == qty ? _self.qty : qty // ignore: cast_nullable_to_non_nullable
as Quantity,unitPrice: null == unitPrice ? _self.unitPrice : unitPrice // ignore: cast_nullable_to_non_nullable
as Money,priceSource: null == priceSource ? _self.priceSource : priceSource // ignore: cast_nullable_to_non_nullable
as PriceSource,discount: freezed == discount ? _self.discount : discount // ignore: cast_nullable_to_non_nullable
as InvoiceRowDiscount?,amount: null == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as Money,additionalProperties: null == additionalProperties ? _self.additionalProperties : additionalProperties // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}
/// Create a copy of InvoiceRow
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$QuantityCopyWith<$Res> get qty {
  
  return $QuantityCopyWith<$Res>(_self.qty, (value) {
    return _then(_self.copyWith(qty: value));
  });
}/// Create a copy of InvoiceRow
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MoneyCopyWith<$Res> get unitPrice {
  
  return $MoneyCopyWith<$Res>(_self.unitPrice, (value) {
    return _then(_self.copyWith(unitPrice: value));
  });
}/// Create a copy of InvoiceRow
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$InvoiceRowDiscountCopyWith<$Res>? get discount {
    if (_self.discount == null) {
    return null;
  }

  return $InvoiceRowDiscountCopyWith<$Res>(_self.discount!, (value) {
    return _then(_self.copyWith(discount: value));
  });
}/// Create a copy of InvoiceRow
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MoneyCopyWith<$Res> get amount {
  
  return $MoneyCopyWith<$Res>(_self.amount, (value) {
    return _then(_self.copyWith(amount: value));
  });
}
}


/// Adds pattern-matching-related methods to [InvoiceRow].
extension InvoiceRowPatterns on InvoiceRow {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({required TResult orElse(),}){
final _that = this;
switch (_that) {
case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(){
final _that = this;
switch (_that) {
case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(){
final _that = this;
switch (_that) {
case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({required TResult orElse(),}) {final _that = this;
switch (_that) {
case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>() {final _that = this;
switch (_that) {
case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>() {final _that = this;
switch (_that) {
case _:
  return null;

}
}

}

// dart format on
