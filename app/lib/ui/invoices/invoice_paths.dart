import '../destination.dart';

final String invoicesPath = Destination.invoices.path;
const String invoiceIdParameter = 'invoiceId';

String invoicePath(String id) => '$invoicesPath/$id';
