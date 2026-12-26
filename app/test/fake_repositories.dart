import 'dart:async';
import 'dart:typed_data';

import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/address_repository.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/data/appointment_repository.dart';
import 'package:che_gatto_guardi/data/customer_repository.dart';
import 'package:che_gatto_guardi/data/data_changes.dart';
import 'package:che_gatto_guardi/data/dog_repository.dart';
import 'package:che_gatto_guardi/data/invoice_repository.dart';
import 'package:che_gatto_guardi/data/paging.dart';
import 'package:che_gatto_guardi/data/price_repository.dart';
import 'package:che_gatto_guardi/data/repositories.dart';
import 'package:che_gatto_guardi/data/service_repository.dart';
import 'package:che_gatto_guardi/data/session_edits.dart';

import 'fake_push.dart';
import 'fake_settings_repository.dart';
import 'fake_user_repository.dart';

const customerId = 'customer-1';
const secondCustomerId = 'customer-2';
const dogId = 'dog-1';
const serviceId = 'service-1';
const priceId = 'price-1';
const photoUrl = 'http://localhost/photo.jpg';

const customerOne = Customer(
  id: customerId,
  name: 'Mario Rossi',
  phone: '3331234567',
  email: 'mario@example.com',
  notes: 'Ring twice',
);
const customerTwo = Customer(
  id: secondCustomerId,
  name: 'Anna Verdi',
  phone: null,
  email: null,
  notes: null,
);
const defaultAddress = CustomerAddress(
  id: 'address-1',
  customerId: customerId,
  label: 'Home',
  street: 'Via Roma 1',
  city: 'Milano',
  zip: '20100',
  notes: null,
  isDefault: true,
);
const otherAddress = CustomerAddress(
  id: 'address-2',
  customerId: customerId,
  label: 'Office',
  street: 'Via Po 2',
  city: 'Torino',
  zip: '10100',
  notes: null,
  isDefault: false,
);
const dogOne = Dog(
  id: dogId,
  customerId: customerId,
  name: 'Rex',
  breed: 'Labrador',
  notes: null,
  photoUrl: photoUrl,
);
const dogWithoutPhoto = Dog(
  id: 'dog-2',
  customerId: customerId,
  name: 'Luna',
  breed: null,
  notes: null,
  photoUrl: null,
);
const dogOneResult = DogSearchResult(dog: dogOne, customerName: 'Mario Rossi');
const dogWithoutPhotoResult = DogSearchResult(
  dog: dogWithoutPhoto,
  customerName: 'Mario Rossi',
);
const defaultBillingStepMinutes = 15;
const previewPriceMinor = 500;
const previewQty = '2';
const previewGrossMinor = 1000;
const walkDefaultPriceMinor = 500;
const boardingDefaultPriceMinor = 3000;
const firstStopPriceMinor = 1250;
const secondStopPriceMinor = 2000;
const walkService = Service(
  id: serviceId,
  name: 'Walk',
  pricing: ServicePricing.hourly,
  billingStepMinutes: defaultBillingStepMinutes,
  defaultPrice: Money(amountMinor: walkDefaultPriceMinor, currency: 'EUR'),
);
const boardingService = Service(
  id: 'service-2',
  name: 'Boarding',
  pricing: ServicePricing.daily,
  billingStepMinutes: defaultBillingStepMinutes,
  defaultPrice: Money(amountMinor: boardingDefaultPriceMinor, currency: 'EUR'),
);
const walkPrice = DogPrice(
  id: priceId,
  dogId: dogId,
  serviceId: serviceId,
  price: Money(amountMinor: 1250, currency: 'EUR'),
  validFrom: '2026-01-15',
);
const laterWalkPrice = DogPrice(
  id: 'price-2',
  dogId: dogId,
  serviceId: serviceId,
  price: Money(amountMinor: 1500, currency: 'EUR'),
  validFrom: '2026-06-01',
);

class FakeCustomerRepository implements CustomerRepository {
  List<Customer> customers = [customerOne, customerTwo];
  int total = 2;
  ApiFailure? failure;
  final queries = <String?>[];
  final offsets = <int>[];
  final limits = <int>[];
  final fetched = <String>[];
  final created = <CustomerInput>[];
  final updated = <CustomerInput>[];
  final deleted = <String>[];

  void _check() {
    if (failure != null) {
      throw ApiException(failure!);
    }
  }

  @override
  Future<CustomerList> list({
    String? query,
    int offset = 0,
    int limit = customerPageSize,
  }) async {
    queries.add(query);
    offsets.add(offset);
    limits.add(limit);
    _check();
    return CustomerList(items: customers, total: total);
  }

  @override
  Future<Customer> get(String id) async {
    _check();
    fetched.add(id);
    return customers.firstWhere(
      (customer) => customer.id == id,
      orElse: () => customerOne,
    );
  }

  @override
  Future<Customer> create(CustomerInput input) async {
    _check();
    created.add(input);
    return Customer(
      id: 'new-customer',
      name: input.name,
      phone: input.phone,
      email: input.email,
      notes: input.notes,
    );
  }

  @override
  Future<Customer> update(String id, CustomerInput input) async {
    _check();
    updated.add(input);
    return customerOne;
  }

  @override
  Future<void> delete(String id) async {
    _check();
    deleted.add(id);
  }
}

class FakeAddressRepository implements AddressRepository {
  List<CustomerAddress> addresses = [defaultAddress, otherAddress];
  Map<String, List<CustomerAddress>> addressesByCustomer = {};
  final listed = <String>[];
  Completer<void>? listGate;
  ApiFailure? failure;
  ProblemCode? failureCode;
  final created = <CustomerAddressInput>[];
  final updated = <CustomerAddressInput>[];
  final deleted = <String>[];

  void _check() {
    if (failure != null) {
      throw ApiException(failure!, code: failureCode);
    }
  }

  @override
  Future<List<CustomerAddress>> list(String customerId) async {
    listed.add(customerId);
    await listGate?.future;
    _check();
    return addressesByCustomer[customerId] ?? addresses;
  }

  @override
  Future<CustomerAddress> create(
    String customerId,
    CustomerAddressInput input,
  ) async {
    _check();
    created.add(input);
    return defaultAddress;
  }

  @override
  Future<CustomerAddress> update(
    String customerId,
    String addressId,
    CustomerAddressInput input,
  ) async {
    _check();
    updated.add(input);
    return defaultAddress;
  }

  @override
  Future<void> delete(String customerId, String addressId) async {
    _check();
    deleted.add(addressId);
  }
}

class FakeDogRepository implements DogRepository {
  Dog dog = dogOne;
  List<Dog> dogs = [dogOne, dogWithoutPhoto];
  Map<String, Dog> dogsById = {};
  final fetched = <String>[];
  final listed = <String>[];
  ApiFailure? failure;
  final created = <DogInput>[];
  final updated = <DogInput>[];
  final deleted = <String>[];
  final uploads = <String>[];
  int photoDeletions = 0;
  List<DogSearchResult> searchResults = [dogOneResult, dogWithoutPhotoResult];
  final searches = <({String? query, int offset})>[];
  final searchGates = <Completer<void>>[];

  void _check() {
    if (failure != null) {
      throw ApiException(failure!);
    }
  }

  @override
  Future<List<Dog>> listByCustomer(String customerId) async {
    listed.add(customerId);
    _check();
    return dogs;
  }

  @override
  Future<DogSearchList> search({
    String? query,
    int offset = 0,
    int limit = dogPageSize,
  }) async {
    searches.add((query: query, offset: offset));
    final results = searchResults;
    final answer = failure;
    if (searchGates.isNotEmpty) {
      await searchGates.removeAt(0).future;
    }
    if (answer != null) {
      throw ApiException(answer);
    }
    return DogSearchList(
      items: results.skip(offset).take(limit).toList(),
      total: results.length,
    );
  }

  @override
  Future<Dog> get(String id) async {
    _check();
    fetched.add(id);
    return dogsById[id] ?? dog;
  }

  @override
  Future<Dog> create(String customerId, DogInput input) async {
    _check();
    created.add(input);
    return dogOne;
  }

  @override
  Future<Dog> update(String id, DogInput input) async {
    _check();
    updated.add(input);
    return dog;
  }

  @override
  Future<void> delete(String id) async {
    _check();
    deleted.add(id);
  }

  @override
  Future<Dog> putPhoto(String id, Uint8List bytes, String fileName) async {
    _check();
    uploads.add(fileName);
    return dog;
  }

  @override
  Future<void> deletePhoto(String id) async {
    _check();
    photoDeletions++;
    dog = dogWithoutPhoto;
  }
}

class FakeServiceRepository implements ServiceRepository {
  List<Service> services = [walkService, boardingService];
  ApiFailure? failure;
  ApiFailure? listFailure;
  final created = <ServiceInput>[];
  final updated = <ServiceInput>[];
  final deleted = <String>[];

  void _check() {
    if (failure != null) {
      throw ApiException(failure!);
    }
  }

  @override
  Future<List<Service>> list() async {
    if (listFailure != null) {
      throw ApiException(listFailure!);
    }
    _check();
    return services;
  }

  @override
  Future<Service> create(ServiceInput input) async {
    _check();
    created.add(input);
    return walkService;
  }

  @override
  Future<Service> update(String id, ServiceInput input) async {
    _check();
    updated.add(input);
    return walkService;
  }

  @override
  Future<void> delete(String id) async {
    _check();
    deleted.add(id);
  }
}

class FakePriceRepository implements PriceRepository {
  List<DogPrice> prices = [walkPrice, laterWalkPrice];
  ApiFailure? failure;
  final created = <DogPriceInput>[];
  final deleted = <String>[];

  void _check() {
    if (failure != null) {
      throw ApiException(failure!);
    }
  }

  @override
  Future<List<DogPrice>> listByDog(String dogId) async {
    _check();
    return prices;
  }

  @override
  Future<DogPrice> create(String dogId, DogPriceInput input) async {
    _check();
    created.add(input);
    return walkPrice;
  }

  @override
  Future<void> delete(String dogId, String priceId) async {
    _check();
    deleted.add(priceId);
  }
}

const noDiscount = Money(amountMinor: 0, currency: 'EUR');
const routeUrl = 'https://maps.example.com/route';
const firstStop = AppointmentDog(
  dogId: dogId,
  dogName: 'Rex',
  customerId: customerId,
  customerName: 'Mario Rossi',
  address: defaultAddress,
  stopOrder: 1,
  price: Money(amountMinor: firstStopPriceMinor, currency: 'EUR'),
  priceSource: PriceSource.list,
  pricing: ServicePricing.hourly,
  discount: noDiscount,
);
const secondStop = AppointmentDog(
  dogId: 'dog-2',
  dogName: 'Luna',
  customerId: customerId,
  customerName: 'Mario Rossi',
  address: otherAddress,
  stopOrder: 2,
  price: Money(amountMinor: secondStopPriceMinor, currency: 'EUR'),
  priceSource: PriceSource.override,
  pricing: ServicePricing.hourly,
  discount: Money(amountMinor: 300, currency: 'EUR'),
);

Appointment buildAppointment({
  String id = 'appointment-1',
  required DateTime startAt,
  Duration length = const Duration(hours: 1),
  AppointmentStatus status = AppointmentStatus.scheduled,
  String userId = fakeUserId,
  List<AppointmentDog> dogs = const [firstStop],
}) {
  return Appointment(
    id: id,
    startAt: startAt,
    endAt: startAt.add(length),
    serviceId: serviceId,
    userId: userId,
    status: status,
    doneAt: null,
    doneBy: null,
    calendarSyncStatus: CalendarSyncStatus.pending,
    dogs: dogs,
    routeUrl: routeUrl,
  );
}

class AppointmentListCall {
  const AppointmentListCall({
    this.from,
    this.to,
    this.userId,
    this.status,
    this.customerId,
  });

  final DateTime? from;
  final DateTime? to;
  final String? userId;
  final AppointmentStatus? status;
  final String? customerId;
}

class FakeAppointmentRepository implements AppointmentRepository {
  List<Appointment> appointments = [];
  ApiFailure? failure;
  ProblemCode? failureCode;
  ApiFailure? listFailure;
  final listCalls = <AppointmentListCall>[];
  final created = <AppointmentInput>[];
  final updated = <AppointmentInput>[];
  final updatedIds = <String>[];
  final fetchedIds = <String>[];
  final cancelled = <String>[];
  final doneIds = <String>[];

  /// Holds [done] until completed.
  Completer<void>? doneGate;
  final noShowIds = <String>[];
  final reopened = <String>[];
  final previewed = <AppointmentPreviewInput>[];
  final previewGates = <Completer<void>>[];
  ApiFailure? previewFailure;
  int previewAmountMinor = previewPriceMinor;
  PriceSource previewSource = PriceSource.default2;
  ServicePricing previewPricing = ServicePricing.hourly;
  int previewAppliedAmountMinor = previewPriceMinor;
  PriceSource previewAppliedSource = PriceSource.default2;
  ServicePricing previewAppliedPricing = ServicePricing.hourly;
  String previewQuantity = previewQty;
  int previewGross = previewGrossMinor;

  void _check() {
    if (failure != null) {
      throw ApiException(failure!, code: failureCode);
    }
  }

  Appointment _find(String id) {
    _check();
    return appointments.firstWhere(
      (appointment) => appointment.id == id,
      orElse: () => throw const ApiException(ApiFailure.notFound),
    );
  }

  Appointment _setStatus(String id, AppointmentStatus status) {
    final changed = _find(id).copyWith(status: status);
    appointments = [
      for (final appointment in appointments)
        if (appointment.id == id) changed else appointment,
    ];
    return changed;
  }

  @override
  Future<List<Appointment>> list({
    DateTime? from,
    DateTime? to,
    String? userId,
    AppointmentStatus? status,
    String? customerId,
  }) async {
    listCalls.add(
      AppointmentListCall(
        from: from,
        to: to,
        userId: userId,
        status: status,
        customerId: customerId,
      ),
    );
    if (listFailure != null) {
      throw ApiException(listFailure!);
    }
    _check();
    return [
      for (final appointment in appointments)
        if ((userId == null || appointment.userId == userId) &&
            (status == null || appointment.status == status) &&
            (from == null || !appointment.endAt.isBefore(from)) &&
            (to == null || !appointment.startAt.isAfter(to)))
          appointment,
    ];
  }

  @override
  Future<Appointment> get(String id) async {
    fetchedIds.add(id);
    return _find(id);
  }

  @override
  Future<Appointment> create(AppointmentInput input) async {
    _check();
    created.add(input);
    return buildAppointment(startAt: input.startAt);
  }

  @override
  Future<Appointment> update(String id, AppointmentInput input) async {
    _check();
    updatedIds.add(id);
    updated.add(input);
    return _find(id);
  }

  @override
  Future<AppointmentPreview> preview(AppointmentPreviewInput input) async {
    previewed.add(input);
    final failure = previewFailure;
    final quoted = AppliedPrice(
      price: Money(amountMinor: previewAmountMinor, currency: 'EUR'),
      priceSource: previewSource,
      pricing: previewPricing,
    );
    final applied = AppliedPrice(
      price: Money(amountMinor: previewAppliedAmountMinor, currency: 'EUR'),
      priceSource: previewAppliedSource,
      pricing: previewAppliedPricing,
    );
    final quantity = Quantity(previewQuantity);
    final gross = previewGross;
    if (previewGates.isNotEmpty) {
      await previewGates.removeAt(0).future;
    }
    if (failure != null) {
      throw ApiException(failure);
    }
    return AppointmentPreview(
      dogs: [
        for (final dog in input.dogs)
          AppointmentPreviewDog(
            dogId: dog.dogId,
            applied: dog.priceOverride == null
                ? applied
                : AppliedPrice(
                    price: Money(
                      amountMinor: dog.priceOverride!.amountMinor,
                      currency: dog.priceOverride!.currency,
                    ),
                    priceSource: PriceSource.override,
                    pricing: applied.pricing,
                  ),
            withoutOverride: quoted,
            billing: input.endAt == null
                ? null
                : AppointmentPreviewDogBilling(
                    qty: quantity,
                    gross: Money(amountMinor: gross, currency: 'EUR'),
                    total: (dog.discount?.amountMinor ?? 0) > gross
                        ? null
                        : AppointmentPreviewDogBillingTotal(
                            amountMinor:
                                gross - (dog.discount?.amountMinor ?? 0),
                            currency: 'EUR',
                          ),
                  ),
          ),
      ],
    );
  }

  @override
  Future<Appointment> cancel(String id) async {
    cancelled.add(id);
    return _setStatus(id, AppointmentStatus.cancelled);
  }

  @override
  Future<Appointment> done(String id) async {
    doneIds.add(id);
    await doneGate?.future;
    return _setStatus(id, AppointmentStatus.done);
  }

  @override
  Future<Appointment> noShow(String id) async {
    noShowIds.add(id);
    return _setStatus(id, AppointmentStatus.noShow);
  }

  @override
  Future<Appointment> reopen(String id) async {
    reopened.add(id);
    return _setStatus(id, AppointmentStatus.scheduled);
  }
}

const invoiceCurrency = 'EUR';
const firstRowAmountMinor = 2500;
const secondRowAmountMinor = 1250;

Money invoiceMoney(int amountMinor) =>
    Money(amountMinor: amountMinor, currency: invoiceCurrency);

InvoiceRow buildInvoiceRow({
  String id = 'row-1',
  String rowDogId = dogId,
  int amountMinor = firstRowAmountMinor,
  int? discountMinor,
  PriceSource priceSource = PriceSource.list,
}) {
  return InvoiceRow(
    id: id,
    appointmentId: 'appointment-$id',
    dogId: rowDogId,
    serviceDate: '2026-11-10',
    serviceName: 'Walk',
    pricing: ServicePricing.hourly,
    qty: const Quantity('1.25'),
    unitPrice: invoiceMoney(2000),
    priceSource: priceSource,
    discount: discountMinor == null
        ? null
        : InvoiceRowDiscount(
            amountMinor: discountMinor,
            currency: invoiceCurrency,
          ),
    amount: invoiceMoney(amountMinor),
  );
}

Invoice buildInvoice({
  String id = 'invoice-1',
  String invoiceCustomerId = customerId,
  InvoiceStatus status = InvoiceStatus.draft,
  List<InvoiceRow>? rows,
  Discount? discount,
  int discountMinor = 0,
  String? discountReason,
  String periodFrom = '2026-11-01',
  String periodTo = '2026-11-30',
}) {
  final invoiceRows =
      rows ??
      [
        buildInvoiceRow(),
        buildInvoiceRow(
          id: 'row-2',
          rowDogId: 'dog-2',
          amountMinor: secondRowAmountMinor,
        ),
      ];
  final subtotal = invoiceRows.fold<int>(
    0,
    (sum, row) => sum + row.amount.amountMinor,
  );
  return Invoice(
    id: id,
    customerId: invoiceCustomerId,
    periodFrom: periodFrom,
    periodTo: periodTo,
    subtotal: invoiceMoney(subtotal),
    discount: discount,
    discountReason: discountReason,
    total: invoiceMoney(subtotal - discountMinor),
    status: status,
    createdAt: DateTime.utc(2026, 12),
    sentAt: status == InvoiceStatus.draft ? null : DateTime.utc(2026, 12, 2),
    paidAt: status == InvoiceStatus.paid ? DateTime.utc(2026, 12, 3) : null,
    rows: invoiceRows,
  );
}

class InvoiceListCall {
  const InvoiceListCall({this.customerId, this.status});

  final String? customerId;
  final InvoiceStatus? status;
}

BillableCustomer buildBillableCustomer({
  String id = customerId,
  String name = 'Mario Rossi',
  List<String> dogNames = const ['Luna', 'Rex'],
  int appointmentCount = 2,
  String firstServiceDate = '2026-11-12',
  String lastServiceDate = '2026-12-05',
  int? totalMinor = firstRowAmountMinor + secondRowAmountMinor,
}) {
  return BillableCustomer(
    customerId: id,
    customerName: name,
    dogNames: dogNames,
    appointmentCount: appointmentCount,
    firstServiceDate: firstServiceDate,
    lastServiceDate: lastServiceDate,
    total: totalMinor == null
        ? null
        : BillableCustomerTotal(
            amountMinor: totalMinor,
            currency: invoiceCurrency,
          ),
  );
}

BillableAppointment buildBillableAppointment({
  String id = 'appointment-1',
  String serviceDate = '2026-11-12',
  String serviceName = 'Walk',
  List<String> dogNames = const ['Rex'],
  int amountMinor = firstRowAmountMinor,
  String currency = invoiceCurrency,
}) {
  return BillableAppointment(
    appointmentId: id,
    startAt: DateTime.parse('${serviceDate}T09:00:00Z'),
    endAt: DateTime.parse('${serviceDate}T10:00:00Z'),
    serviceDate: serviceDate,
    serviceName: serviceName,
    dogNames: dogNames,
    amount: Money(amountMinor: amountMinor, currency: currency),
  );
}

class FakeInvoiceRepository implements InvoiceRepository {
  List<Invoice> invoices = [];
  List<BillableCustomer> customersToBill = [];
  List<BillableAppointment> appointmentsToBill = [];
  final billableRequests = <String>[];
  int customerRequests = 0;
  Completer<void>? generateGate;
  Invoice? generateResult;
  ApiFailure? failure;
  ApiFailure? listFailure;
  ApiFailure? writeFailure;
  ProblemCode? failureCode;
  final listCalls = <InvoiceListCall>[];
  final generated = <InvoiceGenerateInput>[];
  final updated = <InvoiceUpdateInput>[];
  final sentIds = <String>[];
  final paidIds = <String>[];
  final deleted = <String>[];
  final removedRows = <String>[];
  Completer<void>? sendGate;

  void _check() {
    if (failure != null) {
      throw ApiException(failure!, code: failureCode);
    }
  }

  void _checkWrite() {
    if (writeFailure != null) {
      throw ApiException(writeFailure!, code: failureCode);
    }
  }

  Invoice _find(String id) {
    _check();
    return invoices.firstWhere(
      (invoice) => invoice.id == id,
      orElse: () => throw const ApiException(ApiFailure.notFound),
    );
  }

  Invoice _replace(Invoice changed) {
    invoices = [
      for (final invoice in invoices)
        if (invoice.id == changed.id) changed else invoice,
    ];
    return changed;
  }

  @override
  Future<List<Invoice>> list({
    String? customerId,
    InvoiceStatus? status,
  }) async {
    listCalls.add(InvoiceListCall(customerId: customerId, status: status));
    if (listFailure != null) {
      throw ApiException(listFailure!);
    }
    _check();
    return [
      for (final invoice in invoices)
        if ((customerId == null || invoice.customerId == customerId) &&
            (status == null || invoice.status == status))
          invoice,
    ];
  }

  @override
  Future<Invoice> get(String id) async => _find(id);

  @override
  Future<List<BillableCustomer>> billableCustomers() async {
    customerRequests++;
    _check();
    return customersToBill;
  }

  @override
  Future<List<BillableAppointment>> billableAppointments(
    String customerId,
  ) async {
    billableRequests.add(customerId);
    _check();
    return appointmentsToBill;
  }

  @override
  Future<Invoice> generate(InvoiceGenerateInput input) async {
    generated.add(input);
    await generateGate?.future;
    _check();
    _checkWrite();
    final invoice =
        generateResult ?? buildInvoice(invoiceCustomerId: input.customerId);
    invoices = [...invoices, invoice];
    return invoice;
  }

  @override
  Future<Invoice> update(String id, InvoiceUpdateInput input) async {
    _checkWrite();
    final invoice = _find(id);
    updated.add(input);
    return invoice;
  }

  @override
  Future<Invoice> send(String id) async {
    _checkWrite();
    final invoice = _find(id);
    await sendGate?.future;
    sentIds.add(id);
    return _replace(
      buildInvoice(
        id: id,
        invoiceCustomerId: invoice.customerId,
        status: InvoiceStatus.sent,
        rows: invoice.rows,
      ),
    );
  }

  @override
  Future<Invoice> pay(String id) async {
    _checkWrite();
    final invoice = _find(id);
    paidIds.add(id);
    return _replace(
      buildInvoice(
        id: id,
        invoiceCustomerId: invoice.customerId,
        status: InvoiceStatus.paid,
        rows: invoice.rows,
      ),
    );
  }

  @override
  Future<void> delete(String id) async {
    _checkWrite();
    _find(id);
    deleted.add(id);
    invoices = [
      for (final invoice in invoices)
        if (invoice.id != id) invoice,
    ];
  }

  @override
  Future<Invoice> deleteRow(String id, String rowId) async {
    _checkWrite();
    final invoice = _find(id);
    removedRows.add(rowId);
    return _replace(
      buildInvoice(
        id: id,
        invoiceCustomerId: invoice.customerId,
        rows: [
          for (final row in invoice.rows)
            if (row.id != rowId) row,
        ],
      ),
    );
  }
}

class FakeRepositories {
  SessionEdits edits = SessionEdits(null);
  final dataChanges = DataChanges();
  final customers = FakeCustomerRepository();
  final addresses = FakeAddressRepository();
  final dogs = FakeDogRepository();
  final services = FakeServiceRepository();
  final prices = FakePriceRepository();
  final appointments = FakeAppointmentRepository();
  final invoices = FakeInvoiceRepository();
  final users = FakeUserRepository();
  final settings = FakeSettingsRepository();
  late final push = FakePush(settings: settings);

  Repositories get repositories => Repositories(
    edits: edits,
    dataChanges: dataChanges,
    customers: customers,
    addresses: addresses,
    dogs: dogs,
    services: services,
    prices: prices,
    appointments: appointments,
    invoices: invoices,
    users: users,
    settings: settings,
  );
}
