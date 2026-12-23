// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'appointment_dog.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$AppointmentDog {


/// Create a copy of AppointmentDog
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AppointmentDogCopyWith<AppointmentDog> get copyWith => _$AppointmentDogCopyWithImpl<AppointmentDog>(this as AppointmentDog, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AppointmentDog;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AppointmentDog&&(identical(other.dogId, _this.dogId) || other.dogId == _this.dogId)&&(identical(other.dogName, _this.dogName) || other.dogName == _this.dogName)&&(identical(other.customerId, _this.customerId) || other.customerId == _this.customerId)&&(identical(other.customerName, _this.customerName) || other.customerName == _this.customerName)&&(identical(other.address, _this.address) || other.address == _this.address)&&(identical(other.stopOrder, _this.stopOrder) || other.stopOrder == _this.stopOrder)&&(identical(other.price, _this.price) || other.price == _this.price)&&(identical(other.priceSource, _this.priceSource) || other.priceSource == _this.priceSource)&&(identical(other.pricing, _this.pricing) || other.pricing == _this.pricing)&&(identical(other.discount, _this.discount) || other.discount == _this.discount)&&const DeepCollectionEquality().equals(other.additionalProperties, _this.additionalProperties));
}


@override
int get hashCode {
  final _this = this as AppointmentDog;
  return Object.hash(runtimeType,_this.dogId,_this.dogName,_this.customerId,_this.customerName,_this.address,_this.stopOrder,_this.price,_this.priceSource,_this.pricing,_this.discount,const DeepCollectionEquality().hash(_this.additionalProperties));
}

@override
String toString() {
  final _this = this as AppointmentDog;
  return 'AppointmentDog(dogId: ${_this.dogId}, dogName: ${_this.dogName}, customerId: ${_this.customerId}, customerName: ${_this.customerName}, address: ${_this.address}, stopOrder: ${_this.stopOrder}, price: ${_this.price}, priceSource: ${_this.priceSource}, pricing: ${_this.pricing}, discount: ${_this.discount}, additionalProperties: ${_this.additionalProperties})';
}


}

/// @nodoc
abstract mixin class $AppointmentDogCopyWith<$Res>  {
  factory $AppointmentDogCopyWith(AppointmentDog value, $Res Function(AppointmentDog) _then) = _$AppointmentDogCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: "dog_id", required: true, disallowNullValue: true) String dogId,@JsonKey(name: "dog_name", required: true, disallowNullValue: true) String dogName,@JsonKey(name: "customer_id", required: true, disallowNullValue: true) String customerId,@JsonKey(name: "customer_name", required: true, disallowNullValue: true) String customerName,@JsonKey(required: true, disallowNullValue: true) CustomerAddress address,@JsonKey(name: "stop_order", required: true, disallowNullValue: true, fromJson: AppointmentDog._read_stopOrder, toJson: AppointmentDog._write_stopOrder) int stopOrder,@JsonKey(required: true, disallowNullValue: true) Money price,@JsonKey(name: "price_source", required: true, disallowNullValue: true, fromJson: AppointmentDog._read_priceSource, toJson: AppointmentDog._write_priceSource) PriceSource priceSource,@JsonKey(required: true, disallowNullValue: true, fromJson: AppointmentDog._read_pricing, toJson: AppointmentDog._write_pricing) ServicePricing pricing,@JsonKey(required: true, disallowNullValue: true) Money discount,@JsonKey(readValue: AppointmentDog._extras, fromJson: AppointmentDog._readExtras, includeToJson: false) Map<String, Object?> additionalProperties
});


$CustomerAddressCopyWith<$Res> get address;$MoneyCopyWith<$Res> get price;$MoneyCopyWith<$Res> get discount;

}
/// @nodoc
class _$AppointmentDogCopyWithImpl<$Res>
    implements $AppointmentDogCopyWith<$Res> {
  _$AppointmentDogCopyWithImpl(this._self, this._then);

  final AppointmentDog _self;
  final $Res Function(AppointmentDog) _then;

/// Create a copy of AppointmentDog
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? dogId = null,Object? dogName = null,Object? customerId = null,Object? customerName = null,Object? address = null,Object? stopOrder = null,Object? price = null,Object? priceSource = null,Object? pricing = null,Object? discount = null,Object? additionalProperties = null,}) {
  return _then(AppointmentDog(
dogId: null == dogId ? _self.dogId : dogId // ignore: cast_nullable_to_non_nullable
as String,dogName: null == dogName ? _self.dogName : dogName // ignore: cast_nullable_to_non_nullable
as String,customerId: null == customerId ? _self.customerId : customerId // ignore: cast_nullable_to_non_nullable
as String,customerName: null == customerName ? _self.customerName : customerName // ignore: cast_nullable_to_non_nullable
as String,address: null == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as CustomerAddress,stopOrder: null == stopOrder ? _self.stopOrder : stopOrder // ignore: cast_nullable_to_non_nullable
as int,price: null == price ? _self.price : price // ignore: cast_nullable_to_non_nullable
as Money,priceSource: null == priceSource ? _self.priceSource : priceSource // ignore: cast_nullable_to_non_nullable
as PriceSource,pricing: null == pricing ? _self.pricing : pricing // ignore: cast_nullable_to_non_nullable
as ServicePricing,discount: null == discount ? _self.discount : discount // ignore: cast_nullable_to_non_nullable
as Money,additionalProperties: null == additionalProperties ? _self.additionalProperties : additionalProperties // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}
/// Create a copy of AppointmentDog
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CustomerAddressCopyWith<$Res> get address {
  
  return $CustomerAddressCopyWith<$Res>(_self.address, (value) {
    return _then(_self.copyWith(address: value));
  });
}/// Create a copy of AppointmentDog
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MoneyCopyWith<$Res> get price {
  
  return $MoneyCopyWith<$Res>(_self.price, (value) {
    return _then(_self.copyWith(price: value));
  });
}/// Create a copy of AppointmentDog
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MoneyCopyWith<$Res> get discount {
  
  return $MoneyCopyWith<$Res>(_self.discount, (value) {
    return _then(_self.copyWith(discount: value));
  });
}
}


/// Adds pattern-matching-related methods to [AppointmentDog].
extension AppointmentDogPatterns on AppointmentDog {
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
