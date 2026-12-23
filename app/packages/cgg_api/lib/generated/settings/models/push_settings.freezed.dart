// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'push_settings.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$PushSettings {


/// Create a copy of PushSettings
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PushSettingsCopyWith<PushSettings> get copyWith => _$PushSettingsCopyWithImpl<PushSettings>(this as PushSettings, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as PushSettings;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PushSettings&&(identical(other.projectId, _this.projectId) || other.projectId == _this.projectId)&&(identical(other.apiKey, _this.apiKey) || other.apiKey == _this.apiKey)&&(identical(other.senderId, _this.senderId) || other.senderId == _this.senderId)&&(identical(other.webAppId, _this.webAppId) || other.webAppId == _this.webAppId)&&(identical(other.webVapidKey, _this.webVapidKey) || other.webVapidKey == _this.webVapidKey)&&(identical(other.androidAppId, _this.androidAppId) || other.androidAppId == _this.androidAppId)&&const DeepCollectionEquality().equals(other.additionalProperties, _this.additionalProperties));
}


@override
int get hashCode {
  final _this = this as PushSettings;
  return Object.hash(runtimeType,_this.projectId,_this.apiKey,_this.senderId,_this.webAppId,_this.webVapidKey,_this.androidAppId,const DeepCollectionEquality().hash(_this.additionalProperties));
}

@override
String toString() {
  final _this = this as PushSettings;
  return 'PushSettings(projectId: ${_this.projectId}, apiKey: ${_this.apiKey}, senderId: ${_this.senderId}, webAppId: ${_this.webAppId}, webVapidKey: ${_this.webVapidKey}, androidAppId: ${_this.androidAppId}, additionalProperties: ${_this.additionalProperties})';
}


}

/// @nodoc
abstract mixin class $PushSettingsCopyWith<$Res>  {
  factory $PushSettingsCopyWith(PushSettings value, $Res Function(PushSettings) _then) = _$PushSettingsCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: "project_id", required: true, disallowNullValue: true) String projectId,@JsonKey(name: "api_key", required: true, disallowNullValue: true) String apiKey,@JsonKey(name: "sender_id", required: true, disallowNullValue: true) String senderId,@JsonKey(name: "web_app_id", required: true, disallowNullValue: true) String webAppId,@JsonKey(name: "web_vapid_key", required: true, disallowNullValue: true) String webVapidKey,@JsonKey(name: "android_app_id", required: true, disallowNullValue: true) String androidAppId,@JsonKey(readValue: PushSettings._extras, fromJson: PushSettings._readExtras, includeToJson: false) Map<String, Object?> additionalProperties
});




}
/// @nodoc
class _$PushSettingsCopyWithImpl<$Res>
    implements $PushSettingsCopyWith<$Res> {
  _$PushSettingsCopyWithImpl(this._self, this._then);

  final PushSettings _self;
  final $Res Function(PushSettings) _then;

/// Create a copy of PushSettings
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? projectId = null,Object? apiKey = null,Object? senderId = null,Object? webAppId = null,Object? webVapidKey = null,Object? androidAppId = null,Object? additionalProperties = null,}) {
  return _then(PushSettings(
projectId: null == projectId ? _self.projectId : projectId // ignore: cast_nullable_to_non_nullable
as String,apiKey: null == apiKey ? _self.apiKey : apiKey // ignore: cast_nullable_to_non_nullable
as String,senderId: null == senderId ? _self.senderId : senderId // ignore: cast_nullable_to_non_nullable
as String,webAppId: null == webAppId ? _self.webAppId : webAppId // ignore: cast_nullable_to_non_nullable
as String,webVapidKey: null == webVapidKey ? _self.webVapidKey : webVapidKey // ignore: cast_nullable_to_non_nullable
as String,androidAppId: null == androidAppId ? _self.androidAppId : androidAppId // ignore: cast_nullable_to_non_nullable
as String,additionalProperties: null == additionalProperties ? _self.additionalProperties : additionalProperties // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}

}


/// Adds pattern-matching-related methods to [PushSettings].
extension PushSettingsPatterns on PushSettings {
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
