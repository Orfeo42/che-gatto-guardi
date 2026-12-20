// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'appointment_dog_input_price_override.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$AppointmentDogInputPriceOverride {


/// Create a copy of AppointmentDogInputPriceOverride
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AppointmentDogInputPriceOverrideCopyWith<AppointmentDogInputPriceOverride> get copyWith => _$AppointmentDogInputPriceOverrideCopyWithImpl<AppointmentDogInputPriceOverride>(this as AppointmentDogInputPriceOverride, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AppointmentDogInputPriceOverride;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AppointmentDogInputPriceOverride&&(identical(other.amountMinor, _this.amountMinor) || other.amountMinor == _this.amountMinor)&&(identical(other.currency, _this.currency) || other.currency == _this.currency)&&const DeepCollectionEquality().equals(other.additionalProperties, _this.additionalProperties));
}


@override
int get hashCode {
  final _this = this as AppointmentDogInputPriceOverride;
  return Object.hash(runtimeType,_this.amountMinor,_this.currency,const DeepCollectionEquality().hash(_this.additionalProperties));
}

@override
String toString() {
  final _this = this as AppointmentDogInputPriceOverride;
  return 'AppointmentDogInputPriceOverride(amountMinor: ${_this.amountMinor}, currency: ${_this.currency}, additionalProperties: ${_this.additionalProperties})';
}


}

/// @nodoc
abstract mixin class $AppointmentDogInputPriceOverrideCopyWith<$Res>  {
  factory $AppointmentDogInputPriceOverrideCopyWith(AppointmentDogInputPriceOverride value, $Res Function(AppointmentDogInputPriceOverride) _then) = _$AppointmentDogInputPriceOverrideCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: "amount_minor", required: true, disallowNullValue: true, fromJson: AppointmentDogInputPriceOverride._read_amountMinor, toJson: AppointmentDogInputPriceOverride._write_amountMinor) int amountMinor,@JsonKey(required: true, disallowNullValue: true) String currency,@JsonKey(readValue: AppointmentDogInputPriceOverride._extras, fromJson: AppointmentDogInputPriceOverride._readExtras, includeToJson: false) Map<String, Object?> additionalProperties
});




}
/// @nodoc
class _$AppointmentDogInputPriceOverrideCopyWithImpl<$Res>
    implements $AppointmentDogInputPriceOverrideCopyWith<$Res> {
  _$AppointmentDogInputPriceOverrideCopyWithImpl(this._self, this._then);

  final AppointmentDogInputPriceOverride _self;
  final $Res Function(AppointmentDogInputPriceOverride) _then;

/// Create a copy of AppointmentDogInputPriceOverride
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? amountMinor = null,Object? currency = null,Object? additionalProperties = null,}) {
  return _then(AppointmentDogInputPriceOverride(
amountMinor: null == amountMinor ? _self.amountMinor : amountMinor // ignore: cast_nullable_to_non_nullable
as int,currency: null == currency ? _self.currency : currency // ignore: cast_nullable_to_non_nullable
as String,additionalProperties: null == additionalProperties ? _self.additionalProperties : additionalProperties // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}

}


/// Adds pattern-matching-related methods to [AppointmentDogInputPriceOverride].
extension AppointmentDogInputPriceOverridePatterns on AppointmentDogInputPriceOverride {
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
