import 'package:cgg_api/generated/exports.dart';
import 'package:flutter/foundation.dart';

import '../../data/api_exception.dart';
import '../../data/customer_repository.dart';
import '../../data/invoice_repository.dart';
import '../../data/session_edits.dart';
import '../core/calendar.dart';
import '../core/load_status.dart';
import '../core/safe_change_notifier.dart';
import 'invoice_paths.dart';

typedef BillableMonth = ({
  DateTime month,
  List<BillableAppointment> appointments,
});

class BillableAppointmentsViewModel extends ChangeNotifier
    with SafeChangeNotifier {
  BillableAppointmentsViewModel(
    this._customerId,
    this._invoices,
    this._customers, {
    required this._edits,
  }) {
    if (_edits.take(_editsName) case {'excluded': final List<Object?> ids}
        when ids.every((id) => id is String)) {
      _excludedIds.addAll(ids.cast<String>());
    }
    _edits.register(
      _editsName,
      _selection,
      address: billableCustomerPath(_customerId),
      returnTo: false,
    );
  }

  final String _customerId;
  final InvoiceRepository _invoices;
  final CustomerRepository _customers;
  final SessionEdits _edits;

  LoadStatus _status = LoadStatus.loading;
  ApiFailure _failure = ApiFailure.server;
  ApiFailure? _reloadFailure;
  Future<void>? _reload;
  ApiException? _error;
  String _customerName = '';
  List<BillableAppointment> _appointments = const [];
  final _excludedIds = <String>{};
  bool _saving = false;
  bool _created = false;

  LoadStatus get status => _status;
  ApiFailure get failure => _failure;
  ApiFailure? get reloadFailure => _reloadFailure;
  ApiException? get error => _error;
  String get customerName => _customerName;
  List<BillableAppointment> get appointments => _appointments;
  bool get saving => _saving;
  String get _editsName => 'new-invoice:$_customerId';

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
      _status == LoadStatus.loaded &&
      !_saving &&
      selectedCount > 0 &&
      selectedTotal != null;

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
    _error = null;
    notifyListeners();
  }

  Map<String, Object?>? _selection() {
    if (_created || _excludedIds.isEmpty) {
      return null;
    }
    return {'excluded': _excludedIds.toList()};
  }

  @override
  void dispose() {
    _edits.unregister(_editsName, _selection);
    super.dispose();
  }

  Future<void> load() {
    _status = LoadStatus.loading;
    notifyListeners();
    return refresh();
  }

  Future<void> refresh() {
    if (_saving) {
      return Future.value();
    }
    return _reload ??= _refreshOnce().whenComplete(() => _reload = null);
  }

  Future<Invoice?> create() async {
    final total = selectedTotal;
    if (total == null || !canCreate) {
      return null;
    }
    _saving = true;
    _error = null;
    notifyListeners();
    try {
      final invoice = await _invoices.generate(
        InvoiceGenerateInput(
          customerId: _customerId,
          appointmentIds: [
            for (final appointment in _selected) appointment.appointmentId,
          ],
          expectedTotal: total,
        ),
      );
      _created = true;
      return invoice;
    } on ApiException catch (error) {
      _error = error;
      await _reloadAfter(error);
      _saving = false;
      notifyListeners();
      return null;
    }
  }

  Future<void> _reloadAfter(ApiException error) async {
    final refused =
        error.code == ProblemCode.appointmentNotBillable ||
        error.code == ProblemCode.invoiceTotalChanged;
    if (!refused && error.failure != ApiFailure.network) {
      return;
    }
    await _reload;
    final failure = await _fetch();
    if (failure != null && refused) {
      _fail(failure);
    }
  }

  Future<void> _refreshOnce() async {
    _reloadFailure = null;
    final failure = await _fetch();
    if (failure != null && _status == LoadStatus.loaded) {
      _reloadFailure = failure;
    } else if (failure != null) {
      _fail(failure);
    }
    notifyListeners();
  }

  void _fail(ApiFailure failure) {
    _failure = failure;
    _status = LoadStatus.error;
  }

  Future<ApiFailure?> _fetch() async {
    try {
      _appointments = await _invoices.billableAppointments(_customerId);
      _customerName = (await _customers.get(_customerId)).name;
      _status = LoadStatus.loaded;
      return null;
    } on ApiException catch (error) {
      return error.failure;
    }
  }
}
