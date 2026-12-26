import 'appointment_editor_view_model.dart';

class DogPickerLink {
  AppointmentEditorViewModel? _editor;

  AppointmentEditorViewModel? get editor => _editor;

  void attach(AppointmentEditorViewModel editor) => _editor = editor;

  void detach(AppointmentEditorViewModel editor) {
    if (identical(_editor, editor)) {
      _editor = null;
    }
  }
}
