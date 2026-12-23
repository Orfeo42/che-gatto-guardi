// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'appointment_preview_dog_input.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$AppointmentPreviewDogInput {


/// Create a copy of AppointmentPreviewDogInput
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AppointmentPreviewDogInputCopyWith<AppointmentPreviewDogInput> get copyWith => _$AppointmentPreviewDogInputCopyWithImpl<AppointmentPreviewDogInput>(this as AppointmentPreviewDogInput, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AppointmentPreviewDogInput;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AppointmentPreviewDogInput&&(identical(other.dogId, _this.dogId) || other.dogId == _this.dogId)&&(identical(other.priceOverride, _this.priceOverride) || other.priceOverride == _this.priceOverride)&&(identical(other.discount, _this.discount) || other.discount == _this.discount)&&const DeepCollectionEquality().equals(other.additionalProperties, _this.additionalProperties));
}


@override
int get hashCode {
  final _this = this as AppointmentPreviewDogInput;
  return Object.hash(runtimeType,_this.dogId,_this.priceOverride,_this.discount,const DeepCollectionEquality().hash(_this.additionalProperties));
}

@override
String toString() {
  final _this = this as AppointmentPreviewDogInput;
  return 'AppointmentPreviewDogInput(dogId: ${_this.dogId}, priceOverride: ${_this.priceOverride}, discount: ${_this.discount}, additionalProperties: ${_this.additionalProperties})';
}


}

/// @nodoc
abstract mixin class $AppointmentPreviewDogInputCopyWith<$Res>  {
  factory $AppointmentPreviewDogInputCopyWith(AppointmentPreviewDogInput value, $Res Function(AppointmentPreviewDogInput) _then) = _$AppointmentPreviewDogInputCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: "dog_id", required: true, disallowNullValue: true) String dogId,@JsonKey(name: "price_override", includeIfNull: false) AppointmentPreviewDogInputPriceOverride? priceOverride,@JsonKey(disallowNullValue: true, includeIfNull: false) Money? discount,@JsonKey(readValue: AppointmentPreviewDogInput._extras, fromJson: AppointmentPreviewDogInput._readExtras, includeToJson: false) Map<String, Object?> additionalProperties
});


$AppointmentPreviewDogInputPriceOverrideCopyWith<$Res>? get priceOverride;$MoneyCopyWith<$Res>? get discount;

}
/// @nodoc
class _$AppointmentPreviewDogInputCopyWithImpl<$Res>
    implements $AppointmentPreviewDogInputCopyWith<$Res> {
  _$AppointmentPreviewDogInputCopyWithImpl(this._self, this._then);

  final AppointmentPreviewDogInput _self;
  final $Res Function(AppointmentPreviewDogInput) _then;

/// Create a copy of AppointmentPreviewDogInput
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? dogId = null,Object? priceOverride = freezed,Object? discount = freezed,Object? additionalProperties = null,}) {
  return _then(AppointmentPreviewDogInput(
dogId: null == dogId ? _self.dogId : dogId // ignore: cast_nullable_to_non_nullable
as String,priceOverride: freezed == priceOverride ? _self.priceOverride : priceOverride // ignore: cast_nullable_to_non_nullable
as AppointmentPreviewDogInputPriceOverride?,discount: freezed == discount ? _self.discount : discount // ignore: cast_nullable_to_non_nullable
as Money?,additionalProperties: null == additionalProperties ? _self.additionalProperties : additionalProperties // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}
/// Create a copy of AppointmentPreviewDogInput
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AppointmentPreviewDogInputPriceOverrideCopyWith<$Res>? get priceOverride {
    if (_self.priceOverride == null) {
    return null;
  }

  return $AppointmentPreviewDogInputPriceOverrideCopyWith<$Res>(_self.priceOverride!, (value) {
    return _then(_self.copyWith(priceOverride: value));
  });
}/// Create a copy of AppointmentPreviewDogInput
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MoneyCopyWith<$Res>? get discount {
    if (_self.discount == null) {
    return null;
  }

  return $MoneyCopyWith<$Res>(_self.discount!, (value) {
    return _then(_self.copyWith(discount: value));
  });
}
}


/// Adds pattern-matching-related methods to [AppointmentPreviewDogInput].
extension AppointmentPreviewDogInputPatterns on AppointmentPreviewDogInput {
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
