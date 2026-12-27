import '../agenda/agenda_paths.dart' show newSegment;
import '../destination.dart';

final String invoicesPath = Destination.invoices.path;
const String invoiceIdParameter = 'invoiceId';

final String newInvoicePath = '$invoicesPath/$newSegment';

String invoicePath(String id) => '$invoicesPath/$id';

String billableCustomerPath(String customerId) => '$newInvoicePath/$customerId';
