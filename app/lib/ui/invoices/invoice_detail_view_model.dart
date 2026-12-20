import 'package:cgg_api/generated/exports.dart';
import 'package:flutter/foundation.dart';

import '../../data/api_exception.dart';
import '../../data/customer_repository.dart';
import '../../data/dog_repository.dart';
import '../../data/invoice_repository.dart';
import '../core/load_status.dart';
import '../core/safe_change_notifier.dart';

class InvoiceDetailViewModel extends ChangeNotifier with SafeChangeNotifier {
  InvoiceDetailViewModel(
    this.invoiceId,
    this._invoices,
    this._customers,
    this._dogs,
  );

  final String invoiceId;
  final InvoiceRepository _invoices;
  final CustomerRepository _customers;
  final DogRepository _dogs;

  LoadStatus _status = LoadStatus.loading;
  ApiFailure _failure = ApiFailure.server;
  Invoice? _invoice;
  String _customerName = '';
  final _dogNames = <String, String>{};

  LoadStatus get status => _status;
  ApiFailure get failure => _failure;
  Invoice? get invoice => _invoice;
  String get customerName => _customerName;

  bool get isDraft => _invoice!.status == InvoiceStatus.draft;
  bool get canRemoveRow => isDraft && _invoice!.rows.length > 1;

  String dogName(String dogId) => _dogNames[dogId] ?? dogId;

  Future<void> load() async {
    _status = LoadStatus.loading;
    notifyListeners();
    try {
      final invoice = await _invoices.get(invoiceId);
      final customer = await _customers.get(invoice.customerId);
      final names = <String, String>{};
      for (final row in invoice.rows) {
        if (!_dogNames.containsKey(row.dogId) &&
            !names.containsKey(row.dogId)) {
          names[row.dogId] = (await _dogs.get(row.dogId)).name;
        }
      }
      _invoice = invoice;
      _customerName = customer.name;
      _dogNames.addAll(names);
      _status = LoadStatus.loaded;
    } on ApiException catch (error) {
      _failure = error.failure;
      _status = LoadStatus.error;
    }
    notifyListeners();
  }

  Future<void> setRowDiscount(String rowId, int amountMinor) => _change(
    _invoices.update(
      invoiceId,
      InvoiceUpdateInput(
        rowDiscounts: [
          RowDiscountInput(
            rowId: rowId,
            discount: Money(
              amountMinor: amountMinor,
              currency: _invoice!.total.currency,
            ),
          ),
        ],
      ),
    ),
  );

  Future<void> updateGlobalDiscount(InvoiceUpdateInput input) =>
      _change(_invoices.update(invoiceId, input));

  Future<void> removeRow(String rowId) =>
      _change(_invoices.deleteRow(invoiceId, rowId));

  Future<void> send() => _change(_invoices.send(invoiceId));

  Future<void> pay() => _change(_invoices.pay(invoiceId));

  Future<void> delete() => _invoices.delete(invoiceId);

  Future<void> _change(Future<Invoice> request) async {
    _invoice = await request;
    notifyListeners();
  }
}
