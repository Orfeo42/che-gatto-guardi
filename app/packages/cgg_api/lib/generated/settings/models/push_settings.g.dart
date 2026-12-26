// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'push_settings.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PushSettings _$PushSettingsFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const [
      'project_id',
      'api_key',
      'sender_id',
      'web_app_id',
      'web_vapid_key',
      'android_app_id',
    ],
    disallowNullValues: const [
      'project_id',
      'api_key',
      'sender_id',
      'web_app_id',
      'web_vapid_key',
      'android_app_id',
    ],
  );
  return PushSettings(
    projectId: json['project_id'] as String,
    apiKey: json['api_key'] as String,
    senderId: json['sender_id'] as String,
    webAppId: json['web_app_id'] as String,
    webVapidKey: json['web_vapid_key'] as String,
    androidAppId: json['android_app_id'] as String,
    additionalProperties:
        PushSettings._extras(json, 'additionalProperties') == null
        ? const {}
        : PushSettings._readExtras(
            PushSettings._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PushSettingsToJson(PushSettings instance) =>
    <String, dynamic>{
      'project_id': instance.projectId,
      'api_key': instance.apiKey,
      'sender_id': instance.senderId,
      'web_app_id': instance.webAppId,
      'web_vapid_key': instance.webVapidKey,
      'android_app_id': instance.androidAppId,
    };
