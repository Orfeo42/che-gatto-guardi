import 'dart:convert';

enum PushAction {
  done('done'),
  noShow('no-show');

  const PushAction(this.id);

  final String id;

  static PushAction? byId(String? id) =>
      values.where((action) => action.id == id).firstOrNull;
}

/// The data message sent by the backend, with texts already localized.
class PushMessage {
  const PushMessage._(this._data);

  static const _kindKey = 'kind';
  static const _kinds = {'appointment_overdue', 'appointment_reminder'};
  static const _appointmentIdKey = 'appointment_id';
  static const _titleKey = 'title';
  static const _bodyKey = 'body';
  static const _doneLabelKey = 'done_label';
  static const _noShowLabelKey = 'no_show_label';
  static const _doneMessageKey = 'done_message';
  static const _noShowMessageKey = 'no_show_message';
  static const _changedMessageKey = 'changed_message';
  static const _notStartedMessageKey = 'not_started_message';
  static const _failedMessageKey = 'failed_message';
  static const _keys = [
    _kindKey,
    _appointmentIdKey,
    _titleKey,
    _bodyKey,
    _doneLabelKey,
    _noShowLabelKey,
    _doneMessageKey,
    _noShowMessageKey,
    _changedMessageKey,
    _notStartedMessageKey,
    _failedMessageKey,
  ];

  static final _uuid = RegExp(
    r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  /// Returns null for a message of another kind, with a missing field or with
  /// an appointment id that is not a UUID.
  static PushMessage? fromData(Map<String, Object?> data) {
    final fields = <String, String>{};
    for (final key in _keys) {
      final value = data[key];
      if (value is! String) {
        return null;
      }
      fields[key] = value;
    }
    if (!_kinds.contains(fields[_kindKey]) ||
        !_uuid.hasMatch(fields[_appointmentIdKey]!)) {
      return null;
    }
    return PushMessage._(fields);
  }

  static PushMessage? decode(String? payload) {
    if (payload == null) {
      return null;
    }
    try {
      final data = jsonDecode(payload);
      return data is Map<String, Object?> ? fromData(data) : null;
    } on FormatException {
      return null;
    }
  }

  final Map<String, String> _data;

  String get appointmentId => _data[_appointmentIdKey]!;
  String get title => _data[_titleKey]!;
  String get body => _data[_bodyKey]!;
  String get doneLabel => _data[_doneLabelKey]!;
  String get noShowLabel => _data[_noShowLabelKey]!;
  String get doneMessage => _data[_doneMessageKey]!;
  String get noShowMessage => _data[_noShowMessageKey]!;
  String get changedMessage => _data[_changedMessageKey]!;
  String get notStartedMessage => _data[_notStartedMessageKey]!;
  String get failedMessage => _data[_failedMessageKey]!;

  String encode() => jsonEncode(_data);
}
