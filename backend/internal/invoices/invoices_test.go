package invoices_test

import (
	"context"
	"sync"
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	openapi_types "github.com/oapi-codegen/runtime/types"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/appointments"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/calendar"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/invoices"
)

const (
	currencyEUR    = "EUR"
	currencyUSD    = "USD"
	zoneName       = "Europe/Rome"
	namePrefix     = "test-invoice"
	roleValue      = "sitter"
	emailValue     = "invoices@example.com"
	labelValue     = "Home"
	streetValue    = "Via Roma 1"
	cityValue      = "Milano"
	zipValue       = "20100"
	layoutDateTime = "2006-01-02 15:04"
	layoutDate     = "2006-01-02"
	pageLimit      = 100
	concurrentRuns = 2
	blockTimeout   = 10 * time.Second
	blockPoll      = 20 * time.Millisecond

	pricingUnit   = "unit"
	pricingHourly = "hourly"
	pricingDaily  = "daily"

	statusDone      = "done"
	statusScheduled = "scheduled"
	statusCancelled = "cancelled"
	statusNoShow    = "no_show"

	stepFifteen = 15
	stepTwenty  = 20
	stepSixty   = 60

	firstMarch     = "2026-03-01"
	lastMarch      = "2026-03-31"
	wholeMarchFrom = firstMarch
	wholeMarchTo   = lastMarch
	longAgo        = "2020-01-01"
	tenthMarch     = "2026-03-10"
	ninthMarch     = "2026-03-09"
	noonTenthMarch = "2026-03-10 12:00"
	noonNinthMarch = "2026-03-09 12:00"
	morningTenth   = "2026-03-10 09:00"

	defaultPrice  int64 = 900
	amountPrice   int64 = 1000
	perUnitPrice  int64 = 5000
	dailyPrice    int64 = 4000
	hourlyPrice   int64 = 1000
	overridePrice int64 = 7000
	oldPrice      int64 = 1000
	newPrice      int64 = 2000
	tinyPrice     int64 = 10
	halfPrice     int64 = 50
	cheapDiscount int64 = 300
	hugeDiscount  int64 = 5000
	smallDiscount int64 = 100
	zeroAmount    int64 = 0
	percentOne    int   = 100
	percentTen    int   = 1000
	percentAll    int   = 10000
	percentZero   int   = 0
	reasonLimit         = "loyal customer"
	reasonOther         = "birthday"
	reasonBlank         = ""
)

type env struct {
	pool     *pgxpool.Pool
	handlers *invoices.Handlers
	location *time.Location
	userID   uuid.UUID
}

func newEnv(t *testing.T) env {
	t.Helper()
	if testing.Short() {
		t.Skip("integration test needs Postgres")
	}

	location, err := time.LoadLocation(zoneName)
	require.NoError(t, err)
	pool, err := pgxpool.New(t.Context(), "")
	require.NoError(t, err)
	t.Cleanup(pool.Close)

	e := env{pool: pool, handlers: invoices.NewHandlers(pool, currencyEUR, location), location: location, userID: uuid.New()}
	e.exec(t, "INSERT INTO users (id, oidc_subject, name, email, role) VALUES (@id, @subject, @name, @email, @role)",
		pgx.NamedArgs{"id": e.userID, "subject": namePrefix + "-" + e.userID.String(), "name": namePrefix, "email": emailValue, "role": roleValue})
	t.Cleanup(func() { e.exec(t, "DELETE FROM users WHERE id = @id", pgx.NamedArgs{"id": e.userID}) })

	return e
}

func (e env) exec(t *testing.T, sql string, args pgx.NamedArgs) {
	t.Helper()
	_, err := e.pool.Exec(context.WithoutCancel(t.Context()), sql, args)
	require.NoError(t, err)
}

func (e env) at(t *testing.T, value string) time.Time {
	t.Helper()
	parsed, err := time.ParseInLocation(layoutDateTime, value, e.location)
	require.NoError(t, err)

	return parsed
}

func day(t *testing.T, value string) openapi_types.Date {
	t.Helper()
	parsed, err := time.Parse(layoutDate, value)
	require.NoError(t, err)

	return openapi_types.Date{Time: parsed}
}

func (e env) newService(t *testing.T, pricing string, step int) uuid.UUID {
	t.Helper()
	id := uuid.New()
	e.exec(t, "INSERT INTO services (id, name, pricing, billing_step_minutes, default_price, currency) VALUES (@id, @name, @pricing, @step, @default_price, @currency)",
		pgx.NamedArgs{"id": id, "name": namePrefix + "-" + id.String(), "pricing": pricing, "step": step, "default_price": defaultPrice, "currency": currencyEUR})
	t.Cleanup(func() { e.exec(t, "DELETE FROM services WHERE id = @id", pgx.NamedArgs{"id": id}) })

	return id
}

type dog struct {
	customerID uuid.UUID
	addressID  uuid.UUID
	dogID      uuid.UUID
}

func (e env) newCustomer(t *testing.T) dog {
	t.Helper()
	customerID := uuid.New()
	e.exec(t, "INSERT INTO customers (id, name) VALUES (@id, @name)", pgx.NamedArgs{"id": customerID, "name": namePrefix + "-" + customerID.String()})
	t.Cleanup(func() { e.exec(t, "DELETE FROM customers WHERE id = @id", pgx.NamedArgs{"id": customerID}) })
	addressID := uuid.New()
	e.exec(t, "INSERT INTO customer_addresses (id, customer_id, label, street, city, zip, is_default) VALUES (@id, @customer_id, @label, @street, @city, @zip, true)",
		pgx.NamedArgs{"id": addressID, "customer_id": customerID, "label": labelValue, "street": streetValue, "city": cityValue, "zip": zipValue})

	return e.newDog(t, customerID, addressID)
}

func (e env) newDog(t *testing.T, customerID, addressID uuid.UUID) dog {
	t.Helper()
	dogID := uuid.New()
	e.exec(t, "INSERT INTO dogs (id, customer_id, name) VALUES (@id, @customer_id, @name)", pgx.NamedArgs{"id": dogID, "customer_id": customerID, "name": namePrefix})
	t.Cleanup(func() { e.exec(t, "DELETE FROM dogs WHERE id = @id", pgx.NamedArgs{"id": dogID}) })

	return dog{customerID: customerID, addressID: addressID, dogID: dogID}
}

func (e env) setPrice(t *testing.T, d dog, serviceID uuid.UUID, amount int64, currency, validFrom string) {
	t.Helper()
	id := uuid.New()
	e.exec(t, "INSERT INTO dog_prices (id, dog_id, service_id, amount, currency, valid_from) VALUES (@id, @dog_id, @service_id, @amount, @currency, @valid_from::date)",
		pgx.NamedArgs{"id": id, "dog_id": d.dogID, "service_id": serviceID, "amount": amount, "currency": currency, "valid_from": validFrom})
	t.Cleanup(func() { e.exec(t, "DELETE FROM dog_prices WHERE id = @id", pgx.NamedArgs{"id": id}) })
}

type dogLine struct {
	dog      dog
	override *int64
	discount int64
	currency string
}

type appointment struct {
	serviceID uuid.UUID
	start     string
	end       string
	status    string
	lines     []dogLine
}

func line(d dog) dogLine {
	return dogLine{dog: d, currency: currencyEUR}
}

func (e env) newAppointment(serviceID uuid.UUID, start, end string, lines ...dogLine) appointment {
	return appointment{serviceID: serviceID, start: start, end: end, status: statusDone, lines: lines}
}

func (e env) insert(t *testing.T, input appointment) uuid.UUID {
	t.Helper()
	id := uuid.New()
	e.exec(t, `INSERT INTO appointments (id, start_at, end_at, service_id, user_id, status, done_at, done_by)
		VALUES (@id, @start_at, @end_at, @service_id, @user_id, @status::appointment_status,
		CASE WHEN @status = 'done' THEN now() END, CASE WHEN @status = 'done' THEN @user_id::uuid END)`,
		pgx.NamedArgs{"id": id, "start_at": e.at(t, input.start), "end_at": e.at(t, input.end), "service_id": input.serviceID, "user_id": e.userID, "status": input.status})
	customerIDs := make([]uuid.UUID, 0, len(input.lines))
	dogIDs := make([]uuid.UUID, 0, len(input.lines))
	overrides := make(map[uuid.UUID]int64, len(input.lines))
	for _, l := range input.lines {
		dogIDs = append(dogIDs, l.dog.dogID)
		if l.override != nil {
			overrides[l.dog.dogID] = *l.override
		}
	}
	prices, err := appointments.ResolvePrices(t.Context(), db.New(e.pool), appointments.PriceRequest{
		ServiceID: input.serviceID,
		StartAt:   e.at(t, input.start),
		Location:  e.location,
		Currency:  currencyEUR,
		DogIDs:    dogIDs,
		Overrides: overrides,
	})
	require.NoError(t, err)
	for index, l := range input.lines {
		customerIDs = append(customerIDs, l.dog.customerID)
		e.exec(t, `INSERT INTO appointment_dogs (appointment_id, customer_id, dog_id, address_id, stop_order, price, price_source, pricing, billing_step_minutes, discount, currency)
			VALUES (@appointment_id, @customer_id, @dog_id, @address_id, @stop_order, @price, @price_source, @pricing, @billing_step_minutes, @discount, @currency)`,
			pgx.NamedArgs{"appointment_id": id, "customer_id": l.dog.customerID, "dog_id": l.dog.dogID, "address_id": l.dog.addressID,
				"stop_order": index + 1, "price": prices[l.dog.dogID].Amount, "price_source": prices[l.dog.dogID].Source,
				"pricing": prices[l.dog.dogID].Pricing, "billing_step_minutes": prices[l.dog.dogID].BillingStepMinutes, "discount": l.discount, "currency": l.currency})
	}
	t.Cleanup(func() {
		e.exec(t, "DELETE FROM invoices WHERE customer_id = ANY(@customer_ids::uuid[])", pgx.NamedArgs{"customer_ids": customerIDs})
		e.exec(t, "DELETE FROM appointments WHERE id = @id", pgx.NamedArgs{"id": id})
	})

	return id
}

func (e env) generate(t *testing.T, customerID uuid.UUID, from, to string) (api.Invoice, error) {
	t.Helper()
	response, err := e.handlers.GenerateInvoice(t.Context(), api.GenerateInvoiceRequestObject{
		Body: &api.InvoiceGenerateInput{CustomerId: customerID, PeriodFrom: day(t, from), PeriodTo: day(t, to)},
	})
	if err != nil {
		return api.Invoice{}, err
	}
	created, ok := response.(api.GenerateInvoice201JSONResponse)
	require.True(t, ok)

	return api.Invoice(created), nil
}

func (e env) mustGenerate(t *testing.T, customerID uuid.UUID, from, to string) api.Invoice {
	t.Helper()
	invoice, err := e.generate(t, customerID, from, to)
	require.NoError(t, err)

	return invoice
}

func (e env) update(t *testing.T, id uuid.UUID, body api.InvoiceUpdateInput) (api.Invoice, error) {
	t.Helper()
	response, err := e.handlers.UpdateInvoice(t.Context(), api.UpdateInvoiceRequestObject{InvoiceId: id, Body: &body})
	if err != nil {
		return api.Invoice{}, err
	}
	updated, ok := response.(api.UpdateInvoice200JSONResponse)
	require.True(t, ok)

	return api.Invoice(updated), nil
}

func (e env) get(t *testing.T, id uuid.UUID) (api.Invoice, error) {
	t.Helper()
	response, err := e.handlers.GetInvoice(t.Context(), api.GetInvoiceRequestObject{InvoiceId: id})
	if err != nil {
		return api.Invoice{}, err
	}
	found, ok := response.(api.GetInvoice200JSONResponse)
	require.True(t, ok)

	return api.Invoice(found), nil
}

func (e env) send(t *testing.T, id uuid.UUID) (api.Invoice, error) {
	t.Helper()
	response, err := e.handlers.SendInvoice(t.Context(), api.SendInvoiceRequestObject{InvoiceId: id})
	if err != nil {
		return api.Invoice{}, err
	}
	sent, ok := response.(api.SendInvoice200JSONResponse)
	require.True(t, ok)

	return api.Invoice(sent), nil
}

func (e env) pay(t *testing.T, id uuid.UUID) (api.Invoice, error) {
	t.Helper()
	response, err := e.handlers.PayInvoice(t.Context(), api.PayInvoiceRequestObject{InvoiceId: id})
	if err != nil {
		return api.Invoice{}, err
	}
	paid, ok := response.(api.PayInvoice200JSONResponse)
	require.True(t, ok)

	return api.Invoice(paid), nil
}

func (e env) deleteInvoice(t *testing.T, id uuid.UUID) error {
	t.Helper()
	_, err := e.handlers.DeleteInvoice(t.Context(), api.DeleteInvoiceRequestObject{InvoiceId: id})

	return err
}

func (e env) deleteRow(t *testing.T, invoiceID, rowID uuid.UUID) (api.Invoice, error) {
	t.Helper()
	response, err := e.handlers.DeleteInvoiceRow(t.Context(), api.DeleteInvoiceRowRequestObject{InvoiceId: invoiceID, RowId: rowID})
	if err != nil {
		return api.Invoice{}, err
	}
	removed, ok := response.(api.DeleteInvoiceRow200JSONResponse)
	require.True(t, ok)

	return api.Invoice(removed), nil
}

func (e env) countInvoices(t *testing.T, customerID uuid.UUID) int {
	t.Helper()
	var count int
	require.NoError(t, e.pool.QueryRow(t.Context(), "SELECT count(*) FROM invoices WHERE customer_id = @id", pgx.NamedArgs{"id": customerID}).Scan(&count))

	return count
}

func eur(amount int64) api.Money {
	return api.Money{AmountMinor: amount, Currency: currencyEUR}
}

func percent(t *testing.T, basisPoints int) *api.Discount {
	t.Helper()
	var discount api.Discount
	require.NoError(t, discount.FromPercentDiscount(api.PercentDiscount{BasisPoints: basisPoints, Kind: api.Percent}))

	return &discount
}

func amountDiscount(t *testing.T, amount api.Money) *api.Discount {
	t.Helper()
	var discount api.Discount
	require.NoError(t, discount.FromAmountDiscount(api.AmountDiscount{Amount: amount, Kind: api.Amount}))

	return &discount
}

func text(value string) *string {
	return &value
}

func requireDiscountPercent(t *testing.T, invoice api.Invoice, basisPoints int) {
	t.Helper()
	require.NotNil(t, invoice.Discount)
	kind, err := invoice.Discount.Discriminator()
	require.NoError(t, err)
	assert.Equal(t, string(api.Percent), kind)
	got, err := invoice.Discount.AsPercentDiscount()
	require.NoError(t, err)
	assert.Equal(t, basisPoints, got.BasisPoints)
}

func requireDiscountAmount(t *testing.T, invoice api.Invoice, amount int64) {
	t.Helper()
	require.NotNil(t, invoice.Discount)
	kind, err := invoice.Discount.Discriminator()
	require.NoError(t, err)
	assert.Equal(t, string(api.Amount), kind)
	got, err := invoice.Discount.AsAmountDiscount()
	require.NoError(t, err)
	assert.Equal(t, eur(amount), got.Amount)
}

func TestGenerateQuantity(t *testing.T) {
	e := newEnv(t)

	t.Run("unit pricing bills one unit", func(t *testing.T) {
		service := e.newService(t, pricingUnit, stepFifteen)
		d := e.newCustomer(t)
		e.setPrice(t, d, service, perUnitPrice, currencyEUR, longAgo)
		e.insert(t, e.newAppointment(service, morningTenth, "2026-03-10 10:00", line(d)))

		invoice := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)

		require.Len(t, invoice.Rows, 1)
		assert.Equal(t, "1.00", invoice.Rows[0].Qty)
		assert.Equal(t, eur(perUnitPrice), invoice.Rows[0].Amount)
		assert.Equal(t, api.Unit, invoice.Rows[0].Pricing)
	})

	t.Run("daily on the same day bills one day", func(t *testing.T) {
		service := e.newService(t, pricingDaily, stepFifteen)
		d := e.newCustomer(t)
		e.setPrice(t, d, service, dailyPrice, currencyEUR, longAgo)
		e.insert(t, e.newAppointment(service, morningTenth, "2026-03-10 18:00", line(d)))

		invoice := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)

		require.Len(t, invoice.Rows, 1)
		assert.Equal(t, "1.00", invoice.Rows[0].Qty)
		assert.Equal(t, eur(dailyPrice), invoice.Rows[0].Amount)
	})

	t.Run("daily across two calendar days bills two", func(t *testing.T) {
		service := e.newService(t, pricingDaily, stepFifteen)
		d := e.newCustomer(t)
		e.setPrice(t, d, service, dailyPrice, currencyEUR, longAgo)
		e.insert(t, e.newAppointment(service, "2026-03-09 18:00", "2026-03-11 10:00", line(d)))

		invoice := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)

		require.Len(t, invoice.Rows, 1)
		assert.Equal(t, "2.00", invoice.Rows[0].Qty)
		assert.Equal(t, eur(2*dailyPrice), invoice.Rows[0].Amount)
	})

	t.Run("hourly 1h07 with step 15 bills one hour", func(t *testing.T) {
		service := e.newService(t, pricingHourly, stepFifteen)
		d := e.newCustomer(t)
		e.setPrice(t, d, service, hourlyPrice, currencyEUR, longAgo)
		e.insert(t, e.newAppointment(service, morningTenth, "2026-03-10 10:07", line(d)))

		invoice := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)

		require.Len(t, invoice.Rows, 1)
		assert.Equal(t, "1.00", invoice.Rows[0].Qty)
		assert.Equal(t, eur(hourlyPrice), invoice.Rows[0].Amount)
	})

	t.Run("hourly 1h08 with step 15 bills 1.25 hours", func(t *testing.T) {
		const expectedAmount int64 = 1250
		service := e.newService(t, pricingHourly, stepFifteen)
		d := e.newCustomer(t)
		e.setPrice(t, d, service, hourlyPrice, currencyEUR, longAgo)
		e.insert(t, e.newAppointment(service, morningTenth, "2026-03-10 10:08", line(d)))

		invoice := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)

		require.Len(t, invoice.Rows, 1)
		assert.Equal(t, "1.25", invoice.Rows[0].Qty)
		assert.Equal(t, eur(expectedAmount), invoice.Rows[0].Amount)
	})

	t.Run("hourly of five minutes bills one step", func(t *testing.T) {
		const expectedAmount int64 = 250
		service := e.newService(t, pricingHourly, stepFifteen)
		d := e.newCustomer(t)
		e.setPrice(t, d, service, hourlyPrice, currencyEUR, longAgo)
		e.insert(t, e.newAppointment(service, morningTenth, "2026-03-10 09:05", line(d)))

		invoice := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)

		require.Len(t, invoice.Rows, 1)
		assert.Equal(t, "0.25", invoice.Rows[0].Qty)
		assert.Equal(t, eur(expectedAmount), invoice.Rows[0].Amount)
	})

	t.Run("hourly with step 20 bills exactly 80 minutes", func(t *testing.T) {
		const expectedAmount int64 = 1333
		service := e.newService(t, pricingHourly, stepTwenty)
		d := e.newCustomer(t)
		e.setPrice(t, d, service, hourlyPrice, currencyEUR, longAgo)
		e.insert(t, e.newAppointment(service, morningTenth, "2026-03-10 10:20", line(d)))

		invoice := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)

		require.Len(t, invoice.Rows, 1)
		assert.Equal(t, "1.33", invoice.Rows[0].Qty)
		assert.Equal(t, eur(expectedAmount), invoice.Rows[0].Amount)
	})

	t.Run("hourly amount rounds half up", func(t *testing.T) {
		const expectedAmount int64 = 3
		service := e.newService(t, pricingHourly, stepFifteen)
		d := e.newCustomer(t)
		e.setPrice(t, d, service, tinyPrice, currencyEUR, longAgo)
		e.insert(t, e.newAppointment(service, morningTenth, "2026-03-10 09:15", line(d)))

		invoice := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)

		require.Len(t, invoice.Rows, 1)
		assert.Equal(t, eur(expectedAmount), invoice.Rows[0].Amount)
	})
}

func TestGeneratePrice(t *testing.T) {
	e := newEnv(t)

	t.Run("override beats the list price", func(t *testing.T) {
		service := e.newService(t, pricingUnit, stepFifteen)
		d := e.newCustomer(t)
		e.setPrice(t, d, service, perUnitPrice, currencyEUR, longAgo)
		override := overridePrice
		l := line(d)
		l.override = &override
		e.insert(t, e.newAppointment(service, morningTenth, "2026-03-10 10:00", l))

		invoice := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)

		require.Len(t, invoice.Rows, 1)
		assert.Equal(t, eur(overridePrice), invoice.Rows[0].UnitPrice)
		assert.Equal(t, api.Override, invoice.Rows[0].PriceSource)
	})

	t.Run("override of zero is a free appointment", func(t *testing.T) {
		service := e.newService(t, pricingUnit, stepFifteen)
		d := e.newCustomer(t)
		override := zeroAmount
		l := line(d)
		l.override = &override
		e.insert(t, e.newAppointment(service, morningTenth, "2026-03-10 10:00", l))

		invoice := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)

		require.Len(t, invoice.Rows, 1)
		assert.Equal(t, eur(zeroAmount), invoice.Rows[0].Amount)
		assert.Equal(t, api.Override, invoice.Rows[0].PriceSource)
	})

	t.Run("a list price change applies from its valid date", func(t *testing.T) {
		service := e.newService(t, pricingUnit, stepFifteen)
		d := e.newCustomer(t)
		e.setPrice(t, d, service, oldPrice, currencyEUR, longAgo)
		e.setPrice(t, d, service, newPrice, currencyEUR, tenthMarch)
		e.insert(t, e.newAppointment(service, noonNinthMarch, "2026-03-09 13:00", line(d)))
		e.insert(t, e.newAppointment(service, noonTenthMarch, "2026-03-10 13:00", line(d)))

		invoice := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)

		require.Len(t, invoice.Rows, 2)
		assert.Equal(t, ninthMarch, invoice.Rows[0].ServiceDate.Format(layoutDate))
		assert.Equal(t, eur(oldPrice), invoice.Rows[0].UnitPrice)
		assert.Equal(t, api.List, invoice.Rows[0].PriceSource)
		assert.Equal(t, tenthMarch, invoice.Rows[1].ServiceDate.Format(layoutDate))
		assert.Equal(t, eur(newPrice), invoice.Rows[1].UnitPrice)
	})

	t.Run("the service date is the local date of the start", func(t *testing.T) {
		service := e.newService(t, pricingUnit, stepFifteen)
		d := e.newCustomer(t)
		e.setPrice(t, d, service, oldPrice, currencyEUR, longAgo)
		e.setPrice(t, d, service, newPrice, currencyEUR, tenthMarch)
		e.insert(t, e.newAppointment(service, "2026-03-10 00:30", "2026-03-10 01:00", line(d)))

		invoice := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)

		require.Len(t, invoice.Rows, 1)
		assert.Equal(t, tenthMarch, invoice.Rows[0].ServiceDate.Format(layoutDate))
		assert.Equal(t, eur(newPrice), invoice.Rows[0].UnitPrice)
	})

	t.Run("a price that starts after the service date does not apply", func(t *testing.T) {
		service := e.newService(t, pricingUnit, stepFifteen)
		d := e.newCustomer(t)
		e.setPrice(t, d, service, newPrice, currencyEUR, tenthMarch)
		e.insert(t, e.newAppointment(service, noonNinthMarch, "2026-03-09 13:00", line(d)))

		invoice := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)

		require.Len(t, invoice.Rows, 1)
		assert.Equal(t, eur(defaultPrice), invoice.Rows[0].UnitPrice)
		assert.Equal(t, api.Default, invoice.Rows[0].PriceSource)
	})

	t.Run("a dog without its own price is billed at the saved default price", func(t *testing.T) {
		service := e.newService(t, pricingUnit, stepFifteen)
		d := e.newCustomer(t)
		e.insert(t, e.newAppointment(service, morningTenth, "2026-03-10 10:00", line(d)))

		invoice := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)

		require.Len(t, invoice.Rows, 1)
		assert.Equal(t, eur(defaultPrice), invoice.Rows[0].Amount)
		assert.Equal(t, api.Default, invoice.Rows[0].PriceSource)
	})

	t.Run("a pricing change from daily to hourly leaves the invoice and the appointment unchanged", func(t *testing.T) {
		service := e.newService(t, pricingDaily, stepFifteen)
		d := e.newCustomer(t)
		appointmentID := e.insert(t, e.newAppointment(service, "2026-03-09 18:00", "2026-03-11 18:00", line(d)))
		e.exec(t, "UPDATE services SET pricing = @pricing WHERE id = @id", pgx.NamedArgs{"id": service, "pricing": pricingHourly})

		invoice := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)

		require.Len(t, invoice.Rows, 1)
		assert.Equal(t, "2.00", invoice.Rows[0].Qty)
		assert.Equal(t, eur(2*defaultPrice), invoice.Rows[0].Amount)
		assert.Equal(t, api.Daily, invoice.Rows[0].Pricing)
		response, err := appointments.NewHandlers(e.pool, calendar.Noop{}, currencyEUR, e.location).GetAppointment(t.Context(), api.GetAppointmentRequestObject{AppointmentId: appointmentID})
		require.NoError(t, err)
		found, ok := response.(api.GetAppointment200JSONResponse)
		require.True(t, ok)
		require.Len(t, found.Dogs, 1)
		assert.Equal(t, api.Daily, found.Dogs[0].Pricing)
	})

	t.Run("a billing step change leaves the invoice unchanged", func(t *testing.T) {
		const expectedAmount int64 = 1125
		service := e.newService(t, pricingHourly, stepFifteen)
		d := e.newCustomer(t)
		e.insert(t, e.newAppointment(service, morningTenth, "2026-03-10 10:20", line(d)))
		e.exec(t, "UPDATE services SET billing_step_minutes = @step WHERE id = @id", pgx.NamedArgs{"id": service, "step": stepSixty})

		invoice := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)

		require.Len(t, invoice.Rows, 1)
		assert.Equal(t, "1.25", invoice.Rows[0].Qty)
		assert.Equal(t, eur(expectedAmount), invoice.Rows[0].Amount)
	})

	t.Run("later price changes leave the saved price and the invoice unchanged", func(t *testing.T) {
		service := e.newService(t, pricingUnit, stepFifteen)
		d := e.newCustomer(t)
		e.insert(t, e.newAppointment(service, morningTenth, "2026-03-10 10:00", line(d)))
		e.exec(t, "UPDATE services SET default_price = @price WHERE id = @id", pgx.NamedArgs{"id": service, "price": newPrice})
		e.setPrice(t, d, service, perUnitPrice, currencyEUR, longAgo)

		invoice := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)
		e.exec(t, "UPDATE services SET default_price = @price WHERE id = @id", pgx.NamedArgs{"id": service, "price": perUnitPrice})
		again, err := e.get(t, invoice.Id)

		require.NoError(t, err)
		require.Len(t, again.Rows, 1)
		assert.Equal(t, eur(defaultPrice), again.Rows[0].UnitPrice)
		assert.Equal(t, api.Default, again.Rows[0].PriceSource)
	})

	t.Run("an appointment dog in another currency is 422", func(t *testing.T) {
		service := e.newService(t, pricingUnit, stepFifteen)
		d := e.newCustomer(t)
		override := perUnitPrice
		l := line(d)
		l.override = &override
		l.currency = currencyUSD
		e.insert(t, e.newAppointment(service, morningTenth, "2026-03-10 10:00", l))

		_, err := e.generate(t, d.customerID, wholeMarchFrom, wholeMarchTo)

		require.ErrorIs(t, err, apperr.ErrInvalid)
		require.Equal(t, apperr.ReasonCurrencyMismatch, apperr.ReasonOf(err))
		assert.Equal(t, 0, e.countInvoices(t, d.customerID))
	})
}

func TestGeneratePeriod(t *testing.T) {
	e := newEnv(t)

	t.Run("the whole last day is included and the next midnight is not", func(t *testing.T) {
		service := e.newService(t, pricingUnit, stepFifteen)
		d := e.newCustomer(t)
		e.setPrice(t, d, service, perUnitPrice, currencyEUR, longAgo)
		lastDay := e.insert(t, e.newAppointment(service, "2026-03-31 23:30", "2026-04-01 00:30", line(d)))
		e.insert(t, e.newAppointment(service, "2026-04-01 00:00", "2026-04-01 01:00", line(d)))
		firstDay := e.insert(t, e.newAppointment(service, "2026-03-01 00:00", "2026-03-01 01:00", line(d)))
		e.insert(t, e.newAppointment(service, "2026-02-28 23:59", "2026-03-01 00:30", line(d)))

		invoice := e.mustGenerate(t, d.customerID, firstMarch, lastMarch)

		require.Len(t, invoice.Rows, 2)
		assert.Equal(t, firstDay, invoice.Rows[0].AppointmentId)
		assert.Equal(t, lastDay, invoice.Rows[1].AppointmentId)
		assert.Equal(t, firstMarch, invoice.PeriodFrom.Format(layoutDate))
		assert.Equal(t, lastMarch, invoice.PeriodTo.Format(layoutDate))
	})

	t.Run("a single day period across the end of daylight saving time", func(t *testing.T) {
		const switchDay = "2026-10-25"
		service := e.newService(t, pricingUnit, stepFifteen)
		d := e.newCustomer(t)
		e.setPrice(t, d, service, perUnitPrice, currencyEUR, longAgo)
		included := e.insert(t, e.newAppointment(service, "2026-10-25 23:30", "2026-10-26 00:30", line(d)))
		e.insert(t, e.newAppointment(service, "2026-10-26 00:00", "2026-10-26 01:00", line(d)))
		e.insert(t, e.newAppointment(service, "2026-10-24 23:30", "2026-10-25 00:30", line(d)))

		invoice := e.mustGenerate(t, d.customerID, switchDay, switchDay)

		require.Len(t, invoice.Rows, 1)
		assert.Equal(t, included, invoice.Rows[0].AppointmentId)
	})

	t.Run("a single day period across the start of daylight saving time", func(t *testing.T) {
		const switchDay = "2026-03-29"
		service := e.newService(t, pricingUnit, stepFifteen)
		d := e.newCustomer(t)
		e.setPrice(t, d, service, perUnitPrice, currencyEUR, longAgo)
		included := e.insert(t, e.newAppointment(service, "2026-03-29 23:30", "2026-03-30 00:30", line(d)))
		e.insert(t, e.newAppointment(service, "2026-03-30 00:00", "2026-03-30 01:00", line(d)))

		invoice := e.mustGenerate(t, d.customerID, switchDay, switchDay)

		require.Len(t, invoice.Rows, 1)
		assert.Equal(t, included, invoice.Rows[0].AppointmentId)
	})

	t.Run("only done appointments are billed", func(t *testing.T) {
		service := e.newService(t, pricingUnit, stepFifteen)
		d := e.newCustomer(t)
		e.setPrice(t, d, service, perUnitPrice, currencyEUR, longAgo)
		done := e.insert(t, e.newAppointment(service, morningTenth, "2026-03-10 10:00", line(d)))
		for _, status := range []string{statusScheduled, statusCancelled, statusNoShow} {
			input := e.newAppointment(service, morningTenth, "2026-03-10 10:00", line(d))
			input.status = status
			e.insert(t, input)
		}

		invoice := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)

		require.Len(t, invoice.Rows, 1)
		assert.Equal(t, done, invoice.Rows[0].AppointmentId)
	})

	t.Run("already billed rows are skipped", func(t *testing.T) {
		service := e.newService(t, pricingUnit, stepFifteen)
		d := e.newCustomer(t)
		e.setPrice(t, d, service, perUnitPrice, currencyEUR, longAgo)
		first := e.insert(t, e.newAppointment(service, morningTenth, "2026-03-10 10:00", line(d)))
		firstInvoice := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)
		second := e.insert(t, e.newAppointment(service, noonTenthMarch, "2026-03-10 13:00", line(d)))

		secondInvoice := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)

		require.Len(t, firstInvoice.Rows, 1)
		assert.Equal(t, first, firstInvoice.Rows[0].AppointmentId)
		require.Len(t, secondInvoice.Rows, 1)
		assert.Equal(t, second, secondInvoice.Rows[0].AppointmentId)
	})

	t.Run("only the dogs of the customer are billed", func(t *testing.T) {
		service := e.newService(t, pricingUnit, stepFifteen)
		mine := e.newCustomer(t)
		other := e.newCustomer(t)
		sibling := e.newDog(t, mine.customerID, mine.addressID)
		e.setPrice(t, mine, service, perUnitPrice, currencyEUR, longAgo)
		e.setPrice(t, sibling, service, perUnitPrice, currencyEUR, longAgo)
		e.setPrice(t, other, service, perUnitPrice, currencyEUR, longAgo)
		e.insert(t, e.newAppointment(service, morningTenth, "2026-03-10 10:00", line(mine), line(sibling), line(other)))

		invoice := e.mustGenerate(t, mine.customerID, wholeMarchFrom, wholeMarchTo)

		require.Len(t, invoice.Rows, 2)
		assert.Equal(t, 2*perUnitPrice, invoice.Subtotal.AmountMinor)
		assert.Equal(t, 2*perUnitPrice, invoice.Total.AmountMinor)
		assert.Equal(t, currencyEUR, invoice.Total.Currency)
		assert.Equal(t, api.Draft, invoice.Status)
		assert.Nil(t, invoice.Discount)
		assert.Nil(t, invoice.DiscountReason)
		assert.Nil(t, invoice.SentAt)
		assert.Nil(t, invoice.PaidAt)
	})

	t.Run("nothing to bill is 422", func(t *testing.T) {
		d := e.newCustomer(t)

		_, err := e.generate(t, d.customerID, wholeMarchFrom, wholeMarchTo)

		require.ErrorIs(t, err, apperr.ErrInvalid)
		require.Equal(t, apperr.ReasonNothingToBill, apperr.ReasonOf(err))
		assert.Equal(t, 0, e.countInvoices(t, d.customerID))
	})

	t.Run("a period that ends before it starts is 422", func(t *testing.T) {
		d := e.newCustomer(t)

		_, err := e.generate(t, d.customerID, lastMarch, firstMarch)

		require.ErrorIs(t, err, apperr.ErrInvalid)
		require.Equal(t, apperr.ReasonInvalidPeriod, apperr.ReasonOf(err))
	})

	t.Run("an unknown customer is 404", func(t *testing.T) {
		_, err := e.generate(t, uuid.New(), firstMarch, lastMarch)

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})
}

func TestGenerateRowDiscount(t *testing.T) {
	e := newEnv(t)

	t.Run("the appointment dog discount is subtracted from the row", func(t *testing.T) {
		service := e.newService(t, pricingUnit, stepFifteen)
		d := e.newCustomer(t)
		e.setPrice(t, d, service, perUnitPrice, currencyEUR, longAgo)
		l := line(d)
		l.discount = cheapDiscount
		e.insert(t, e.newAppointment(service, morningTenth, "2026-03-10 10:00", l))

		invoice := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)

		require.Len(t, invoice.Rows, 1)
		require.NotNil(t, invoice.Rows[0].Discount)
		assert.Equal(t, eur(cheapDiscount), *invoice.Rows[0].Discount)
		assert.Equal(t, eur(perUnitPrice-cheapDiscount), invoice.Rows[0].Amount)
		assert.Equal(t, eur(perUnitPrice-cheapDiscount), invoice.Subtotal)
		assert.Equal(t, eur(perUnitPrice-cheapDiscount), invoice.Total)
	})

	t.Run("a row without discount reports none", func(t *testing.T) {
		service := e.newService(t, pricingUnit, stepFifteen)
		d := e.newCustomer(t)
		e.setPrice(t, d, service, perUnitPrice, currencyEUR, longAgo)
		e.insert(t, e.newAppointment(service, morningTenth, "2026-03-10 10:00", line(d)))

		invoice := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)

		require.Len(t, invoice.Rows, 1)
		assert.Nil(t, invoice.Rows[0].Discount)
	})

	t.Run("a discount above the row gross is 422", func(t *testing.T) {
		service := e.newService(t, pricingUnit, stepFifteen)
		d := e.newCustomer(t)
		e.setPrice(t, d, service, perUnitPrice, currencyEUR, longAgo)
		l := line(d)
		l.discount = perUnitPrice + 1
		e.insert(t, e.newAppointment(service, morningTenth, "2026-03-10 10:00", l))

		_, err := e.generate(t, d.customerID, wholeMarchFrom, wholeMarchTo)

		require.ErrorIs(t, err, apperr.ErrInvalid)
		require.Equal(t, apperr.ReasonDiscountExceedsAmount, apperr.ReasonOf(err))
		assert.Equal(t, 0, e.countInvoices(t, d.customerID))
	})
}

func (e env) draftOfAppointments(t *testing.T, prices ...int64) api.Invoice {
	t.Helper()
	service := e.newService(t, pricingUnit, stepFifteen)
	d := e.newCustomer(t)
	for index, price := range prices {
		override := price
		l := line(d)
		l.override = &override
		start := time.Date(2026, time.March, 1+index, 0, 0, 0, 0, e.location).Add(9 * time.Hour).Format(layoutDateTime)
		end := time.Date(2026, time.March, 1+index, 0, 0, 0, 0, e.location).Add(10 * time.Hour).Format(layoutDateTime)
		e.insert(t, e.newAppointment(service, start, end, l))
	}

	return e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)
}

func TestUpdateGlobalDiscount(t *testing.T) {
	e := newEnv(t)

	t.Run("percent discount rounds half up", func(t *testing.T) {
		draft := e.draftOfAppointments(t, halfPrice)

		updated, err := e.update(t, draft.Id, api.InvoiceUpdateInput{Discount: percent(t, percentOne)})

		require.NoError(t, err)
		requireDiscountPercent(t, updated, percentOne)
		assert.Equal(t, eur(halfPrice), updated.Subtotal)
		assert.Equal(t, eur(halfPrice-1), updated.Total)
	})

	t.Run("percent discount of ten percent", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice, amountPrice)

		updated, err := e.update(t, draft.Id, api.InvoiceUpdateInput{Discount: percent(t, percentTen)})

		require.NoError(t, err)
		assert.Equal(t, eur(2*amountPrice), updated.Subtotal)
		assert.Equal(t, eur(2*amountPrice-2*amountPrice/10), updated.Total)
	})

	t.Run("one hundred percent brings the total to zero", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)

		updated, err := e.update(t, draft.Id, api.InvoiceUpdateInput{Discount: percent(t, percentAll)})

		require.NoError(t, err)
		assert.Equal(t, eur(zeroAmount), updated.Total)
	})

	t.Run("amount discount", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)

		updated, err := e.update(t, draft.Id, api.InvoiceUpdateInput{Discount: amountDiscount(t, eur(cheapDiscount))})

		require.NoError(t, err)
		requireDiscountAmount(t, updated, cheapDiscount)
		assert.Equal(t, eur(amountPrice), updated.Subtotal)
		assert.Equal(t, eur(amountPrice-cheapDiscount), updated.Total)
	})

	t.Run("amount discount above the subtotal is 422 and changes nothing", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)

		_, err := e.update(t, draft.Id, api.InvoiceUpdateInput{Discount: amountDiscount(t, eur(hugeDiscount))})

		require.ErrorIs(t, err, apperr.ErrInvalid)
		require.Equal(t, apperr.ReasonDiscountExceedsAmount, apperr.ReasonOf(err))
		stored, getErr := e.get(t, draft.Id)
		require.NoError(t, getErr)
		assert.Nil(t, stored.Discount)
		assert.Equal(t, eur(amountPrice), stored.Total)
	})

	t.Run("amount discount in another currency is 422", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)

		_, err := e.update(t, draft.Id, api.InvoiceUpdateInput{Discount: amountDiscount(t, api.Money{AmountMinor: smallDiscount, Currency: currencyUSD})})

		require.ErrorIs(t, err, apperr.ErrInvalid)
		require.Equal(t, apperr.ReasonCurrencyMismatch, apperr.ReasonOf(err))
	})

	t.Run("an absent discount leaves the discount unchanged", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)
		_, err := e.update(t, draft.Id, api.InvoiceUpdateInput{Discount: amountDiscount(t, eur(cheapDiscount))})
		require.NoError(t, err)

		updated, err := e.update(t, draft.Id, api.InvoiceUpdateInput{DiscountReason: text(reasonLimit)})

		require.NoError(t, err)
		requireDiscountAmount(t, updated, cheapDiscount)
		assert.Equal(t, eur(amountPrice-cheapDiscount), updated.Total)
	})

	t.Run("a zero percent discount removes the discount", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)
		_, err := e.update(t, draft.Id, api.InvoiceUpdateInput{Discount: percent(t, percentTen), DiscountReason: text(reasonLimit)})
		require.NoError(t, err)

		updated, err := e.update(t, draft.Id, api.InvoiceUpdateInput{Discount: percent(t, percentZero)})

		require.NoError(t, err)
		assert.Nil(t, updated.Discount)
		assert.Nil(t, updated.DiscountReason)
		assert.Equal(t, eur(amountPrice), updated.Total)
	})

	t.Run("a zero amount discount removes the discount and the reason", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)
		_, err := e.update(t, draft.Id, api.InvoiceUpdateInput{Discount: amountDiscount(t, eur(cheapDiscount)), DiscountReason: text(reasonLimit)})
		require.NoError(t, err)

		updated, err := e.update(t, draft.Id, api.InvoiceUpdateInput{Discount: amountDiscount(t, eur(zeroAmount))})

		require.NoError(t, err)
		assert.Nil(t, updated.Discount)
		assert.Nil(t, updated.DiscountReason)
		assert.Equal(t, eur(amountPrice), updated.Total)
	})
}

func TestUpdateDiscountReason(t *testing.T) {
	e := newEnv(t)

	t.Run("a reason without a discount is 422", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)

		_, err := e.update(t, draft.Id, api.InvoiceUpdateInput{DiscountReason: text(reasonLimit)})

		require.ErrorIs(t, err, apperr.ErrInvalid)
		require.Equal(t, apperr.ReasonDiscountReasonWithoutDiscount, apperr.ReasonOf(err))
	})

	t.Run("a reason with a zero discount in the same request is 422", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)

		_, err := e.update(t, draft.Id, api.InvoiceUpdateInput{Discount: percent(t, percentZero), DiscountReason: text(reasonLimit)})

		require.ErrorIs(t, err, apperr.ErrInvalid)
		require.Equal(t, apperr.ReasonDiscountReasonWithoutDiscount, apperr.ReasonOf(err))
	})

	t.Run("a reason with a discount is stored", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)

		updated, err := e.update(t, draft.Id, api.InvoiceUpdateInput{Discount: percent(t, percentTen), DiscountReason: text(reasonLimit)})

		require.NoError(t, err)
		require.NotNil(t, updated.DiscountReason)
		assert.Equal(t, reasonLimit, *updated.DiscountReason)
	})

	t.Run("a new reason replaces the old one", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)
		_, err := e.update(t, draft.Id, api.InvoiceUpdateInput{Discount: percent(t, percentTen), DiscountReason: text(reasonLimit)})
		require.NoError(t, err)

		updated, err := e.update(t, draft.Id, api.InvoiceUpdateInput{DiscountReason: text(reasonOther)})

		require.NoError(t, err)
		require.NotNil(t, updated.DiscountReason)
		assert.Equal(t, reasonOther, *updated.DiscountReason)
		requireDiscountPercent(t, updated, percentTen)
	})

	t.Run("an empty reason clears the reason and keeps the discount", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)
		_, err := e.update(t, draft.Id, api.InvoiceUpdateInput{Discount: percent(t, percentTen), DiscountReason: text(reasonLimit)})
		require.NoError(t, err)

		updated, err := e.update(t, draft.Id, api.InvoiceUpdateInput{DiscountReason: text(reasonBlank)})

		require.NoError(t, err)
		assert.Nil(t, updated.DiscountReason)
		requireDiscountPercent(t, updated, percentTen)
	})
}

func TestUpdateRowDiscounts(t *testing.T) {
	e := newEnv(t)

	t.Run("a row discount recomputes the row and the totals", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice, amountPrice)

		updated, err := e.update(t, draft.Id, api.InvoiceUpdateInput{RowDiscounts: &[]api.RowDiscountInput{{RowId: draft.Rows[0].Id, Discount: eur(smallDiscount)}}})

		require.NoError(t, err)
		require.Len(t, updated.Rows, 2)
		require.NotNil(t, updated.Rows[0].Discount)
		assert.Equal(t, eur(smallDiscount), *updated.Rows[0].Discount)
		assert.Equal(t, eur(amountPrice-smallDiscount), updated.Rows[0].Amount)
		assert.Equal(t, eur(2*amountPrice-smallDiscount), updated.Subtotal)
		assert.Equal(t, eur(2*amountPrice-smallDiscount), updated.Total)
	})

	t.Run("a zero row discount removes the discount", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)
		_, err := e.update(t, draft.Id, api.InvoiceUpdateInput{RowDiscounts: &[]api.RowDiscountInput{{RowId: draft.Rows[0].Id, Discount: eur(smallDiscount)}}})
		require.NoError(t, err)

		updated, err := e.update(t, draft.Id, api.InvoiceUpdateInput{RowDiscounts: &[]api.RowDiscountInput{{RowId: draft.Rows[0].Id, Discount: eur(zeroAmount)}}})

		require.NoError(t, err)
		assert.Nil(t, updated.Rows[0].Discount)
		assert.Equal(t, eur(amountPrice), updated.Rows[0].Amount)
	})

	t.Run("a row discount above the row gross is 422", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)

		_, err := e.update(t, draft.Id, api.InvoiceUpdateInput{RowDiscounts: &[]api.RowDiscountInput{{RowId: draft.Rows[0].Id, Discount: eur(amountPrice + 1)}}})

		require.ErrorIs(t, err, apperr.ErrInvalid)
		require.Equal(t, apperr.ReasonDiscountExceedsAmount, apperr.ReasonOf(err))
	})

	t.Run("a row discount equal to the row gross is allowed", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)

		updated, err := e.update(t, draft.Id, api.InvoiceUpdateInput{RowDiscounts: &[]api.RowDiscountInput{{RowId: draft.Rows[0].Id, Discount: eur(amountPrice)}}})

		require.NoError(t, err)
		assert.Equal(t, eur(zeroAmount), updated.Total)
	})

	t.Run("a row discount in another currency is 422", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)

		_, err := e.update(t, draft.Id, api.InvoiceUpdateInput{RowDiscounts: &[]api.RowDiscountInput{{RowId: draft.Rows[0].Id, Discount: api.Money{AmountMinor: smallDiscount, Currency: currencyUSD}}}})

		require.ErrorIs(t, err, apperr.ErrInvalid)
		require.Equal(t, apperr.ReasonCurrencyMismatch, apperr.ReasonOf(err))
	})

	t.Run("an unknown row is 404", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)

		_, err := e.update(t, draft.Id, api.InvoiceUpdateInput{RowDiscounts: &[]api.RowDiscountInput{{RowId: uuid.New(), Discount: eur(smallDiscount)}}})

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})

	t.Run("a row of another invoice is 404", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)
		other := e.draftOfAppointments(t, amountPrice)

		_, err := e.update(t, draft.Id, api.InvoiceUpdateInput{RowDiscounts: &[]api.RowDiscountInput{{RowId: other.Rows[0].Id, Discount: eur(smallDiscount)}}})

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})

	t.Run("a percent discount follows the row discount change", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice, amountPrice)
		_, err := e.update(t, draft.Id, api.InvoiceUpdateInput{Discount: percent(t, percentTen)})
		require.NoError(t, err)

		updated, err := e.update(t, draft.Id, api.InvoiceUpdateInput{RowDiscounts: &[]api.RowDiscountInput{{RowId: draft.Rows[0].Id, Discount: eur(amountPrice)}}})

		require.NoError(t, err)
		assert.Equal(t, eur(amountPrice), updated.Subtotal)
		assert.Equal(t, eur(amountPrice-amountPrice/10), updated.Total)
	})

	t.Run("a row discount that leaves an amount discount above the subtotal is 422", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice, amountPrice)
		_, err := e.update(t, draft.Id, api.InvoiceUpdateInput{Discount: amountDiscount(t, eur(amountPrice+1))})
		require.NoError(t, err)

		_, err = e.update(t, draft.Id, api.InvoiceUpdateInput{RowDiscounts: &[]api.RowDiscountInput{{RowId: draft.Rows[0].Id, Discount: eur(amountPrice)}}})

		require.ErrorIs(t, err, apperr.ErrInvalid)
		require.Equal(t, apperr.ReasonDiscountExceedsAmount, apperr.ReasonOf(err))
		stored, getErr := e.get(t, draft.Id)
		require.NoError(t, getErr)
		assert.Equal(t, eur(2*amountPrice), stored.Subtotal)
		assert.Nil(t, stored.Rows[0].Discount)
	})

	t.Run("an hourly row with step 20 keeps its exact gross", func(t *testing.T) {
		const (
			grossAmount int64 = 1333
			discounted  int64 = 1233
		)
		service := e.newService(t, pricingHourly, stepTwenty)
		d := e.newCustomer(t)
		e.setPrice(t, d, service, hourlyPrice, currencyEUR, longAgo)
		e.insert(t, e.newAppointment(service, morningTenth, "2026-03-10 10:20", line(d)))
		draft := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)
		require.Equal(t, eur(grossAmount), draft.Rows[0].Amount)

		discountedInvoice, err := e.update(t, draft.Id, api.InvoiceUpdateInput{RowDiscounts: &[]api.RowDiscountInput{{RowId: draft.Rows[0].Id, Discount: eur(smallDiscount)}}})
		require.NoError(t, err)
		restored, restoreErr := e.update(t, draft.Id, api.InvoiceUpdateInput{RowDiscounts: &[]api.RowDiscountInput{{RowId: draft.Rows[0].Id, Discount: eur(zeroAmount)}}})
		require.NoError(t, restoreErr)
		full, fullErr := e.update(t, draft.Id, api.InvoiceUpdateInput{RowDiscounts: &[]api.RowDiscountInput{{RowId: draft.Rows[0].Id, Discount: eur(grossAmount)}}})
		require.NoError(t, fullErr)
		_, overErr := e.update(t, draft.Id, api.InvoiceUpdateInput{RowDiscounts: &[]api.RowDiscountInput{{RowId: draft.Rows[0].Id, Discount: eur(grossAmount + 1)}}})

		assert.Equal(t, eur(discounted), discountedInvoice.Rows[0].Amount)
		assert.Equal(t, "1.33", discountedInvoice.Rows[0].Qty)
		assert.Equal(t, eur(grossAmount), restored.Rows[0].Amount)
		assert.Equal(t, eur(zeroAmount), full.Rows[0].Amount)
		require.ErrorIs(t, overErr, apperr.ErrInvalid)
		require.Equal(t, apperr.ReasonDiscountExceedsAmount, apperr.ReasonOf(overErr))
	})
}

func TestUpdateStateAndLookup(t *testing.T) {
	e := newEnv(t)

	t.Run("a sent invoice cannot be updated", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)
		_, err := e.send(t, draft.Id)
		require.NoError(t, err)

		_, err = e.update(t, draft.Id, api.InvoiceUpdateInput{Discount: percent(t, percentTen)})

		require.ErrorIs(t, err, apperr.ErrConflict)
		require.Equal(t, apperr.ReasonInvoiceNotDraft, apperr.ReasonOf(err))
	})

	t.Run("a paid invoice cannot be updated", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)
		_, err := e.send(t, draft.Id)
		require.NoError(t, err)
		_, err = e.pay(t, draft.Id)
		require.NoError(t, err)

		_, err = e.update(t, draft.Id, api.InvoiceUpdateInput{Discount: percent(t, percentTen)})

		require.ErrorIs(t, err, apperr.ErrConflict)
		require.Equal(t, apperr.ReasonInvoiceNotDraft, apperr.ReasonOf(err))
	})

	t.Run("an unknown invoice is 404", func(t *testing.T) {
		_, err := e.update(t, uuid.New(), api.InvoiceUpdateInput{Discount: percent(t, percentTen)})

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})
}

func TestSendAndPay(t *testing.T) {
	e := newEnv(t)

	t.Run("a draft is sent", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)

		sent, err := e.send(t, draft.Id)

		require.NoError(t, err)
		assert.Equal(t, api.Sent, sent.Status)
		assert.NotNil(t, sent.SentAt)
		assert.Nil(t, sent.PaidAt)
		require.Len(t, sent.Rows, 1)
	})

	t.Run("a sent invoice is paid", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)
		_, err := e.send(t, draft.Id)
		require.NoError(t, err)

		paid, err := e.pay(t, draft.Id)

		require.NoError(t, err)
		assert.Equal(t, api.Paid, paid.Status)
		assert.NotNil(t, paid.SentAt)
		assert.NotNil(t, paid.PaidAt)
	})

	t.Run("sending twice is 409", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)
		_, err := e.send(t, draft.Id)
		require.NoError(t, err)

		_, err = e.send(t, draft.Id)

		require.ErrorIs(t, err, apperr.ErrConflict)
		require.Equal(t, apperr.ReasonInvoiceNotDraft, apperr.ReasonOf(err))
	})

	t.Run("sending a paid invoice is 409", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)
		_, err := e.send(t, draft.Id)
		require.NoError(t, err)
		_, err = e.pay(t, draft.Id)
		require.NoError(t, err)

		_, err = e.send(t, draft.Id)

		require.ErrorIs(t, err, apperr.ErrConflict)
		require.Equal(t, apperr.ReasonInvoiceNotDraft, apperr.ReasonOf(err))
	})

	t.Run("paying a draft is 409", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)

		_, err := e.pay(t, draft.Id)

		require.ErrorIs(t, err, apperr.ErrConflict)
		require.Equal(t, apperr.ReasonInvoiceNotSent, apperr.ReasonOf(err))
		stored, getErr := e.get(t, draft.Id)
		require.NoError(t, getErr)
		assert.Equal(t, api.Draft, stored.Status)
	})

	t.Run("paying twice is 409", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)
		_, err := e.send(t, draft.Id)
		require.NoError(t, err)
		_, err = e.pay(t, draft.Id)
		require.NoError(t, err)

		_, err = e.pay(t, draft.Id)

		require.ErrorIs(t, err, apperr.ErrConflict)
		require.Equal(t, apperr.ReasonInvoiceNotSent, apperr.ReasonOf(err))
	})

	t.Run("an unknown invoice is 404 for send and pay", func(t *testing.T) {
		_, sendErr := e.send(t, uuid.New())
		_, payErr := e.pay(t, uuid.New())

		require.ErrorIs(t, sendErr, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(sendErr))
		require.ErrorIs(t, payErr, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(payErr))
	})
}

func TestDeleteInvoice(t *testing.T) {
	e := newEnv(t)

	t.Run("deleting a draft frees its appointments for billing again", func(t *testing.T) {
		service := e.newService(t, pricingUnit, stepFifteen)
		d := e.newCustomer(t)
		e.setPrice(t, d, service, perUnitPrice, currencyEUR, longAgo)
		appointmentID := e.insert(t, e.newAppointment(service, morningTenth, "2026-03-10 10:00", line(d)))
		draft := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)
		reopen := appointments.NewHandlers(e.pool, calendar.Noop{}, currencyEUR, e.location)
		_, blocked := reopen.ReopenAppointment(t.Context(), api.ReopenAppointmentRequestObject{AppointmentId: appointmentID})
		require.ErrorIs(t, blocked, apperr.ErrConflict)
		require.Equal(t, apperr.ReasonAppointmentInvoiced, apperr.ReasonOf(blocked))

		require.NoError(t, e.deleteInvoice(t, draft.Id))

		_, getErr := e.get(t, draft.Id)
		require.ErrorIs(t, getErr, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(getErr))
		_, reopenErr := reopen.ReopenAppointment(t.Context(), api.ReopenAppointmentRequestObject{AppointmentId: appointmentID})
		require.NoError(t, reopenErr)
		e.exec(t, "UPDATE appointments SET status = 'done', done_at = now(), done_by = @user_id WHERE id = @id", pgx.NamedArgs{"id": appointmentID, "user_id": e.userID})
		again := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)
		require.Len(t, again.Rows, 1)
		assert.Equal(t, appointmentID, again.Rows[0].AppointmentId)
	})

	t.Run("a sent invoice cannot be deleted", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)
		_, err := e.send(t, draft.Id)
		require.NoError(t, err)

		err = e.deleteInvoice(t, draft.Id)

		require.ErrorIs(t, err, apperr.ErrConflict)
		require.Equal(t, apperr.ReasonInvoiceNotDraft, apperr.ReasonOf(err))
		_, getErr := e.get(t, draft.Id)
		require.NoError(t, getErr)
	})

	t.Run("a paid invoice cannot be deleted", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)
		_, err := e.send(t, draft.Id)
		require.NoError(t, err)
		_, err = e.pay(t, draft.Id)
		require.NoError(t, err)

		got := e.deleteInvoice(t, draft.Id)
		require.ErrorIs(t, got, apperr.ErrConflict)
		require.Equal(t, apperr.ReasonInvoiceNotDraft, apperr.ReasonOf(got))
	})

	t.Run("an unknown invoice is 404", func(t *testing.T) {
		err := e.deleteInvoice(t, uuid.New())
		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})
}

func TestDeleteInvoiceRow(t *testing.T) {
	e := newEnv(t)

	t.Run("removing a row recomputes the totals and frees the row", func(t *testing.T) {
		service := e.newService(t, pricingUnit, stepFifteen)
		d := e.newCustomer(t)
		e.setPrice(t, d, service, perUnitPrice, currencyEUR, longAgo)
		first := e.insert(t, e.newAppointment(service, noonNinthMarch, "2026-03-09 13:00", line(d)))
		second := e.insert(t, e.newAppointment(service, noonTenthMarch, "2026-03-10 13:00", line(d)))
		draft := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)
		require.Len(t, draft.Rows, 2)
		require.Equal(t, first, draft.Rows[0].AppointmentId)

		updated, err := e.deleteRow(t, draft.Id, draft.Rows[0].Id)

		require.NoError(t, err)
		require.Len(t, updated.Rows, 1)
		assert.Equal(t, second, updated.Rows[0].AppointmentId)
		assert.Equal(t, eur(perUnitPrice), updated.Subtotal)
		assert.Equal(t, eur(perUnitPrice), updated.Total)
		freed := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)
		require.Len(t, freed.Rows, 1)
		assert.Equal(t, first, freed.Rows[0].AppointmentId)
	})

	t.Run("a percent discount is recomputed on the new subtotal", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice, amountPrice)
		_, err := e.update(t, draft.Id, api.InvoiceUpdateInput{Discount: percent(t, percentTen), DiscountReason: text(reasonLimit)})
		require.NoError(t, err)

		updated, err := e.deleteRow(t, draft.Id, draft.Rows[1].Id)

		require.NoError(t, err)
		requireDiscountPercent(t, updated, percentTen)
		assert.Equal(t, eur(amountPrice), updated.Subtotal)
		assert.Equal(t, eur(amountPrice-amountPrice/10), updated.Total)
		require.NotNil(t, updated.DiscountReason)
	})

	t.Run("an amount discount above the new subtotal is 422 and changes nothing", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice, amountPrice)
		_, err := e.update(t, draft.Id, api.InvoiceUpdateInput{Discount: amountDiscount(t, eur(amountPrice+1))})
		require.NoError(t, err)

		_, err = e.deleteRow(t, draft.Id, draft.Rows[0].Id)

		require.ErrorIs(t, err, apperr.ErrInvalid)
		require.Equal(t, apperr.ReasonDiscountExceedsAmount, apperr.ReasonOf(err))
		stored, getErr := e.get(t, draft.Id)
		require.NoError(t, getErr)
		assert.Len(t, stored.Rows, 2)
		assert.Equal(t, eur(2*amountPrice), stored.Subtotal)
	})

	t.Run("the last row cannot be removed", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)

		_, err := e.deleteRow(t, draft.Id, draft.Rows[0].Id)

		require.ErrorIs(t, err, apperr.ErrConflict)
		require.Equal(t, apperr.ReasonLastInvoiceRow, apperr.ReasonOf(err))
		stored, getErr := e.get(t, draft.Id)
		require.NoError(t, getErr)
		assert.Len(t, stored.Rows, 1)
	})

	t.Run("a sent invoice keeps its rows", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice, amountPrice)
		_, err := e.send(t, draft.Id)
		require.NoError(t, err)

		_, err = e.deleteRow(t, draft.Id, draft.Rows[0].Id)

		require.ErrorIs(t, err, apperr.ErrConflict)
		require.Equal(t, apperr.ReasonInvoiceNotDraft, apperr.ReasonOf(err))
	})

	t.Run("an unknown row is 404", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice, amountPrice)

		_, err := e.deleteRow(t, draft.Id, uuid.New())

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})

	t.Run("a row of another invoice is 404", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice, amountPrice)
		other := e.draftOfAppointments(t, amountPrice, amountPrice)

		_, err := e.deleteRow(t, draft.Id, other.Rows[0].Id)

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})

	t.Run("an unknown invoice is 404", func(t *testing.T) {
		_, err := e.deleteRow(t, uuid.New(), uuid.New())

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})
}

func TestGetAndListInvoices(t *testing.T) {
	e := newEnv(t)

	t.Run("get returns the generated invoice", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)

		stored, err := e.get(t, draft.Id)

		require.NoError(t, err)
		assert.Equal(t, draft.Id, stored.Id)
		assert.Equal(t, draft.Rows, stored.Rows)
		assert.Equal(t, draft.Total, stored.Total)
	})

	t.Run("an unknown invoice is 404", func(t *testing.T) {
		_, err := e.get(t, uuid.New())

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})

	t.Run("list filters by customer and status and pages", func(t *testing.T) {
		service := e.newService(t, pricingUnit, stepFifteen)
		d := e.newCustomer(t)
		e.setPrice(t, d, service, perUnitPrice, currencyEUR, longAgo)
		e.insert(t, e.newAppointment(service, noonNinthMarch, "2026-03-09 13:00", line(d)))
		first := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)
		e.insert(t, e.newAppointment(service, noonTenthMarch, "2026-03-10 13:00", line(d)))
		second := e.mustGenerate(t, d.customerID, wholeMarchFrom, wholeMarchTo)
		_, err := e.send(t, first.Id)
		require.NoError(t, err)
		limit := pageLimit
		offset := 0
		onePage := 1
		sentStatus := api.InvoiceStatusQuery(api.Sent)
		draftStatus := api.InvoiceStatusQuery(api.Draft)

		list := func(params api.ListInvoicesParams) api.InvoiceList {
			response, listErr := e.handlers.ListInvoices(t.Context(), api.ListInvoicesRequestObject{Params: params})
			require.NoError(t, listErr)
			result, ok := response.(api.ListInvoices200JSONResponse)
			require.True(t, ok)

			return api.InvoiceList(result)
		}
		all := list(api.ListInvoicesParams{Limit: &limit, Offset: &offset, CustomerId: &d.customerID})
		sent := list(api.ListInvoicesParams{Limit: &limit, Offset: &offset, CustomerId: &d.customerID, Status: &sentStatus})
		drafts := list(api.ListInvoicesParams{Limit: &limit, Offset: &offset, CustomerId: &d.customerID, Status: &draftStatus})
		paged := list(api.ListInvoicesParams{Limit: &onePage, Offset: &offset, CustomerId: &d.customerID})

		assert.Equal(t, 2, all.Total)
		require.Len(t, all.Items, 2)
		assert.Equal(t, second.Id, all.Items[0].Id)
		assert.Equal(t, first.Id, all.Items[1].Id)
		require.Len(t, all.Items[0].Rows, 1)
		assert.Equal(t, 1, sent.Total)
		assert.Equal(t, first.Id, sent.Items[0].Id)
		assert.Equal(t, 1, drafts.Total)
		assert.Equal(t, second.Id, drafts.Items[0].Id)
		assert.Equal(t, 2, paged.Total)
		assert.Len(t, paged.Items, 1)
	})
}

func TestGenerateConcurrently(t *testing.T) {
	e := newEnv(t)

	t.Run("two concurrent generations create exactly one invoice", func(t *testing.T) {
		service := e.newService(t, pricingUnit, stepFifteen)
		d := e.newCustomer(t)
		e.setPrice(t, d, service, perUnitPrice, currencyEUR, longAgo)
		e.insert(t, e.newAppointment(service, morningTenth, "2026-03-10 10:00", line(d)))
		start := make(chan struct{})
		errs := make(chan error, concurrentRuns)
		var wg sync.WaitGroup
		for range concurrentRuns {
			wg.Go(func() {
				<-start
				_, err := e.handlers.GenerateInvoice(context.WithoutCancel(t.Context()), api.GenerateInvoiceRequestObject{
					Body: &api.InvoiceGenerateInput{CustomerId: d.customerID, PeriodFrom: day(t, wholeMarchFrom), PeriodTo: day(t, wholeMarchTo)},
				})
				errs <- err
			})
		}
		close(start)
		wg.Wait()
		close(errs)

		succeeded := 0
		for err := range errs {
			if err == nil {
				succeeded++

				continue
			}
			assert.ErrorIs(t, err, apperr.ErrInvalid)
			assert.Equal(t, apperr.ReasonNothingToBill, apperr.ReasonOf(err))
		}

		assert.Equal(t, 1, succeeded)
		assert.Equal(t, 1, e.countInvoices(t, d.customerID))
		var rows int
		require.NoError(t, e.pool.QueryRow(t.Context(), "SELECT count(*) FROM invoice_rows WHERE customer_id = @id", pgx.NamedArgs{"id": d.customerID}).Scan(&rows))
		assert.Equal(t, 1, rows)
	})

	t.Run("a generation waiting on another one that bills the same rows finds nothing to bill", func(t *testing.T) {
		service := e.newService(t, pricingUnit, stepFifteen)
		d := e.newCustomer(t)
		e.setPrice(t, d, service, perUnitPrice, currencyEUR, longAgo)
		appointmentID := e.insert(t, e.newAppointment(service, morningTenth, "2026-03-10 10:00", line(d)))
		ctx := context.WithoutCancel(t.Context())
		tx, err := e.pool.Begin(ctx)
		require.NoError(t, err)
		t.Cleanup(func() { _ = tx.Rollback(ctx) })
		var pid int32
		require.NoError(t, tx.QueryRow(ctx, "SELECT pg_backend_pid()").Scan(&pid))
		_, err = tx.Exec(ctx, "SELECT id FROM appointments WHERE id = @id FOR UPDATE", pgx.NamedArgs{"id": appointmentID})
		require.NoError(t, err)
		invoiceID := uuid.New()
		_, err = tx.Exec(ctx, "INSERT INTO invoices (id, customer_id, period_from, period_to, subtotal, total, currency) VALUES (@id, @customer_id, @from::date, @to::date, @price, @price, @currency)",
			pgx.NamedArgs{"id": invoiceID, "customer_id": d.customerID, "from": firstMarch, "to": lastMarch, "price": perUnitPrice, "currency": currencyEUR})
		require.NoError(t, err)
		_, err = tx.Exec(ctx, "INSERT INTO invoice_rows (invoice_id, customer_id, appointment_id, dog_id, service_date, service_name, pricing, qty, unit_price, price_source, amount, currency) VALUES (@invoice_id, @customer_id, @appointment_id, @dog_id, @service_date::date, @service_name, @pricing, 1, @price, 'list', @price, @currency)",
			pgx.NamedArgs{"invoice_id": invoiceID, "customer_id": d.customerID, "appointment_id": appointmentID, "dog_id": d.dogID, "service_date": tenthMarch, "service_name": namePrefix, "pricing": pricingUnit, "price": perUnitPrice, "currency": currencyEUR})
		require.NoError(t, err)
		generated := make(chan error, 1)
		go func() {
			_, generateErr := e.generate(t, d.customerID, wholeMarchFrom, wholeMarchTo)
			generated <- generateErr
		}()
		require.Eventually(t, func() bool {
			var blocked int
			countErr := e.pool.QueryRow(ctx, "SELECT count(*) FROM pg_stat_activity WHERE @pid = ANY(pg_blocking_pids(pid))", pgx.NamedArgs{"pid": pid}).Scan(&blocked)

			return countErr == nil && blocked > 0
		}, blockTimeout, blockPoll)

		require.NoError(t, tx.Commit(ctx))

		got := <-generated
		assert.ErrorIs(t, got, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonNothingToBill, apperr.ReasonOf(got))
		assert.Equal(t, 1, e.countInvoices(t, d.customerID))
	})
}

func TestUpdateInvalidDiscount(t *testing.T) {
	e := newEnv(t)
	const (
		percentOverLimit = 10001
		percentNegative  = -1
		amountNegative   = -1
	)

	t.Run("a percent discount above one hundred percent is invalid", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)

		_, err := e.update(t, draft.Id, api.InvoiceUpdateInput{Discount: percent(t, percentOverLimit)})

		require.ErrorIs(t, err, apperr.ErrInvalid)
		require.Equal(t, apperr.ReasonInvalid, apperr.ReasonOf(err))
	})

	t.Run("a negative percent discount is invalid", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)

		_, err := e.update(t, draft.Id, api.InvoiceUpdateInput{Discount: percent(t, percentNegative)})

		require.ErrorIs(t, err, apperr.ErrInvalid)
		require.Equal(t, apperr.ReasonInvalid, apperr.ReasonOf(err))
	})

	t.Run("a negative amount discount is invalid", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)

		_, err := e.update(t, draft.Id, api.InvoiceUpdateInput{Discount: amountDiscount(t, eur(amountNegative))})

		require.ErrorIs(t, err, apperr.ErrInvalid)
		require.Equal(t, apperr.ReasonInvalid, apperr.ReasonOf(err))
	})

	t.Run("a discount without a kind is invalid", func(t *testing.T) {
		draft := e.draftOfAppointments(t, amountPrice)

		_, err := e.update(t, draft.Id, api.InvoiceUpdateInput{Discount: &api.Discount{}})

		require.ErrorIs(t, err, apperr.ErrInvalid)
		require.Equal(t, apperr.ReasonInvalid, apperr.ReasonOf(err))
	})
}
