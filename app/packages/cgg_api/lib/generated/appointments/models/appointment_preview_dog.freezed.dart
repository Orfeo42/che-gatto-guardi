// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'appointment_preview_dog.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$AppointmentPreviewDog {


/// Create a copy of AppointmentPreviewDog
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AppointmentPreviewDogCopyWith<AppointmentPreviewDog> get copyWith => _$AppointmentPreviewDogCopyWithImpl<AppointmentPreviewDog>(this as AppointmentPreviewDog, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AppointmentPreviewDog;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AppointmentPreviewDog&&(identical(other.dogId, _this.dogId) || other.dogId == _this.dogId)&&(identical(other.applied, _this.applied) || other.applied == _this.applied)&&(identical(other.withoutOverride, _this.withoutOverride) || other.withoutOverride == _this.withoutOverride)&&(identical(other.billing, _this.billing) || other.billing == _this.billing)&&const DeepCollectionEquality().equals(other.additionalProperties, _this.additionalProperties));
}


@override
int get hashCode {
  final _this = this as AppointmentPreviewDog;
  return Object.hash(runtimeType,_this.dogId,_this.applied,_this.withoutOverride,_this.billing,const DeepCollectionEquality().hash(_this.additionalProperties));
}

@override
String toString() {
  final _this = this as AppointmentPreviewDog;
  return 'AppointmentPreviewDog(dogId: ${_this.dogId}, applied: ${_this.applied}, withoutOverride: ${_this.withoutOverride}, billing: ${_this.billing}, additionalProperties: ${_this.additionalProperties})';
}


}

/// @nodoc
abstract mixin class $AppointmentPreviewDogCopyWith<$Res>  {
  factory $AppointmentPreviewDogCopyWith(AppointmentPreviewDog value, $Res Function(AppointmentPreviewDog) _then) = _$AppointmentPreviewDogCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: "dog_id", required: true, disallowNullValue: true) String dogId,@JsonKey(required: true, disallowNullValue: true) AppliedPrice applied,@JsonKey(name: "without_override", required: true, disallowNullValue: true) AppliedPrice withoutOverride,@JsonKey(required: true) AppointmentPreviewDogBilling? billing,@JsonKey(readValue: AppointmentPreviewDog._extras, fromJson: AppointmentPreviewDog._readExtras, includeToJson: false) Map<String, Object?> additionalProperties
});


$AppliedPriceCopyWith<$Res> get applied;$AppliedPriceCopyWith<$Res> get withoutOverride;$AppointmentPreviewDogBillingCopyWith<$Res>? get billing;

}
/// @nodoc
class _$AppointmentPreviewDogCopyWithImpl<$Res>
    implements $AppointmentPreviewDogCopyWith<$Res> {
  _$AppointmentPreviewDogCopyWithImpl(this._self, this._then);

  final AppointmentPreviewDog _self;
  final $Res Function(AppointmentPreviewDog) _then;

/// Create a copy of AppointmentPreviewDog
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? dogId = null,Object? applied = null,Object? withoutOverride = null,Object? billing = freezed,Object? additionalProperties = null,}) {
  return _then(AppointmentPreviewDog(
dogId: null == dogId ? _self.dogId : dogId // ignore: cast_nullable_to_non_nullable
as String,applied: null == applied ? _self.applied : applied // ignore: cast_nullable_to_non_nullable
as AppliedPrice,withoutOverride: null == withoutOverride ? _self.withoutOverride : withoutOverride // ignore: cast_nullable_to_non_nullable
as AppliedPrice,billing: freezed == billing ? _self.billing : billing // ignore: cast_nullable_to_non_nullable
as AppointmentPreviewDogBilling?,additionalProperties: null == additionalProperties ? _self.additionalProperties : additionalProperties // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}
/// Create a copy of AppointmentPreviewDog
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AppliedPriceCopyWith<$Res> get applied {
  
  return $AppliedPriceCopyWith<$Res>(_self.applied, (value) {
    return _then(_self.copyWith(applied: value));
  });
}/// Create a copy of AppointmentPreviewDog
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AppliedPriceCopyWith<$Res> get withoutOverride {
  
  return $AppliedPriceCopyWith<$Res>(_self.withoutOverride, (value) {
    return _then(_self.copyWith(withoutOverride: value));
  });
}/// Create a copy of AppointmentPreviewDog
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AppointmentPreviewDogBillingCopyWith<$Res>? get billing {
    if (_self.billing == null) {
    return null;
  }

  return $AppointmentPreviewDogBillingCopyWith<$Res>(_self.billing!, (value) {
    return _then(_self.copyWith(billing: value));
  });
}
}


/// Adds pattern-matching-related methods to [AppointmentPreviewDog].
extension AppointmentPreviewDogPatterns on AppointmentPreviewDog {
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
