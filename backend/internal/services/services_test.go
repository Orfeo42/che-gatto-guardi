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

	return env{pool: pool, handlers: services.NewHandlers(pool)}
}

func (e env) exec(t *testing.T, sql string, args pgx.NamedArgs) {
	t.Helper()
	_, err := e.pool.Exec(context.WithoutCancel(t.Context()), sql, args)
	require.NoError(t, err)
}

func uniqueName() string {
	return namePrefix + "-" + uuid.NewString()
}

func (e env) createService(t *testing.T, name string, unit api.ServiceUnit) api.Service {
	t.Helper()
	resp, err := e.handlers.CreateService(t.Context(), api.CreateServiceRequestObject{Body: &api.CreateServiceJSONRequestBody{Name: name, Unit: unit}})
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

	created := e.createService(t, name, api.Hour)

	assert.Equal(t, name, created.Name)
	assert.Equal(t, api.Hour, created.Unit)
	assert.NotEqual(t, uuid.Nil, created.Id)
}

func TestCreateServiceDuplicateName(t *testing.T) {
	e := newEnv(t)
	name := uniqueName()
	e.createService(t, name, api.Visit)

	_, err := e.handlers.CreateService(t.Context(), api.CreateServiceRequestObject{Body: &api.CreateServiceJSONRequestBody{Name: name, Unit: api.Night}})

	require.ErrorIs(t, err, apperr.ErrConflict)
}

func TestUpdateService(t *testing.T) {
	e := newEnv(t)
	created := e.createService(t, uniqueName(), api.Visit)
	newName := uniqueName()

	resp, err := e.handlers.UpdateService(t.Context(), api.UpdateServiceRequestObject{
		ServiceId: created.Id,
		Body:      &api.UpdateServiceJSONRequestBody{Name: newName, Unit: api.Night},
	})

	require.NoError(t, err)
	updated, ok := resp.(api.UpdateService200JSONResponse)
	require.True(t, ok)
	assert.Equal(t, api.Service{Id: created.Id, Name: newName, Unit: api.Night, BillingStepMinutes: defaultStep}, api.Service(updated))
}

func TestUpdateServiceDuplicateName(t *testing.T) {
	e := newEnv(t)
	first := e.createService(t, uniqueName(), api.Visit)
	second := e.createService(t, uniqueName(), api.Visit)

	_, err := e.handlers.UpdateService(t.Context(), api.UpdateServiceRequestObject{
		ServiceId: second.Id,
		Body:      &api.UpdateServiceJSONRequestBody{Name: first.Name, Unit: api.Visit},
	})

	require.ErrorIs(t, err, apperr.ErrConflict)
}

func TestUpdateServiceUnknown(t *testing.T) {
	e := newEnv(t)

	_, err := e.handlers.UpdateService(t.Context(), api.UpdateServiceRequestObject{
		ServiceId: uuid.New(),
		Body:      &api.UpdateServiceJSONRequestBody{Name: uniqueName(), Unit: api.Visit},
	})

	require.ErrorIs(t, err, apperr.ErrNotFound)
}

func TestDeleteService(t *testing.T) {
	e := newEnv(t)
	created := e.createService(t, uniqueName(), api.Visit)

	resp, err := e.handlers.DeleteService(t.Context(), api.DeleteServiceRequestObject{ServiceId: created.Id})

	require.NoError(t, err)
	assert.IsType(t, api.DeleteService204Response{}, resp)
}

func TestDeleteServiceUnknown(t *testing.T) {
	e := newEnv(t)

	_, err := e.handlers.DeleteService(t.Context(), api.DeleteServiceRequestObject{ServiceId: uuid.New()})

	require.ErrorIs(t, err, apperr.ErrNotFound)
}

func TestDeleteServiceUsedByAppointment(t *testing.T) {
	e := newEnv(t)
	created := e.createService(t, uniqueName(), api.Visit)
	userID, appointmentID := uuid.New(), uuid.New()
	e.exec(t, "INSERT INTO users (id, oidc_subject, name, email, role) VALUES (@id, @subject, @name, @email, @role)",
		pgx.NamedArgs{"id": userID, "subject": "subject-" + userID.String(), "name": namePrefix, "email": emailValue, "role": roleValue})
	t.Cleanup(func() { e.exec(t, "DELETE FROM users WHERE id = @id", pgx.NamedArgs{"id": userID}) })
	e.exec(t, "INSERT INTO appointments (id, start_at, end_at, service_id, user_id) VALUES (@id, now(), now() + interval '1 hour', @service_id, @user_id)",
		pgx.NamedArgs{"id": appointmentID, "service_id": created.Id, "user_id": userID})
	t.Cleanup(func() { e.exec(t, "DELETE FROM appointments WHERE id = @id", pgx.NamedArgs{"id": appointmentID}) })

	_, err := e.handlers.DeleteService(t.Context(), api.DeleteServiceRequestObject{ServiceId: created.Id})

	require.ErrorIs(t, err, apperr.ErrForeignKey)
}

func TestDeleteServiceUsedByPrice(t *testing.T) {
	e := newEnv(t)
	created := e.createService(t, uniqueName(), api.Visit)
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
}

func TestListServices(t *testing.T) {
	e := newEnv(t)
	prefix := uniqueName()
	for _, suffix := range []string{"-c", "-a", "-b"} {
		e.createService(t, prefix+suffix, api.Visit)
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

	t.Run("created with no step defaults to 15", func(t *testing.T) {
		created := e.createService(t, uniqueName(), api.Hour)

		assert.Equal(t, defaultStep, created.BillingStepMinutes)
	})

	t.Run("created with a step keeps it", func(t *testing.T) {
		step := customStep
		resp, err := e.handlers.CreateService(t.Context(), api.CreateServiceRequestObject{
			Body: &api.CreateServiceJSONRequestBody{Name: uniqueName(), Unit: api.Hour, BillingStepMinutes: &step},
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
		created := e.createService(t, uniqueName(), api.Hour)
		step := updatedStep

		resp, err := e.handlers.UpdateService(t.Context(), api.UpdateServiceRequestObject{
			ServiceId: created.Id,
			Body:      &api.UpdateServiceJSONRequestBody{Name: created.Name, Unit: created.Unit, BillingStepMinutes: &step},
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
