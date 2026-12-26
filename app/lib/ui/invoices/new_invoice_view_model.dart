import 'package:cgg_api/generated/exports.dart';
import 'package:flutter/foundation.dart';

import '../../data/api_exception.dart';
import '../../data/invoice_repository.dart';
import '../core/load_status.dart';
import '../core/safe_change_notifier.dart';

class NewInvoiceViewModel extends ChangeNotifier with SafeChangeNotifier {
  NewInvoiceViewModel(this._invoices);

  final InvoiceRepository _invoices;

  LoadStatus _status = LoadStatus.loading;
  ApiFailure _failure = ApiFailure.server;
  ApiFailure? _reloadFailure;
  List<BillableCustomer> _customers = const [];
  Future<void>? _reload;

  LoadStatus get status => _status;
  ApiFailure get failure => _failure;
  ApiFailure? get reloadFailure => _reloadFailure;
  List<BillableCustomer> get customers => _customers;

  Future<void> load() {
    _status = LoadStatus.loading;
    notifyListeners();
    return refresh();
  }

  Future<void> refresh() =>
      _reload ??= _refreshOnce().whenComplete(() => _reload = null);

  Future<void> _refreshOnce() async {
    _reloadFailure = null;
    try {
      _customers = await _invoices.billableCustomers();
      _status = LoadStatus.loaded;
    } on ApiException catch (error) {
      _keepFailure(error.failure);
    }
    notifyListeners();
  }

  void _keepFailure(ApiFailure failure) {
    if (_status == LoadStatus.loaded) {
      _reloadFailure = failure;
      return;
    }
    _failure = failure;
    _status = LoadStatus.error;
  }
}
