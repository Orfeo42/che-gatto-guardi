package prices_test

import (
	"context"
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
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/prices"
)

const (
	serviceDefaultPrice = 500
	serviceCurrency     = "EUR"

	namePrefix   = "test-price"
	currency     = "EUR"
	otherCoin    = "USD"
	dogName      = "Rex"
	pricingValue = "hourly"
	pageLimit    = 100
	smallPage    = 1
	priceCount   = 3
	firstAmount  = 1000
	nextAmount   = 1200
	priceYear    = 2026
)

type env struct {
	pool     *pgxpool.Pool
	handlers *prices.Handlers
}

func newEnv(t *testing.T) env {
	t.Helper()
	if testing.Short() {
		t.Skip("integration test needs Postgres")
	}

	pool, err := pgxpool.New(t.Context(), "")
	require.NoError(t, err)
	t.Cleanup(pool.Close)

	return env{pool: pool, handlers: prices.NewHandlers(pool, currency)}
}

func (e env) exec(t *testing.T, sql string, args pgx.NamedArgs) {
	t.Helper()
	_, err := e.pool.Exec(context.WithoutCancel(t.Context()), sql, args)
	require.NoError(t, err)
}

func (e env) createService(t *testing.T) uuid.UUID {
	t.Helper()
	id := uuid.New()
	e.exec(t, "INSERT INTO services (id, name, pricing, default_price, currency) VALUES (@id, @name, @pricing, @default_price, @currency)",
		pgx.NamedArgs{"id": id, "name": namePrefix + "-" + id.String(), "pricing": pricingValue, "default_price": serviceDefaultPrice, "currency": serviceCurrency})
	t.Cleanup(func() {
		e.exec(t, "DELETE FROM dog_prices WHERE service_id = @id", pgx.NamedArgs{"id": id})
		e.exec(t, "DELETE FROM services WHERE id = @id", pgx.NamedArgs{"id": id})
	})

	return id
}

func (e env) createDog(t *testing.T) uuid.UUID {
	t.Helper()
	customerID, dogID := uuid.New(), uuid.New()
	e.exec(t, "INSERT INTO customers (id, name) VALUES (@id, @name)", pgx.NamedArgs{"id": customerID, "name": namePrefix})
	t.Cleanup(func() { e.exec(t, "DELETE FROM customers WHERE id = @id", pgx.NamedArgs{"id": customerID}) })
	e.exec(t, "INSERT INTO dogs (id, customer_id, name) VALUES (@id, @customer_id, @name)",
		pgx.NamedArgs{"id": dogID, "customer_id": customerID, "name": dogName})
	t.Cleanup(func() { e.exec(t, "DELETE FROM dogs WHERE id = @id", pgx.NamedArgs{"id": dogID}) })

	return dogID
}

func day(month time.Month, dayOfMonth int) time.Time {
	return time.Date(priceYear, month, dayOfMonth, 0, 0, 0, 0, time.UTC)
}

func input(serviceID uuid.UUID, amount int64, coin string, validFrom time.Time) *api.CreateDogPriceJSONRequestBody {
	return &api.CreateDogPriceJSONRequestBody{
		ServiceId: serviceID,
		Price:     api.Money{AmountMinor: amount, Currency: coin},
		ValidFrom: openapi_types.Date{Time: validFrom},
	}
}

func (e env) createPrice(t *testing.T, dogID uuid.UUID, body *api.CreateDogPriceJSONRequestBody) api.DogPrice {
	t.Helper()
	resp, err := e.handlers.CreateDogPrice(t.Context(), api.CreateDogPriceRequestObject{DogId: dogID, Body: body})
	require.NoError(t, err)
	created, ok := resp.(api.CreateDogPrice201JSONResponse)
	require.True(t, ok)

	return api.DogPrice(created)
}

func TestCreateDogPrice(t *testing.T) {
	e := newEnv(t)
	dogID, serviceID := e.createDog(t), e.createService(t)

	created := e.createPrice(t, dogID, input(serviceID, firstAmount, currency, day(time.January, 1)))

	assert.Equal(t, dogID, created.DogId)
	assert.Equal(t, serviceID, created.ServiceId)
	assert.Equal(t, api.Money{AmountMinor: firstAmount, Currency: currency}, created.Price)
	assert.True(t, day(time.January, 1).Equal(created.ValidFrom.Time))
}

func TestCreateDogPriceUnknownParents(t *testing.T) {
	e := newEnv(t)
	dogID, serviceID := e.createDog(t), e.createService(t)

	t.Run("unknown dog", func(t *testing.T) {
		_, err := e.handlers.CreateDogPrice(t.Context(), api.CreateDogPriceRequestObject{
			DogId: uuid.New(),
			Body:  input(serviceID, firstAmount, currency, day(time.January, 1)),
		})

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})

	t.Run("unknown service", func(t *testing.T) {
		_, err := e.handlers.CreateDogPrice(t.Context(), api.CreateDogPriceRequestObject{
			DogId: dogID,
			Body:  input(uuid.New(), firstAmount, currency, day(time.January, 1)),
		})

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})
}

func TestCreateDogPriceDuplicate(t *testing.T) {
	e := newEnv(t)
	dogID, serviceID := e.createDog(t), e.createService(t)
	e.createPrice(t, dogID, input(serviceID, firstAmount, currency, day(time.January, 1)))

	_, err := e.handlers.CreateDogPrice(t.Context(), api.CreateDogPriceRequestObject{
		DogId: dogID,
		Body:  input(serviceID, nextAmount, currency, day(time.January, 1)),
	})

	require.ErrorIs(t, err, apperr.ErrConflict)
	require.Equal(t, apperr.ReasonAlreadyExists, apperr.ReasonOf(err))
}

func TestCreateDogPriceOtherCurrency(t *testing.T) {
	e := newEnv(t)
	dogID, serviceID := e.createDog(t), e.createService(t)

	_, err := e.handlers.CreateDogPrice(t.Context(), api.CreateDogPriceRequestObject{
		DogId: dogID,
		Body:  input(serviceID, firstAmount, otherCoin, day(time.January, 1)),
	})

	require.ErrorIs(t, err, apperr.ErrInvalid)
	require.Equal(t, apperr.ReasonCurrencyMismatch, apperr.ReasonOf(err))
}

func TestDeleteDogPrice(t *testing.T) {
	e := newEnv(t)
	dogID, serviceID := e.createDog(t), e.createService(t)
	created := e.createPrice(t, dogID, input(serviceID, firstAmount, currency, day(time.January, 1)))

	resp, err := e.handlers.DeleteDogPrice(t.Context(), api.DeleteDogPriceRequestObject{DogId: dogID, PriceId: created.Id})

	require.NoError(t, err)
	assert.IsType(t, api.DeleteDogPrice204Response{}, resp)
}

func TestDeleteDogPriceNotFound(t *testing.T) {
	e := newEnv(t)
	dogID, otherDogID, serviceID := e.createDog(t), e.createDog(t), e.createService(t)
	created := e.createPrice(t, dogID, input(serviceID, firstAmount, currency, day(time.January, 1)))

	t.Run("unknown price", func(t *testing.T) {
		_, err := e.handlers.DeleteDogPrice(t.Context(), api.DeleteDogPriceRequestObject{DogId: dogID, PriceId: uuid.New()})

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})

	t.Run("price of another dog", func(t *testing.T) {
		_, err := e.handlers.DeleteDogPrice(t.Context(), api.DeleteDogPriceRequestObject{DogId: otherDogID, PriceId: created.Id})

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})
}

func TestListDogPrices(t *testing.T) {
	e := newEnv(t)
	dogID, serviceID := e.createDog(t), e.createService(t)
	older := e.createPrice(t, dogID, input(serviceID, firstAmount, currency, day(time.January, 1)))
	newer := e.createPrice(t, dogID, input(serviceID, nextAmount, currency, day(time.March, 1)))
	otherService := e.createPrice(t, dogID, input(e.createService(t), firstAmount, currency, day(time.January, 1)))
	e.createPrice(t, e.createDog(t), input(serviceID, firstAmount, currency, day(time.January, 1)))

	limit, offset := pageLimit, 0
	resp, err := e.handlers.ListDogPrices(t.Context(), api.ListDogPricesRequestObject{DogId: dogID, Params: api.ListDogPricesParams{Limit: &limit, Offset: &offset}})
	require.NoError(t, err)
	list, ok := resp.(api.ListDogPrices200JSONResponse)
	require.True(t, ok)

	require.Equal(t, priceCount, list.Total)
	require.Len(t, list.Items, priceCount)
	assert.Equal(t, newer.Id, forService(list.Items, serviceID)[0].Id)
	assert.Equal(t, older.Id, forService(list.Items, serviceID)[1].Id)
	assert.Equal(t, otherService.Id, forService(list.Items, otherService.ServiceId)[0].Id)

	limit = smallPage
	resp, err = e.handlers.ListDogPrices(t.Context(), api.ListDogPricesRequestObject{DogId: dogID, Params: api.ListDogPricesParams{Limit: &limit, Offset: &offset}})
	require.NoError(t, err)
	paged, ok := resp.(api.ListDogPrices200JSONResponse)
	require.True(t, ok)
	assert.Len(t, paged.Items, smallPage)
	assert.Equal(t, priceCount, paged.Total)
}

func TestListDogPricesUnknownDog(t *testing.T) {
	e := newEnv(t)

	limit, offset := pageLimit, 0
	_, err := e.handlers.ListDogPrices(t.Context(), api.ListDogPricesRequestObject{DogId: uuid.New(), Params: api.ListDogPricesParams{Limit: &limit, Offset: &offset}})

	require.ErrorIs(t, err, apperr.ErrNotFound)
	require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
}

func forService(items []api.DogPrice, serviceID uuid.UUID) []api.DogPrice {
	var out []api.DogPrice
	for _, item := range items {
		if item.ServiceId == serviceID {
			out = append(out, item)
		}
	}

	return out
}

func TestCreateDogPriceNegativeAmount(t *testing.T) {
	e := newEnv(t)
	dogID, serviceID := e.createDog(t), e.createService(t)
	const negativeAmount = -1

	_, err := e.handlers.CreateDogPrice(t.Context(), api.CreateDogPriceRequestObject{
		DogId: dogID,
		Body:  input(serviceID, negativeAmount, currency, day(time.January, 1)),
	})

	require.ErrorIs(t, err, apperr.ErrInvalid)
	require.Equal(t, apperr.ReasonInvalid, apperr.ReasonOf(err))
}
