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

	t.Run("fixed prices are returned without a lookup", func(t *testing.T) {
		dogID := uuid.New()
		request := e.priceRequest(uuid.New(), dogID)
		request.Fixed = map[uuid.UUID]appointments.Price{dogID: {Amount: priceAmount, Source: db.PriceSourceOverride}}

		got, err := appointments.ResolvePrices(t.Context(), nil, request)

		require.NoError(t, err)
		assert.Equal(t, request.Fixed, got)
	})

	t.Run("each dog gets its own price or else the default price", func(t *testing.T) {
		priced := e.createCustomerWithDog(t)
		unpriced := e.createCustomerWithDog(t)
		e.setDogPrice(t, priced.dogID, e.serviceID, dogPrice, currencyEUR, longAgo)

		got, err := appointments.ResolvePrices(t.Context(), queries, e.priceRequest(e.serviceID, priced.dogID, unpriced.dogID))

		require.NoError(t, err)
		assert.Equal(t, map[uuid.UUID]appointments.Price{
			priced.dogID:   {Amount: dogPrice, Source: db.PriceSourceList},
			unpriced.dogID: {Amount: defaultPrice, Source: db.PriceSourceDefault},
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

	t.Run("a failing price query is returned", func(t *testing.T) {
		ctx, cancel := context.WithCancel(t.Context())
		cancel()

		_, err := appointments.ResolvePrices(ctx, queries, e.priceRequest(e.serviceID, uuid.New()))

		require.ErrorIs(t, err, context.Canceled)
	})
}
