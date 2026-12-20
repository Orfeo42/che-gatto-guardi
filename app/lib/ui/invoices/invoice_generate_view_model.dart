import 'package:cgg_api/generated/exports.dart';
import 'package:flutter/foundation.dart';

import '../../data/api_exception.dart';
import '../../data/invoice_repository.dart';
import '../core/calendar.dart';
import '../core/money.dart';
import '../core/safe_change_notifier.dart';

enum PeriodMode { month, range }

class InvoiceGenerateViewModel extends ChangeNotifier with SafeChangeNotifier {
  InvoiceGenerateViewModel(this._invoices, {DateTime? today})
    : _month = addMonths(today ?? DateTime.now(), -1) {
    _rangeFrom = _month;
    _rangeTo = monthEnd(_month);
  }

  final InvoiceRepository _invoices;

  Customer? _customer;
  PeriodMode _mode = PeriodMode.month;
  DateTime _month;
  late DateTime _rangeFrom;
  late DateTime _rangeTo;
  bool _generating = false;
  ApiException? _error;

  Customer? get customer => _customer;
  PeriodMode get mode => _mode;
  DateTime get month => _month;
  bool get generating => _generating;
  ApiException? get error => _error;

  DateTime get periodFrom => _mode == PeriodMode.month ? _month : _rangeFrom;

  DateTime get periodTo =>
      _mode == PeriodMode.month ? monthEnd(_month) : _rangeTo;

  bool get periodInverted => periodTo.isBefore(periodFrom);

  bool get canGenerate => _customer != null && !_generating && !periodInverted;

  void setCustomer(Customer customer) {
    _customer = customer;
    notifyListeners();
  }

  void setMode(PeriodMode mode) {
    _mode = mode;
    notifyListeners();
  }

  void previousMonth() {
    _month = addMonths(_month, -1);
    notifyListeners();
  }

  void nextMonth() {
    _month = addMonths(_month, 1);
    notifyListeners();
  }

  void setRangeFrom(DateTime date) {
    _rangeFrom = dayStart(date);
    notifyListeners();
  }

  void setRangeTo(DateTime date) {
    _rangeTo = dayStart(date);
    notifyListeners();
  }

  Future<Invoice?> generate() async {
    _generating = true;
    _error = null;
    notifyListeners();
    try {
      final invoice = await _invoices.generate(
        InvoiceGenerateInput(
          customerId: _customer!.id,
          periodFrom: formatApiDate(periodFrom),
          periodTo: formatApiDate(periodTo),
        ),
      );
      _generating = false;
      notifyListeners();
      return invoice;
    } on ApiException catch (error) {
      _generating = false;
      _error = error;
      notifyListeners();
      return null;
    }
  }
}
