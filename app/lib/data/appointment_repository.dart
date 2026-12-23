import 'package:cgg_api/generated/exports.dart';

import 'api_exception.dart';
import 'paging.dart';

abstract class AppointmentRepository {
  Future<List<Appointment>> list({
    DateTime? from,
    DateTime? to,
    String? userId,
    AppointmentStatus? status,
    String? customerId,
  });
  Future<Appointment> get(String id);
  Future<Appointment> create(AppointmentInput input);
  Future<Appointment> update(String id, AppointmentInput input);
  Future<Appointment> cancel(String id);
  Future<Appointment> done(String id);
  Future<Appointment> noShow(String id);
  Future<Appointment> reopen(String id);
  Future<AppointmentPreview> preview(AppointmentPreviewInput input);
}

class ApiAppointmentRepository implements AppointmentRepository {
  ApiAppointmentRepository(this._client);

  final AppointmentsClient _client;

  @override
  Future<List<Appointment>> list({
    DateTime? from,
    DateTime? to,
    String? userId,
    AppointmentStatus? status,
    String? customerId,
  }) async {
    try {
      final appointments = <Appointment>[];
      while (true) {
        final page = await _client.listAppointments(
          limit: maxPageSize,
          offset: appointments.length,
          from: from?.toUtc().toIso8601String(),
          to: to?.toUtc().toIso8601String(),
          userId: userId,
          status: status,
          customerId: customerId,
        );
        appointments.addAll(page.items);
        if (page.items.isEmpty || appointments.length >= page.total) {
          return appointments;
        }
      }
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<Appointment> get(String id) async {
    try {
      return await _client.getAppointment(appointmentId: id);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<Appointment> create(AppointmentInput input) async {
    try {
      return await _client.createAppointment(body: input);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<Appointment> update(String id, AppointmentInput input) async {
    try {
      return await _client.updateAppointment(appointmentId: id, body: input);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<Appointment> cancel(String id) async {
    try {
      return await _client.cancelAppointment(appointmentId: id);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<Appointment> done(String id) async {
    try {
      return await _client.markAppointmentDone(appointmentId: id);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<Appointment> noShow(String id) async {
    try {
      return await _client.markAppointmentNoShow(appointmentId: id);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<Appointment> reopen(String id) async {
    try {
      return await _client.reopenAppointment(appointmentId: id);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<AppointmentPreview> preview(AppointmentPreviewInput input) async {
    try {
      return await _client.previewAppointment(body: input);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }
}
