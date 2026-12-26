import 'package:cgg_api/generated/exports.dart';
import 'package:flutter/foundation.dart';

import '../../data/api_exception.dart';
import '../../data/customer_repository.dart';
import '../../data/invoice_repository.dart';
import '../core/calendar.dart';
import '../core/load_status.dart';
import '../core/safe_change_notifier.dart';

typedef BillableMonth = ({
  DateTime month,
  List<BillableAppointment> appointments,
});

class BillableAppointmentsViewModel extends ChangeNotifier
    with SafeChangeNotifier {
  BillableAppointmentsViewModel(
    this._customerId,
    this._invoices,
    this._customers,
  );

  final String _customerId;
  final InvoiceRepository _invoices;
  final CustomerRepository _customers;

  LoadStatus _status = LoadStatus.loading;
  ApiFailure _failure = ApiFailure.server;
  ApiException? _error;
  String _customerName = '';
  List<BillableAppointment> _appointments = const [];
  final _excludedIds = <String>{};
  bool _saving = false;

  LoadStatus get status => _status;
  ApiFailure get failure => _failure;
  ApiException? get error => _error;
  String get customerName => _customerName;
  List<BillableAppointment> get appointments => _appointments;
  bool get saving => _saving;

  List<BillableAppointment> get _selected => [
    for (final appointment in _appointments)
      if (isSelected(appointment.appointmentId)) appointment,
  ];

  int get selectedCount => _selected.length;

  Money? get selectedTotal {
    final selected = _selected;
    final currencies = {
      for (final appointment in selected.isEmpty ? _appointments : selected)
        appointment.amount.currency,
    };
    if (currencies.length != 1) {
      return null;
    }
    return Money(
      amountMinor: selected.fold(
        0,
        (sum, appointment) => sum + appointment.amount.amountMinor,
      ),
      currency: currencies.single,
    );
  }

  bool get canCreate =>
      _status == LoadStatus.loaded && !_saving && selectedCount > 0;

  List<BillableMonth> get months {
    final months = <BillableMonth>[];
    for (final appointment in _appointments) {
      final month = monthStart(DateTime.parse(appointment.serviceDate));
      if (months.isEmpty || months.last.month != month) {
        months.add((month: month, appointments: []));
      }
      months.last.appointments.add(appointment);
    }
    return months;
  }

  bool isSelected(String appointmentId) =>
      !_excludedIds.contains(appointmentId);

  void setSelected(String appointmentId, {required bool selected}) {
    if (_saving) {
      return;
    }
    if (selected) {
      _excludedIds.remove(appointmentId);
    } else {
      _excludedIds.add(appointmentId);
    }
    notifyListeners();
  }

  Future<void> load() async {
    _status = LoadStatus.loading;
    notifyListeners();
    await _fetch();
    notifyListeners();
  }

  Future<Invoice?> create() async {
    if (!canCreate) {
      return null;
    }
    _saving = true;
    _error = null;
    notifyListeners();
    try {
      return await _invoices.generate(
        InvoiceGenerateInput(
          customerId: _customerId,
          appointmentIds: [
            for (final appointment in _selected) appointment.appointmentId,
          ],
        ),
      );
    } on ApiException catch (error) {
      _error = error;
      if (error.code == ProblemCode.appointmentNotBillable) {
        await _fetch();
      }
      _saving = false;
      notifyListeners();
      return null;
    }
  }

  Future<void> _fetch() async {
    try {
      _appointments = await _invoices.billableAppointments(_customerId);
      _customerName = (await _customers.get(_customerId)).name;
      _status = LoadStatus.loaded;
    } on ApiException catch (error) {
      _failure = error.failure;
      _status = LoadStatus.error;
    }
  }
}
