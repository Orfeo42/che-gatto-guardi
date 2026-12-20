// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'appointment_dog_input.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$AppointmentDogInput {


/// Create a copy of AppointmentDogInput
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AppointmentDogInputCopyWith<AppointmentDogInput> get copyWith => _$AppointmentDogInputCopyWithImpl<AppointmentDogInput>(this as AppointmentDogInput, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AppointmentDogInput;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AppointmentDogInput&&(identical(other.dogId, _this.dogId) || other.dogId == _this.dogId)&&(identical(other.stopOrder, _this.stopOrder) || other.stopOrder == _this.stopOrder)&&(identical(other.addressId, _this.addressId) || other.addressId == _this.addressId)&&(identical(other.newAddress, _this.newAddress) || other.newAddress == _this.newAddress)&&(identical(other.priceOverride, _this.priceOverride) || other.priceOverride == _this.priceOverride)&&(identical(other.discount, _this.discount) || other.discount == _this.discount)&&const DeepCollectionEquality().equals(other.additionalProperties, _this.additionalProperties));
}


@override
int get hashCode {
  final _this = this as AppointmentDogInput;
  return Object.hash(runtimeType,_this.dogId,_this.stopOrder,_this.addressId,_this.newAddress,_this.priceOverride,_this.discount,const DeepCollectionEquality().hash(_this.additionalProperties));
}

@override
String toString() {
  final _this = this as AppointmentDogInput;
  return 'AppointmentDogInput(dogId: ${_this.dogId}, stopOrder: ${_this.stopOrder}, addressId: ${_this.addressId}, newAddress: ${_this.newAddress}, priceOverride: ${_this.priceOverride}, discount: ${_this.discount}, additionalProperties: ${_this.additionalProperties})';
}


}

/// @nodoc
abstract mixin class $AppointmentDogInputCopyWith<$Res>  {
  factory $AppointmentDogInputCopyWith(AppointmentDogInput value, $Res Function(AppointmentDogInput) _then) = _$AppointmentDogInputCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: "dog_id", required: true, disallowNullValue: true) String dogId,@JsonKey(name: "stop_order", required: true, disallowNullValue: true, fromJson: AppointmentDogInput._read_stopOrder, toJson: AppointmentDogInput._write_stopOrder) int stopOrder,@JsonKey(name: "address_id", includeIfNull: false) String? addressId,@JsonKey(name: "new_address", includeIfNull: false) AppointmentDogInputNewAddress? newAddress,@JsonKey(name: "price_override", includeIfNull: false) AppointmentDogInputPriceOverride? priceOverride,@JsonKey(includeIfNull: false) AppointmentDogInputDiscount? discount,@JsonKey(readValue: AppointmentDogInput._extras, fromJson: AppointmentDogInput._readExtras, includeToJson: false) Map<String, Object?> additionalProperties
});


$AppointmentDogInputNewAddressCopyWith<$Res>? get newAddress;$AppointmentDogInputPriceOverrideCopyWith<$Res>? get priceOverride;$AppointmentDogInputDiscountCopyWith<$Res>? get discount;

}
/// @nodoc
class _$AppointmentDogInputCopyWithImpl<$Res>
    implements $AppointmentDogInputCopyWith<$Res> {
  _$AppointmentDogInputCopyWithImpl(this._self, this._then);

  final AppointmentDogInput _self;
  final $Res Function(AppointmentDogInput) _then;

/// Create a copy of AppointmentDogInput
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? dogId = null,Object? stopOrder = null,Object? addressId = freezed,Object? newAddress = freezed,Object? priceOverride = freezed,Object? discount = freezed,Object? additionalProperties = null,}) {
  return _then(AppointmentDogInput(
dogId: null == dogId ? _self.dogId : dogId // ignore: cast_nullable_to_non_nullable
as String,stopOrder: null == stopOrder ? _self.stopOrder : stopOrder // ignore: cast_nullable_to_non_nullable
as int,addressId: freezed == addressId ? _self.addressId : addressId // ignore: cast_nullable_to_non_nullable
as String?,newAddress: freezed == newAddress ? _self.newAddress : newAddress // ignore: cast_nullable_to_non_nullable
as AppointmentDogInputNewAddress?,priceOverride: freezed == priceOverride ? _self.priceOverride : priceOverride // ignore: cast_nullable_to_non_nullable
as AppointmentDogInputPriceOverride?,discount: freezed == discount ? _self.discount : discount // ignore: cast_nullable_to_non_nullable
as AppointmentDogInputDiscount?,additionalProperties: null == additionalProperties ? _self.additionalProperties : additionalProperties // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}
/// Create a copy of AppointmentDogInput
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AppointmentDogInputNewAddressCopyWith<$Res>? get newAddress {
    if (_self.newAddress == null) {
    return null;
  }

  return $AppointmentDogInputNewAddressCopyWith<$Res>(_self.newAddress!, (value) {
    return _then(_self.copyWith(newAddress: value));
  });
}/// Create a copy of AppointmentDogInput
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AppointmentDogInputPriceOverrideCopyWith<$Res>? get priceOverride {
    if (_self.priceOverride == null) {
    return null;
  }

  return $AppointmentDogInputPriceOverrideCopyWith<$Res>(_self.priceOverride!, (value) {
    return _then(_self.copyWith(priceOverride: value));
  });
}/// Create a copy of AppointmentDogInput
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AppointmentDogInputDiscountCopyWith<$Res>? get discount {
    if (_self.discount == null) {
    return null;
  }

  return $AppointmentDogInputDiscountCopyWith<$Res>(_self.discount!, (value) {
    return _then(_self.copyWith(discount: value));
  });
}
}


/// Adds pattern-matching-related methods to [AppointmentDogInput].
extension AppointmentDogInputPatterns on AppointmentDogInput {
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
