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
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AppointmentDog&&(identical(other.dogId, _this.dogId) || other.dogId == _this.dogId)&&(identical(other.address, _this.address) || other.address == _this.address)&&(identical(other.stopOrder, _this.stopOrder) || other.stopOrder == _this.stopOrder)&&(identical(other.priceOverride, _this.priceOverride) || other.priceOverride == _this.priceOverride)&&(identical(other.discount, _this.discount) || other.discount == _this.discount)&&const DeepCollectionEquality().equals(other.additionalProperties, _this.additionalProperties));
}


@override
int get hashCode {
  final _this = this as AppointmentDog;
  return Object.hash(runtimeType,_this.dogId,_this.address,_this.stopOrder,_this.priceOverride,_this.discount,const DeepCollectionEquality().hash(_this.additionalProperties));
}

@override
String toString() {
  final _this = this as AppointmentDog;
  return 'AppointmentDog(dogId: ${_this.dogId}, address: ${_this.address}, stopOrder: ${_this.stopOrder}, priceOverride: ${_this.priceOverride}, discount: ${_this.discount}, additionalProperties: ${_this.additionalProperties})';
}


}

/// @nodoc
abstract mixin class $AppointmentDogCopyWith<$Res>  {
  factory $AppointmentDogCopyWith(AppointmentDog value, $Res Function(AppointmentDog) _then) = _$AppointmentDogCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: "dog_id", required: true, disallowNullValue: true) String dogId,@JsonKey(required: true, disallowNullValue: true) CustomerAddress address,@JsonKey(name: "stop_order", required: true, disallowNullValue: true, fromJson: AppointmentDog._read_stopOrder, toJson: AppointmentDog._write_stopOrder) int stopOrder,@JsonKey(name: "price_override", required: true) AppointmentDogPriceOverride? priceOverride,@JsonKey(required: true) AppointmentDogDiscount? discount,@JsonKey(readValue: AppointmentDog._extras, fromJson: AppointmentDog._readExtras, includeToJson: false) Map<String, Object?> additionalProperties
});


$CustomerAddressCopyWith<$Res> get address;$AppointmentDogPriceOverrideCopyWith<$Res>? get priceOverride;$AppointmentDogDiscountCopyWith<$Res>? get discount;

}
/// @nodoc
class _$AppointmentDogCopyWithImpl<$Res>
    implements $AppointmentDogCopyWith<$Res> {
  _$AppointmentDogCopyWithImpl(this._self, this._then);

  final AppointmentDog _self;
  final $Res Function(AppointmentDog) _then;

/// Create a copy of AppointmentDog
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? dogId = null,Object? address = null,Object? stopOrder = null,Object? priceOverride = freezed,Object? discount = freezed,Object? additionalProperties = null,}) {
  return _then(AppointmentDog(
dogId: null == dogId ? _self.dogId : dogId // ignore: cast_nullable_to_non_nullable
as String,address: null == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as CustomerAddress,stopOrder: null == stopOrder ? _self.stopOrder : stopOrder // ignore: cast_nullable_to_non_nullable
as int,priceOverride: freezed == priceOverride ? _self.priceOverride : priceOverride // ignore: cast_nullable_to_non_nullable
as AppointmentDogPriceOverride?,discount: freezed == discount ? _self.discount : discount // ignore: cast_nullable_to_non_nullable
as AppointmentDogDiscount?,additionalProperties: null == additionalProperties ? _self.additionalProperties : additionalProperties // ignore: cast_nullable_to_non_nullable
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
$AppointmentDogPriceOverrideCopyWith<$Res>? get priceOverride {
    if (_self.priceOverride == null) {
    return null;
  }

  return $AppointmentDogPriceOverrideCopyWith<$Res>(_self.priceOverride!, (value) {
    return _then(_self.copyWith(priceOverride: value));
  });
}/// Create a copy of AppointmentDog
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AppointmentDogDiscountCopyWith<$Res>? get discount {
    if (_self.discount == null) {
    return null;
  }

  return $AppointmentDogDiscountCopyWith<$Res>(_self.discount!, (value) {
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
