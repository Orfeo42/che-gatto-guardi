package appointments_test

import (
	"context"
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/invoices"
)

const (
	previewStart     = "2026-03-10 09:00"
	hourlyDuration   = time.Hour + 20*time.Minute
	dailyDuration    = 48 * time.Hour
	hourlyQty        = "1.25"
	dailyQty         = "2.00"
	unitQty          = "1.00"
	hourlyGross      = 1125
	dailyGross       = 1800
	rowDiscount      = 100
	discountedHourly = 1025
	hugeDiscount     = 2000
	overrideHourly   = 1875
)

func (e env) previewInput(t *testing.T, serviceID uuid.UUID, duration time.Duration, dogs ...api.AppointmentPreviewDogInput) *api.AppointmentPreviewInput {
	t.Helper()
	start := e.inputAt(t, previewStart).StartAt
	end := start.Add(duration)

	return &api.AppointmentPreviewInput{StartAt: start, EndAt: &end, ServiceId: serviceID, Dogs: dogs}
}

func previewDog(dogID uuid.UUID) api.AppointmentPreviewDogInput {
	return api.AppointmentPreviewDogInput{DogId: dogID}
}

func (e env) preview(t *testing.T, body *api.AppointmentPreviewInput) (api.PreviewAppointmentResponseObject, error) {
	t.Helper()

	return e.handlers.PreviewAppointment(t.Context(), api.PreviewAppointmentRequestObject{Body: body})
}

func (e env) mustPreview(t *testing.T, body *api.AppointmentPreviewInput) []api.AppointmentPreviewDog {
	t.Helper()
	resp, err := e.preview(t, body)
	require.NoError(t, err)
	previewed, ok := resp.(api.PreviewAppointment200JSONResponse)
	require.True(t, ok)
	require.Len(t, previewed.Dogs, len(body.Dogs))

	return previewed.Dogs
}

func applied(amount int64, source api.PriceSource, pricing api.ServicePricing) api.AppliedPrice {
	return api.AppliedPrice{Price: eur(amount), PriceSource: source, Pricing: pricing}
}

func billed(qty string, gross, total int64) *api.AppointmentPreviewBilling {
	totalMoney := eur(total)

	return &api.AppointmentPreviewBilling{Qty: qty, Gross: eur(gross), Total: &totalMoney}
}

func (e env) rowCount(t *testing.T) int {
	t.Helper()
	var count int
	require.NoError(t, e.pool.QueryRow(t.Context(), "SELECT (SELECT count(*) FROM appointments) + (SELECT count(*) FROM appointment_dogs)").Scan(&count))

	return count
}

func TestPreviewAppointment(t *testing.T) {
	e := newEnv(t)

	t.Run("returns the dog price and the service default in the requested order", func(t *testing.T) {
		unpriced := e.createCustomerWithDog(t)
		priced := e.createCustomerWithDog(t)
		e.setDogPrice(t, priced.dogID, e.serviceID, dogPrice, currencyEUR, longAgo)

		got := e.mustPreview(t, e.previewInput(t, e.serviceID, hourlyDuration, previewDog(unpriced.dogID), previewDog(priced.dogID)))

		assert.Equal(t, unpriced.dogID, got[0].DogId)
		assert.Equal(t, applied(defaultPrice, api.Default, api.Hourly), got[0].Applied)
		assert.Equal(t, got[0].Applied, got[0].WithoutOverride)
		assert.Equal(t, priced.dogID, got[1].DogId)
		assert.Equal(t, applied(dogPrice, api.List, api.Hourly), got[1].Applied)
		assert.Equal(t, got[1].Applied, got[1].WithoutOverride)
	})

	t.Run("returns a price set by hand and the price it replaces", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		e.setDogPrice(t, fixture.dogID, e.serviceID, dogPrice, currencyEUR, longAgo)
		dog := previewDog(fixture.dogID)
		override := eur(priceAmount)
		dog.PriceOverride = &override

		got := e.mustPreview(t, e.previewInput(t, e.serviceID, hourlyDuration, dog))

		assert.Equal(t, applied(priceAmount, api.Override, api.Hourly), got[0].Applied)
		assert.Equal(t, applied(dogPrice, api.List, api.Hourly), got[0].WithoutOverride)
	})

	t.Run("keeps the saved price of an unchanged service after the default changed", func(t *testing.T) {
		serviceID := e.createService(t)
		fixture := e.createCustomerWithDog(t)
		body := e.input(futureStart(), stop(fixture.dogID, firstStop))
		body.ServiceId = serviceID
		created := e.create(t, body)
		e.setDefaultPrice(t, serviceID, changedPrice, currencyEUR)
		request := e.previewInput(t, serviceID, hourlyDuration, previewDog(fixture.dogID))
		newAppointment := e.mustPreview(t, request)
		request.AppointmentId = &created.Id

		got := e.mustPreview(t, request)

		assert.Equal(t, applied(changedPrice, api.Default, api.Hourly), newAppointment[0].Applied)
		assert.Equal(t, applied(defaultPrice, api.Default, api.Hourly), got[0].Applied)
		assert.Equal(t, got[0].Applied, got[0].WithoutOverride)
	})

	t.Run("looks the price up again when the service changes", func(t *testing.T) {
		otherService := e.createService(t)
		e.setDefaultPrice(t, otherService, changedPrice, currencyEUR)
		fixture := e.createCustomerWithDog(t)
		created := e.create(t, e.input(futureStart(), stop(fixture.dogID, firstStop)))
		request := e.previewInput(t, otherService, hourlyDuration, previewDog(fixture.dogID))
		request.AppointmentId = &created.Id

		got := e.mustPreview(t, request)

		assert.Equal(t, applied(changedPrice, api.Default, api.Hourly), got[0].Applied)
	})

	t.Run("looks a saved custom price up again when it is removed", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		dog := stop(fixture.dogID, firstStop)
		override := eur(priceAmount)
		dog.PriceOverride = &override
		created := e.create(t, e.input(futureStart(), dog))
		request := e.previewInput(t, e.serviceID, hourlyDuration, previewDog(fixture.dogID))
		request.AppointmentId = &created.Id

		got := e.mustPreview(t, request)

		assert.Equal(t, applied(defaultPrice, api.Default, api.Hourly), got[0].Applied)
		assert.Equal(t, got[0].Applied, got[0].WithoutOverride)
	})

	t.Run("keeps the saved pricing of a custom price after the service became daily", func(t *testing.T) {
		serviceID := e.createService(t)
		fixture := e.createCustomerWithDog(t)
		override := eur(priceAmount)
		saved := stop(fixture.dogID, firstStop)
		saved.PriceOverride = &override
		body := e.input(futureStart(), saved)
		body.ServiceId = serviceID
		created := e.create(t, body)
		e.setTerms(t, serviceID, api.Daily, defaultStep)
		e.setDefaultPrice(t, serviceID, changedPrice, currencyEUR)
		dog := previewDog(fixture.dogID)
		dog.PriceOverride = &override
		request := e.previewInput(t, serviceID, hourlyDuration, dog)
		request.AppointmentId = &created.Id

		got := e.mustPreview(t, request)
		body.StartAt, body.EndAt = request.StartAt, *request.EndAt
		updated := e.mustUpdate(t, created.Id, body)

		assert.Equal(t, applied(priceAmount, api.Override, api.Hourly), got[0].Applied)
		assert.Equal(t, billed(hourlyQty, overrideHourly, overrideHourly), got[0].Billing)
		assert.Equal(t, applied(changedPrice, api.Default, api.Daily), got[0].WithoutOverride)
		require.Len(t, updated.Dogs, 1)
		assert.Equal(t, got[0].Applied, api.AppliedPrice{Price: updated.Dogs[0].Price, PriceSource: updated.Dogs[0].PriceSource, Pricing: updated.Dogs[0].Pricing})
	})

	t.Run("takes the daily default when a custom price saved as hourly is removed", func(t *testing.T) {
		serviceID := e.createService(t)
		fixture := e.createCustomerWithDog(t)
		override := eur(priceAmount)
		saved := stop(fixture.dogID, firstStop)
		saved.PriceOverride = &override
		body := e.input(futureStart(), saved)
		body.ServiceId = serviceID
		created := e.create(t, body)
		e.setTerms(t, serviceID, api.Daily, defaultStep)
		e.setDefaultPrice(t, serviceID, changedPrice, currencyEUR)
		request := e.previewInput(t, serviceID, hourlyDuration, previewDog(fixture.dogID))
		request.AppointmentId = &created.Id

		got := e.mustPreview(t, request)
		body.StartAt, body.EndAt = request.StartAt, *request.EndAt
		body.Dogs = []api.AppointmentDogInput{stop(fixture.dogID, firstStop)}
		updated := e.mustUpdate(t, created.Id, body)

		assert.Equal(t, applied(changedPrice, api.Default, api.Daily), got[0].Applied)
		assert.Equal(t, got[0].Applied, got[0].WithoutOverride)
		assert.Equal(t, billed(unitQty, changedPrice, changedPrice), got[0].Billing)
		require.Len(t, updated.Dogs, 1)
		assert.Equal(t, got[0].Applied, api.AppliedPrice{Price: updated.Dogs[0].Price, PriceSource: updated.Dogs[0].PriceSource, Pricing: updated.Dogs[0].Pricing})
	})

	t.Run("previews an appointment that is done", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		created := e.create(t, e.input(pastStart(), stop(fixture.dogID, firstStop)))
		e.setStatus(t, created.Id, string(api.Done))
		request := e.previewInput(t, e.serviceID, hourlyDuration, previewDog(fixture.dogID))
		request.AppointmentId = &created.Id

		got := e.mustPreview(t, request)

		assert.Equal(t, applied(defaultPrice, api.Default, api.Hourly), got[0].Applied)
	})

	t.Run("bills an hourly service on the billing step", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)

		got := e.mustPreview(t, e.previewInput(t, e.serviceID, hourlyDuration, previewDog(fixture.dogID)))

		assert.Equal(t, billed(hourlyQty, hourlyGross, hourlyGross), got[0].Billing)
	})

	t.Run("bills a daily service per night", func(t *testing.T) {
		serviceID := e.createService(t)
		e.setTerms(t, serviceID, api.Daily, defaultStep)
		fixture := e.createCustomerWithDog(t)

		got := e.mustPreview(t, e.previewInput(t, serviceID, dailyDuration, previewDog(fixture.dogID)))

		assert.Equal(t, billed(dailyQty, dailyGross, dailyGross), got[0].Billing)
	})

	t.Run("bills a unit service once", func(t *testing.T) {
		serviceID := e.createService(t)
		e.setTerms(t, serviceID, api.Unit, defaultStep)
		fixture := e.createCustomerWithDog(t)

		got := e.mustPreview(t, e.previewInput(t, serviceID, dailyDuration, previewDog(fixture.dogID)))

		assert.Equal(t, billed(unitQty, defaultPrice, defaultPrice), got[0].Billing)
	})

	t.Run("returns no billing without an end", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		request := e.previewInput(t, e.serviceID, hourlyDuration, previewDog(fixture.dogID))
		request.EndAt = nil

		got := e.mustPreview(t, request)

		assert.Nil(t, got[0].Billing)
		assert.Equal(t, applied(defaultPrice, api.Default, api.Hourly), got[0].Applied)
	})

	t.Run("subtracts the discount from the total", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		dog := previewDog(fixture.dogID)
		discount := eur(rowDiscount)
		dog.Discount = &discount

		got := e.mustPreview(t, e.previewInput(t, e.serviceID, hourlyDuration, dog))

		assert.Equal(t, billed(hourlyQty, hourlyGross, discountedHourly), got[0].Billing)
	})

	t.Run("returns no total when the discount is larger than the gross amount", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		dog := previewDog(fixture.dogID)
		discount := eur(hugeDiscount)
		dog.Discount = &discount

		got := e.mustPreview(t, e.previewInput(t, e.serviceID, hourlyDuration, dog))

		assert.Equal(t, &api.AppointmentPreviewBilling{Qty: hourlyQty, Gross: eur(hourlyGross)}, got[0].Billing)
	})

	t.Run("writes nothing", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		created := e.create(t, e.input(futureStart(), stop(fixture.dogID, firstStop)))
		before := e.fetch(t, created.Id)
		rows := e.rowCount(t)
		upserts, deletes := len(e.sync.UpsertCalls()), len(e.sync.DeleteCalls())
		request := e.previewInput(t, e.serviceID, hourlyDuration, previewDog(fixture.dogID))
		request.AppointmentId = &created.Id

		e.mustPreview(t, request)

		assert.Equal(t, before, e.fetch(t, created.Id))
		assert.Equal(t, rows, e.rowCount(t))
		assert.Len(t, e.sync.UpsertCalls(), upserts)
		assert.Len(t, e.sync.DeleteCalls(), deletes)
	})

	t.Run("an unknown dog is not found", func(t *testing.T) {
		_, err := e.preview(t, e.previewInput(t, e.serviceID, hourlyDuration, previewDog(uuid.New())))

		require.ErrorIs(t, err, apperr.ErrNotFound)
		assert.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})

	t.Run("an unknown service is not found", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)

		_, err := e.preview(t, e.previewInput(t, uuid.New(), hourlyDuration, previewDog(fixture.dogID)))

		require.ErrorIs(t, err, apperr.ErrNotFound)
		assert.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})

	t.Run("an unknown appointment is not found", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		request := e.previewInput(t, e.serviceID, hourlyDuration, previewDog(fixture.dogID))
		unknown := uuid.New()
		request.AppointmentId = &unknown

		_, err := e.preview(t, request)

		require.ErrorIs(t, err, apperr.ErrNotFound)
		assert.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})

	t.Run("the same dog twice is invalid", func(t *testing.T) {
		dogID := uuid.New()

		_, err := e.preview(t, e.previewInput(t, e.serviceID, hourlyDuration, previewDog(dogID), previewDog(dogID)))

		require.ErrorIs(t, err, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonDuplicateDog, apperr.ReasonOf(err))
	})

	t.Run("a custom price in another currency is invalid", func(t *testing.T) {
		dog := previewDog(uuid.New())
		dog.PriceOverride = &api.Money{AmountMinor: priceAmount, Currency: currencyUSD}

		_, err := e.preview(t, e.previewInput(t, e.serviceID, hourlyDuration, dog))

		require.ErrorIs(t, err, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonCurrencyMismatch, apperr.ReasonOf(err))
	})

	t.Run("a discount in another currency is invalid", func(t *testing.T) {
		dog := previewDog(uuid.New())
		dog.Discount = &api.Money{AmountMinor: rowDiscount, Currency: currencyUSD}

		_, err := e.preview(t, e.previewInput(t, e.serviceID, hourlyDuration, dog))

		require.ErrorIs(t, err, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonCurrencyMismatch, apperr.ReasonOf(err))
	})

	t.Run("a dog price in another currency is invalid", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		e.setDogPrice(t, fixture.dogID, e.serviceID, dogPrice, currencyUSD, longAgo)

		_, err := e.preview(t, e.previewInput(t, e.serviceID, hourlyDuration, previewDog(fixture.dogID)))

		require.ErrorIs(t, err, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonCurrencyMismatch, apperr.ReasonOf(err))
	})

	t.Run("a default price in another currency is invalid", func(t *testing.T) {
		serviceID := e.createService(t)
		e.setDefaultPrice(t, serviceID, defaultPrice, currencyUSD)
		fixture := e.createCustomerWithDog(t)

		_, err := e.preview(t, e.previewInput(t, serviceID, hourlyDuration, previewDog(fixture.dogID)))

		require.ErrorIs(t, err, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonCurrencyMismatch, apperr.ReasonOf(err))
	})

	t.Run("an end that is not after the start is invalid", func(t *testing.T) {
		_, err := e.preview(t, e.previewInput(t, e.serviceID, 0, previewDog(uuid.New())))

		require.ErrorIs(t, err, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonInvalid, apperr.ReasonOf(err))
	})

	t.Run("a failing transaction is returned", func(t *testing.T) {
		ctx, cancel := context.WithCancel(t.Context())
		cancel()

		_, err := e.handlers.PreviewAppointment(ctx, api.PreviewAppointmentRequestObject{Body: e.previewInput(t, e.serviceID, hourlyDuration, previewDog(uuid.New()))})

		require.ErrorIs(t, err, context.Canceled)
	})
}

func TestPreviewMatchesSavedAndInvoiced(t *testing.T) {
	e := newEnv(t)
	handlers := invoices.NewHandlers(e.pool, currencyEUR, e.location)

	t.Run("hourly", func(t *testing.T) {
		serviceID := e.createService(t)
		fixture := e.createCustomerWithDog(t)
		e.requirePreviewMatches(t, handlers, serviceID, fixture, hourlyDuration)
	})

	t.Run("daily", func(t *testing.T) {
		serviceID := e.createService(t)
		e.setTerms(t, serviceID, api.Daily, defaultStep)
		fixture := e.createCustomerWithDog(t)
		e.requirePreviewMatches(t, handlers, serviceID, fixture, dailyDuration)
	})

	t.Run("unit", func(t *testing.T) {
		serviceID := e.createService(t)
		e.setTerms(t, serviceID, api.Unit, defaultStep)
		fixture := e.createCustomerWithDog(t)
		e.requirePreviewMatches(t, handlers, serviceID, fixture, hourlyDuration)
	})
}

func previewedTotal(t *testing.T, previewed []api.AppointmentPreviewDog) api.Money {
	t.Helper()
	require.Len(t, previewed, 1)
	require.NotNil(t, previewed[0].Billing)
	require.NotNil(t, previewed[0].Billing.Total)

	return *previewed[0].Billing.Total
}

func (e env) requirePreviewMatches(t *testing.T, handlers *invoices.Handlers, serviceID uuid.UUID, fixture customerFixture, duration time.Duration) {
	t.Helper()
	discount := eur(rowDiscount)
	dog := previewDog(fixture.dogID)
	dog.Discount = &discount
	request := e.previewInput(t, serviceID, duration, dog)
	previewed := e.mustPreview(t, request)

	saved := stop(fixture.dogID, firstStop)
	saved.Discount = &discount
	body := e.input(futureStart(), saved)
	body.ServiceId = serviceID
	body.StartAt = request.StartAt
	body.EndAt = *request.EndAt
	created := e.create(t, body)
	e.setStatus(t, created.Id, string(api.Done))
	t.Cleanup(func() {
		e.exec(t, "DELETE FROM invoices WHERE customer_id = @customer_id", pgx.NamedArgs{"customer_id": fixture.customerID})
	})
	resp, err := handlers.GenerateInvoice(t.Context(), api.GenerateInvoiceRequestObject{
		Body: &api.InvoiceGenerateInput{CustomerId: fixture.customerID, AppointmentIds: []uuid.UUID{created.Id}, ExpectedTotal: previewedTotal(t, previewed)},
	})
	require.NoError(t, err)
	invoice, ok := resp.(api.GenerateInvoice201JSONResponse)
	require.True(t, ok)

	require.Len(t, created.Dogs, 1)
	assert.Equal(t, previewed[0].Applied, api.AppliedPrice{Price: created.Dogs[0].Price, PriceSource: created.Dogs[0].PriceSource, Pricing: created.Dogs[0].Pricing})
	require.Len(t, invoice.Rows, 1)
	require.NotNil(t, previewed[0].Billing)
	require.NotNil(t, previewed[0].Billing.Total)
	assert.Equal(t, *previewed[0].Billing.Total, invoice.Rows[0].Amount)
	assert.Equal(t, previewed[0].Billing.Qty, invoice.Rows[0].Qty)
}
