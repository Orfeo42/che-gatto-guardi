package appointments_test

import (
	"context"
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/appointments"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
)

func (e env) priceRequest(serviceID uuid.UUID, dogIDs ...uuid.UUID) appointments.PriceRequest {
	return appointments.PriceRequest{
		ServiceID: serviceID,
		StartAt:   time.Now(),
		Location:  e.location,
		Currency:  currencyEUR,
		DogIDs:    dogIDs,
	}
}

func TestResolvePrices(t *testing.T) {
	e := newEnv(t)
	queries := db.New(e.pool)

	t.Run("saved prices and new overrides of saved dogs are returned without a lookup", func(t *testing.T) {
		keptDog, overriddenDog := uuid.New(), uuid.New()
		request := e.priceRequest(uuid.New(), keptDog, overriddenDog)
		saved := db.AppointmentDog{Price: dogPrice, PriceSource: db.PriceSourceList, Pricing: db.ServicePricingDaily, BillingStepMinutes: changedStep, Currency: currencyEUR}
		request.Saved = map[uuid.UUID]db.AppointmentDog{keptDog: saved, overriddenDog: saved}
		request.Overrides = map[uuid.UUID]int64{overriddenDog: priceAmount}

		got, err := appointments.ResolvePrices(t.Context(), nil, request)

		require.NoError(t, err)
		assert.Equal(t, map[uuid.UUID]appointments.Price{
			keptDog:       {Amount: dogPrice, Source: db.PriceSourceList, Pricing: db.ServicePricingDaily, BillingStepMinutes: changedStep},
			overriddenDog: {Amount: priceAmount, Source: db.PriceSourceOverride, Pricing: db.ServicePricingDaily, BillingStepMinutes: changedStep},
		}, got)
	})

	t.Run("an override of a new dog takes the current terms of the service", func(t *testing.T) {
		dogID := uuid.New()
		request := e.priceRequest(e.serviceID, dogID)
		request.Overrides = map[uuid.UUID]int64{dogID: priceAmount}

		got, err := appointments.ResolvePrices(t.Context(), queries, request)

		require.NoError(t, err)
		assert.Equal(t, map[uuid.UUID]appointments.Price{
			dogID: {Amount: priceAmount, Source: db.PriceSourceOverride, Pricing: db.ServicePricingHourly, BillingStepMinutes: defaultStep},
		}, got)
	})

	t.Run("a removed override is looked up again", func(t *testing.T) {
		dogID := uuid.New()
		request := e.priceRequest(e.serviceID, dogID)
		request.Saved = map[uuid.UUID]db.AppointmentDog{dogID: {Price: priceAmount, PriceSource: db.PriceSourceOverride, Pricing: db.ServicePricingDaily, BillingStepMinutes: changedStep, Currency: currencyEUR}}

		got, err := appointments.ResolvePrices(t.Context(), queries, request)

		require.NoError(t, err)
		assert.Equal(t, map[uuid.UUID]appointments.Price{
			dogID: {Amount: defaultPrice, Source: db.PriceSourceDefault, Pricing: db.ServicePricingHourly, BillingStepMinutes: defaultStep},
		}, got)
	})

	t.Run("a kept price in another currency is invalid", func(t *testing.T) {
		dogID := uuid.New()
		request := e.priceRequest(e.serviceID, dogID)
		request.Saved = map[uuid.UUID]db.AppointmentDog{dogID: {PriceSource: db.PriceSourceList, Currency: currencyUSD}}

		_, err := appointments.ResolvePrices(t.Context(), queries, request)

		require.ErrorIs(t, err, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonCurrencyMismatch, apperr.ReasonOf(err))
	})

	t.Run("each dog gets its own price or else the default price", func(t *testing.T) {
		priced := e.createCustomerWithDog(t)
		unpriced := e.createCustomerWithDog(t)
		e.setDogPrice(t, priced.dogID, e.serviceID, dogPrice, currencyEUR, longAgo)

		got, err := appointments.ResolvePrices(t.Context(), queries, e.priceRequest(e.serviceID, priced.dogID, unpriced.dogID))

		require.NoError(t, err)
		assert.Equal(t, map[uuid.UUID]appointments.Price{
			priced.dogID:   {Amount: dogPrice, Source: db.PriceSourceList, Pricing: db.ServicePricingHourly, BillingStepMinutes: defaultStep},
			unpriced.dogID: {Amount: defaultPrice, Source: db.PriceSourceDefault, Pricing: db.ServicePricingHourly, BillingStepMinutes: defaultStep},
		}, got)
	})

	t.Run("a dog price in another currency is invalid", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		e.setDogPrice(t, fixture.dogID, e.serviceID, dogPrice, currencyUSD, longAgo)

		_, err := appointments.ResolvePrices(t.Context(), queries, e.priceRequest(e.serviceID, fixture.dogID))

		require.ErrorIs(t, err, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonCurrencyMismatch, apperr.ReasonOf(err))
	})

	t.Run("a default price in another currency is invalid", func(t *testing.T) {
		serviceID := e.createService(t)
		e.setDefaultPrice(t, serviceID, defaultPrice, currencyUSD)

		_, err := appointments.ResolvePrices(t.Context(), queries, e.priceRequest(serviceID, uuid.New()))

		require.ErrorIs(t, err, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonCurrencyMismatch, apperr.ReasonOf(err))
	})

	t.Run("an unknown service is not found", func(t *testing.T) {
		_, err := appointments.ResolvePrices(t.Context(), queries, e.priceRequest(uuid.New(), uuid.New()))

		require.ErrorIs(t, err, apperr.ErrNotFound)
		assert.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})

	t.Run("a failing query is returned", func(t *testing.T) {
		ctx, cancel := context.WithCancel(t.Context())
		cancel()

		_, err := appointments.ResolvePrices(ctx, queries, e.priceRequest(e.serviceID, uuid.New()))

		require.ErrorIs(t, err, context.Canceled)
	})
}
