import 'package:cgg_api/generated/exports.dart';
import 'package:flutter/foundation.dart';

import '../../data/api_exception.dart';
import '../../data/customer_repository.dart';
import '../../data/invoice_repository.dart';
import '../../data/session_edits.dart';
import '../core/load_status.dart';
import '../core/safe_change_notifier.dart';

const _editsName = 'invoices';

class InvoiceListViewModel extends ChangeNotifier with SafeChangeNotifier {
  InvoiceListViewModel(this._invoices, this._customers, {this._edits}) {
    _restore(_edits?.take(_editsName));
    _edits?.register(_editsName, _filters);
  }

  final SessionEdits? _edits;

  final InvoiceRepository _invoices;
  final CustomerRepository _customers;

  LoadStatus _status = LoadStatus.loading;
  ApiFailure _failure = ApiFailure.server;
  ApiFailure? _reloadFailure;
  InvoiceStatus? _statusFilter;
  Customer? _customerFilter;
  List<Invoice> _invoiceList = const [];
  final _customerNames = <String, String>{};
  int _generation = 0;

  LoadStatus get status => _status;
  ApiFailure get failure => _failure;
  ApiFailure? get reloadFailure => _reloadFailure;
  InvoiceStatus? get statusFilter => _statusFilter;
  Customer? get customerFilter => _customerFilter;
  List<Invoice> get invoices => _invoiceList;

  String customerName(String customerId) =>
      _customerNames[customerId] ?? customerId;

  /// The filters to come back to after a login, null for none.
  Map<String, Object?>? _filters() {
    if (_statusFilter == null && _customerFilter == null) {
      return null;
    }
    return {
      'status': _statusFilter?.name,
      'customer': _customerFilter?.toJson(),
    };
  }

  void _restore(Map<String, Object?>? filters) {
    if (filters case {
      'status': final String? statusName,
      'customer': final Map<String, Object?>? customer,
    }) {
      _statusFilter = InvoiceStatus.values
          .where((status) => status.name == statusName)
          .firstOrNull;
      if (customer case {
        'id': final String id,
        'name': final String name,
        'phone': final String? phone,
        'email': final String? email,
        'notes': final String? notes,
      }) {
        _customerFilter = Customer(
          id: id,
          name: name,
          phone: phone,
          email: email,
          notes: notes,
        );
      }
    }
  }

  @override
  void dispose() {
    _edits?.unregister(_editsName, _filters);
    super.dispose();
  }

  Future<void> load() async {
    _status = LoadStatus.loading;
    notifyListeners();
    await _fetch();
  }

  Future<void> refresh() => _fetch();

  Future<void> setStatusFilter(InvoiceStatus? status) {
    _statusFilter = status;
    return load();
  }

  Future<void> setCustomerFilter(Customer? customer) {
    _customerFilter = customer;
    return load();
  }

  Future<void> _fetch() async {
    final generation = ++_generation;
    _reloadFailure = null;
    try {
      final invoices = await _invoices.list(
        customerId: _customerFilter?.id,
        status: _statusFilter,
      );
      final missingIds = {
        for (final invoice in invoices)
          if (!_customerNames.containsKey(invoice.customerId))
            invoice.customerId,
      };
      final names = <String, String>{};
      await Future.wait([
        for (final customerId in missingIds)
          _customers
              .get(customerId)
              .then((customer) => names[customerId] = customer.name)
              .catchError((Object _) => customerId),
      ]);
      if (generation != _generation) {
        return;
      }
      _customerNames.addAll(names);
      _invoiceList = [...invoices]
        ..sort((a, b) {
          final byPeriod = b.periodFrom.compareTo(a.periodFrom);
          return byPeriod != 0 ? byPeriod : b.createdAt.compareTo(a.createdAt);
        });
      _status = LoadStatus.loaded;
    } on ApiException catch (error) {
      if (generation != _generation) {
        return;
      }
      if (_status == LoadStatus.loaded) {
        _reloadFailure = error.failure;
      } else {
        _failure = error.failure;
        _status = LoadStatus.error;
      }
    }
    notifyListeners();
  }
}
