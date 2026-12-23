package services_test

import (
	"context"
	"strings"
	"testing"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/services"
)

const (
	namePrefix   = "test-service"
	pageLimit    = 100
	smallPage    = 2
	serviceCount = 3
	roleValue    = "sitter"
	emailValue   = "service@example.com"

	defaultStep   = 15
	customStep    = 30
	updatedStep   = 45
	priceAmount   = 1500
	priceCurrency = "EUR"
	otherCurrency = "USD"
	updatedPrice  = 2500
)

type env struct {
	pool     *pgxpool.Pool
	handlers *services.Handlers
}

func newEnv(t *testing.T) env {
	t.Helper()
	if testing.Short() {
		t.Skip("integration test needs Postgres")
	}

	pool, err := pgxpool.New(t.Context(), "")
	require.NoError(t, err)
	t.Cleanup(pool.Close)

	return env{pool: pool, handlers: services.NewHandlers(pool, priceCurrency)}
}

func (e env) exec(t *testing.T, sql string, args pgx.NamedArgs) {
	t.Helper()
	_, err := e.pool.Exec(context.WithoutCancel(t.Context()), sql, args)
	require.NoError(t, err)
}

func price(amount int64) api.Money {
	return api.Money{AmountMinor: amount, Currency: priceCurrency}
}

func uniqueName() string {
	return namePrefix + "-" + uuid.NewString()
}

func (e env) createService(t *testing.T, name string, pricing api.ServicePricing) api.Service {
	t.Helper()
	resp, err := e.handlers.CreateService(t.Context(), api.CreateServiceRequestObject{Body: &api.CreateServiceJSONRequestBody{Name: name, Pricing: pricing, BillingStepMinutes: defaultStep, DefaultPrice: price(priceAmount)}})
	require.NoError(t, err)
	created, ok := resp.(api.CreateService201JSONResponse)
	require.True(t, ok)
	t.Cleanup(func() {
		e.exec(t, "DELETE FROM services WHERE id = @id", pgx.NamedArgs{"id": created.Id})
	})

	return api.Service(created)
}

func TestCreateService(t *testing.T) {
	e := newEnv(t)
	name := uniqueName()

	created := e.createService(t, name, api.Hourly)

	assert.Equal(t, name, created.Name)
	assert.Equal(t, api.Hourly, created.Pricing)
	assert.Equal(t, price(priceAmount), created.DefaultPrice)
	assert.NotEqual(t, uuid.Nil, created.Id)

	t.Run("a default price in another currency is invalid", func(t *testing.T) {
		_, err := e.handlers.CreateService(t.Context(), api.CreateServiceRequestObject{Body: &api.CreateServiceJSONRequestBody{
			Name: uniqueName(), Pricing: api.Unit, BillingStepMinutes: defaultStep,
			DefaultPrice: api.Money{AmountMinor: priceAmount, Currency: otherCurrency},
		}})

		require.ErrorIs(t, err, apperr.ErrInvalid)
		require.Equal(t, apperr.ReasonCurrencyMismatch, apperr.ReasonOf(err))
	})
}

func TestCreateServiceDuplicateName(t *testing.T) {
	e := newEnv(t)
	name := uniqueName()
	e.createService(t, name, api.Unit)

	_, err := e.handlers.CreateService(t.Context(), api.CreateServiceRequestObject{Body: &api.CreateServiceJSONRequestBody{Name: name, Pricing: api.Daily, BillingStepMinutes: defaultStep, DefaultPrice: price(priceAmount)}})

	require.ErrorIs(t, err, apperr.ErrConflict)
	require.Equal(t, apperr.ReasonAlreadyExists, apperr.ReasonOf(err))
}

func TestUpdateService(t *testing.T) {
	e := newEnv(t)
	created := e.createService(t, uniqueName(), api.Unit)
	newName := uniqueName()

	resp, err := e.handlers.UpdateService(t.Context(), api.UpdateServiceRequestObject{
		ServiceId: created.Id,
		Body:      &api.UpdateServiceJSONRequestBody{Name: newName, Pricing: api.Daily, BillingStepMinutes: defaultStep, DefaultPrice: price(updatedPrice)},
	})

	require.NoError(t, err)
	updated, ok := resp.(api.UpdateService200JSONResponse)
	require.True(t, ok)
	assert.Equal(t, api.Service{Id: created.Id, Name: newName, Pricing: api.Daily, BillingStepMinutes: defaultStep, DefaultPrice: price(updatedPrice)}, api.Service(updated))

	t.Run("a default price in another currency is invalid", func(t *testing.T) {
		_, err := e.handlers.UpdateService(t.Context(), api.UpdateServiceRequestObject{
			ServiceId: created.Id,
			Body: &api.UpdateServiceJSONRequestBody{
				Name: newName, Pricing: api.Daily, BillingStepMinutes: defaultStep,
				DefaultPrice: api.Money{AmountMinor: priceAmount, Currency: otherCurrency},
			},
		})

		require.ErrorIs(t, err, apperr.ErrInvalid)
		require.Equal(t, apperr.ReasonCurrencyMismatch, apperr.ReasonOf(err))
	})
}

func TestUpdateServiceDuplicateName(t *testing.T) {
	e := newEnv(t)
	first := e.createService(t, uniqueName(), api.Unit)
	second := e.createService(t, uniqueName(), api.Unit)

	_, err := e.handlers.UpdateService(t.Context(), api.UpdateServiceRequestObject{
		ServiceId: second.Id,
		Body:      &api.UpdateServiceJSONRequestBody{Name: first.Name, Pricing: api.Unit, BillingStepMinutes: defaultStep, DefaultPrice: price(priceAmount)},
	})

	require.ErrorIs(t, err, apperr.ErrConflict)
	require.Equal(t, apperr.ReasonAlreadyExists, apperr.ReasonOf(err))
}

func TestUpdateServiceUnknown(t *testing.T) {
	e := newEnv(t)

	_, err := e.handlers.UpdateService(t.Context(), api.UpdateServiceRequestObject{
		ServiceId: uuid.New(),
		Body:      &api.UpdateServiceJSONRequestBody{Name: uniqueName(), Pricing: api.Unit, BillingStepMinutes: defaultStep, DefaultPrice: price(priceAmount)},
	})

	require.ErrorIs(t, err, apperr.ErrNotFound)
	require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
}

func TestDeleteService(t *testing.T) {
	e := newEnv(t)
	created := e.createService(t, uniqueName(), api.Unit)

	resp, err := e.handlers.DeleteService(t.Context(), api.DeleteServiceRequestObject{ServiceId: created.Id})

	require.NoError(t, err)
	assert.IsType(t, api.DeleteService204Response{}, resp)
}

func TestDeleteServiceUnknown(t *testing.T) {
	e := newEnv(t)

	_, err := e.handlers.DeleteService(t.Context(), api.DeleteServiceRequestObject{ServiceId: uuid.New()})

	require.ErrorIs(t, err, apperr.ErrNotFound)
	require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
}

func TestDeleteServiceUsedByAppointment(t *testing.T) {
	e := newEnv(t)
	created := e.createService(t, uniqueName(), api.Unit)
	userID, appointmentID := uuid.New(), uuid.New()
	e.exec(t, "INSERT INTO users (id, oidc_subject, name, email, role) VALUES (@id, @subject, @name, @email, @role)",
		pgx.NamedArgs{"id": userID, "subject": "subject-" + userID.String(), "name": namePrefix, "email": emailValue, "role": roleValue})
	t.Cleanup(func() { e.exec(t, "DELETE FROM users WHERE id = @id", pgx.NamedArgs{"id": userID}) })
	e.exec(t, "INSERT INTO appointments (id, start_at, end_at, service_id, user_id) VALUES (@id, now(), now() + interval '1 hour', @service_id, @user_id)",
		pgx.NamedArgs{"id": appointmentID, "service_id": created.Id, "user_id": userID})
	t.Cleanup(func() { e.exec(t, "DELETE FROM appointments WHERE id = @id", pgx.NamedArgs{"id": appointmentID}) })

	_, err := e.handlers.DeleteService(t.Context(), api.DeleteServiceRequestObject{ServiceId: created.Id})

	require.ErrorIs(t, err, apperr.ErrForeignKey)
	require.Equal(t, apperr.ReasonStillReferenced, apperr.ReasonOf(err))
}

func TestDeleteServiceUsedByPrice(t *testing.T) {
	e := newEnv(t)
	created := e.createService(t, uniqueName(), api.Unit)
	customerID, dogID, priceID := uuid.New(), uuid.New(), uuid.New()
	e.exec(t, "INSERT INTO customers (id, name) VALUES (@id, @name)", pgx.NamedArgs{"id": customerID, "name": namePrefix})
	t.Cleanup(func() { e.exec(t, "DELETE FROM customers WHERE id = @id", pgx.NamedArgs{"id": customerID}) })
	e.exec(t, "INSERT INTO dogs (id, customer_id, name) VALUES (@id, @customer_id, @name)",
		pgx.NamedArgs{"id": dogID, "customer_id": customerID, "name": namePrefix})
	t.Cleanup(func() { e.exec(t, "DELETE FROM dogs WHERE id = @id", pgx.NamedArgs{"id": dogID}) })
	e.exec(t, "INSERT INTO dog_prices (id, dog_id, service_id, amount, currency, valid_from) VALUES (@id, @dog_id, @service_id, @amount, @currency, current_date)",
		pgx.NamedArgs{"id": priceID, "dog_id": dogID, "service_id": created.Id, "amount": priceAmount, "currency": priceCurrency})
	t.Cleanup(func() { e.exec(t, "DELETE FROM dog_prices WHERE id = @id", pgx.NamedArgs{"id": priceID}) })

	_, err := e.handlers.DeleteService(t.Context(), api.DeleteServiceRequestObject{ServiceId: created.Id})

	require.ErrorIs(t, err, apperr.ErrForeignKey)
	require.Equal(t, apperr.ReasonStillReferenced, apperr.ReasonOf(err))
}

func TestListServices(t *testing.T) {
	e := newEnv(t)
	prefix := uniqueName()
	for _, suffix := range []string{"-c", "-a", "-b"} {
		e.createService(t, prefix+suffix, api.Unit)
	}

	limit, offset := pageLimit, 0
	resp, err := e.handlers.ListServices(t.Context(), api.ListServicesRequestObject{Params: api.ListServicesParams{Limit: &limit, Offset: &offset}})
	require.NoError(t, err)
	list, ok := resp.(api.ListServices200JSONResponse)
	require.True(t, ok)

	var names []string
	for _, item := range list.Items {
		if strings.HasPrefix(item.Name, prefix) {
			names = append(names, item.Name)
		}
	}
	assert.Equal(t, []string{prefix + "-a", prefix + "-b", prefix + "-c"}, names)
	assert.GreaterOrEqual(t, list.Total, serviceCount)

	limit, offset = smallPage, 0
	resp, err = e.handlers.ListServices(t.Context(), api.ListServicesRequestObject{Params: api.ListServicesParams{Limit: &limit, Offset: &offset}})
	require.NoError(t, err)
	paged, ok := resp.(api.ListServices200JSONResponse)
	require.True(t, ok)
	assert.Len(t, paged.Items, smallPage)
	assert.Equal(t, list.Total, paged.Total)
}

func TestServiceBillingStep(t *testing.T) {
	e := newEnv(t)

	t.Run("created with a step keeps it", func(t *testing.T) {
		resp, err := e.handlers.CreateService(t.Context(), api.CreateServiceRequestObject{
			Body: &api.CreateServiceJSONRequestBody{Name: uniqueName(), Pricing: api.Hourly, BillingStepMinutes: customStep, DefaultPrice: price(priceAmount)},
		})
		require.NoError(t, err)
		created, ok := resp.(api.CreateService201JSONResponse)
		require.True(t, ok)
		t.Cleanup(func() {
			e.exec(t, "DELETE FROM services WHERE id = @id", pgx.NamedArgs{"id": created.Id})
		})

		assert.Equal(t, customStep, created.BillingStepMinutes)
	})

	t.Run("updated step is persisted", func(t *testing.T) {
		created := e.createService(t, uniqueName(), api.Hourly)

		resp, err := e.handlers.UpdateService(t.Context(), api.UpdateServiceRequestObject{
			ServiceId: created.Id,
			Body:      &api.UpdateServiceJSONRequestBody{Name: created.Name, Pricing: created.Pricing, BillingStepMinutes: updatedStep, DefaultPrice: price(priceAmount)},
		})

		require.NoError(t, err)
		updated, ok := resp.(api.UpdateService200JSONResponse)
		require.True(t, ok)
		assert.Equal(t, updatedStep, updated.BillingStepMinutes)

		limit, offset := pageLimit, 0
		listed, err := e.handlers.ListServices(t.Context(), api.ListServicesRequestObject{Params: api.ListServicesParams{Limit: &limit, Offset: &offset}})
		require.NoError(t, err)
		list, ok := listed.(api.ListServices200JSONResponse)
		require.True(t, ok)
		var steps []int
		for _, item := range list.Items {
			if item.Id == created.Id {
				steps = append(steps, item.BillingStepMinutes)
			}
		}
		assert.Equal(t, []int{updatedStep}, steps)
	})
}

func TestServiceBillingStepOutOfRange(t *testing.T) {
	e := newEnv(t)
	const outOfRangeStep = 0

	t.Run("creating with a step the database rejects is invalid", func(t *testing.T) {
		_, err := e.handlers.CreateService(t.Context(), api.CreateServiceRequestObject{Body: &api.CreateServiceJSONRequestBody{Name: uniqueName(), Pricing: api.Unit, BillingStepMinutes: outOfRangeStep, DefaultPrice: price(priceAmount)}})

		require.ErrorIs(t, err, apperr.ErrInvalid)
		require.Equal(t, apperr.ReasonInvalid, apperr.ReasonOf(err))
	})

	t.Run("updating to a step the database rejects is invalid", func(t *testing.T) {
		created := e.createService(t, uniqueName(), api.Unit)

		_, err := e.handlers.UpdateService(t.Context(), api.UpdateServiceRequestObject{
			ServiceId: created.Id,
			Body:      &api.UpdateServiceJSONRequestBody{Name: created.Name, Pricing: api.Unit, BillingStepMinutes: outOfRangeStep, DefaultPrice: price(priceAmount)},
		})

		require.ErrorIs(t, err, apperr.ErrInvalid)
		require.Equal(t, apperr.ReasonInvalid, apperr.ReasonOf(err))
	})
}
