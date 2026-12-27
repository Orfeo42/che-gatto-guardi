import 'package:cgg_api/generated/exports.dart';

import 'api_exception.dart';
import 'paging.dart';

abstract class InvoiceRepository {
  Future<List<Invoice>> list({String? customerId, InvoiceStatus? status});
  Future<Invoice> get(String id);
  Future<List<BillableCustomer>> billableCustomers();
  Future<List<BillableAppointment>> billableAppointments(String customerId);
  Future<Invoice> generate(InvoiceGenerateInput input);
  Future<Invoice> update(String id, InvoiceUpdateInput input);
  Future<Invoice> send(String id);
  Future<Invoice> pay(String id);
  Future<void> delete(String id);
  Future<Invoice> deleteRow(String id, String rowId);
}

class ApiInvoiceRepository implements InvoiceRepository {
  ApiInvoiceRepository(this._client);

  final InvoicesClient _client;

  @override
  Future<List<Invoice>> list({
    String? customerId,
    InvoiceStatus? status,
  }) async {
    try {
      final invoices = <Invoice>[];
      while (true) {
        final page = await _client.listInvoices(
          limit: maxPageSize,
          offset: invoices.length,
          customerId: customerId,
          status: status,
        );
        invoices.addAll(page.items);
        if (page.items.isEmpty || invoices.length >= page.total) {
          return invoices;
        }
      }
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<Invoice> get(String id) async {
    try {
      return await _client.getInvoice(invoiceId: id);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<List<BillableCustomer>> billableCustomers() async {
    try {
      return (await _client.listBillableCustomers()).items;
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<List<BillableAppointment>> billableAppointments(
    String customerId,
  ) async {
    try {
      final list = await _client.listBillableAppointments(
        customerId: customerId,
      );
      return list.items;
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<Invoice> generate(InvoiceGenerateInput input) async {
    try {
      return await _client.generateInvoice(body: input);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<Invoice> update(String id, InvoiceUpdateInput input) async {
    try {
      return await _client.updateInvoice(invoiceId: id, body: input);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<Invoice> send(String id) async {
    try {
      return await _client.sendInvoice(invoiceId: id);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<Invoice> pay(String id) async {
    try {
      return await _client.payInvoice(invoiceId: id);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<void> delete(String id) async {
    try {
      await _client.deleteInvoice(invoiceId: id);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<Invoice> deleteRow(String id, String rowId) async {
    try {
      return await _client.deleteInvoiceRow(invoiceId: id, rowId: rowId);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }
}
