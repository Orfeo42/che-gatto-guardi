// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'appointment_preview_input.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$AppointmentPreviewInput {


/// Create a copy of AppointmentPreviewInput
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AppointmentPreviewInputCopyWith<AppointmentPreviewInput> get copyWith => _$AppointmentPreviewInputCopyWithImpl<AppointmentPreviewInput>(this as AppointmentPreviewInput, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AppointmentPreviewInput;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AppointmentPreviewInput&&(identical(other.appointmentId, _this.appointmentId) || other.appointmentId == _this.appointmentId)&&(identical(other.startAt, _this.startAt) || other.startAt == _this.startAt)&&(identical(other.endAt, _this.endAt) || other.endAt == _this.endAt)&&(identical(other.serviceId, _this.serviceId) || other.serviceId == _this.serviceId)&&const DeepCollectionEquality().equals(other.dogs, _this.dogs)&&const DeepCollectionEquality().equals(other.additionalProperties, _this.additionalProperties));
}


@override
int get hashCode {
  final _this = this as AppointmentPreviewInput;
  return Object.hash(runtimeType,_this.appointmentId,_this.startAt,_this.endAt,_this.serviceId,const DeepCollectionEquality().hash(_this.dogs),const DeepCollectionEquality().hash(_this.additionalProperties));
}

@override
String toString() {
  final _this = this as AppointmentPreviewInput;
  return 'AppointmentPreviewInput(appointmentId: ${_this.appointmentId}, startAt: ${_this.startAt}, endAt: ${_this.endAt}, serviceId: ${_this.serviceId}, dogs: ${_this.dogs}, additionalProperties: ${_this.additionalProperties})';
}


}

/// @nodoc
abstract mixin class $AppointmentPreviewInputCopyWith<$Res>  {
  factory $AppointmentPreviewInputCopyWith(AppointmentPreviewInput value, $Res Function(AppointmentPreviewInput) _then) = _$AppointmentPreviewInputCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: "appointment_id", includeIfNull: false) String? appointmentId,@JsonKey(name: "start_at", required: true, disallowNullValue: true, fromJson: AppointmentPreviewInput._read_startAt, toJson: AppointmentPreviewInput._write_startAt) DateTime startAt,@JsonKey(name: "end_at", includeIfNull: false, fromJson: AppointmentPreviewInput._read_endAt, toJson: AppointmentPreviewInput._write_endAt) DateTime? endAt,@JsonKey(name: "service_id", required: true, disallowNullValue: true) String serviceId,@JsonKey(required: true, disallowNullValue: true) List<AppointmentPreviewDogInput> dogs,@JsonKey(readValue: AppointmentPreviewInput._extras, fromJson: AppointmentPreviewInput._readExtras, includeToJson: false) Map<String, Object?> additionalProperties
});




}
/// @nodoc
class _$AppointmentPreviewInputCopyWithImpl<$Res>
    implements $AppointmentPreviewInputCopyWith<$Res> {
  _$AppointmentPreviewInputCopyWithImpl(this._self, this._then);

  final AppointmentPreviewInput _self;
  final $Res Function(AppointmentPreviewInput) _then;

/// Create a copy of AppointmentPreviewInput
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? appointmentId = freezed,Object? startAt = null,Object? endAt = freezed,Object? serviceId = null,Object? dogs = null,Object? additionalProperties = null,}) {
  return _then(AppointmentPreviewInput(
appointmentId: freezed == appointmentId ? _self.appointmentId : appointmentId // ignore: cast_nullable_to_non_nullable
as String?,startAt: null == startAt ? _self.startAt : startAt // ignore: cast_nullable_to_non_nullable
as DateTime,endAt: freezed == endAt ? _self.endAt : endAt // ignore: cast_nullable_to_non_nullable
as DateTime?,serviceId: null == serviceId ? _self.serviceId : serviceId // ignore: cast_nullable_to_non_nullable
as String,dogs: null == dogs ? _self.dogs : dogs // ignore: cast_nullable_to_non_nullable
as List<AppointmentPreviewDogInput>,additionalProperties: null == additionalProperties ? _self.additionalProperties : additionalProperties // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}

}


/// Adds pattern-matching-related methods to [AppointmentPreviewInput].
extension AppointmentPreviewInputPatterns on AppointmentPreviewInput {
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
