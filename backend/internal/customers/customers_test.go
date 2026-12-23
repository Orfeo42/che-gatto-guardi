package customers_test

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
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/customers"
)

const (
	namePrefix   = "test-customer"
	phoneValue   = "+39 333 0000000"
	emailValue   = "customer@example.com"
	notesValue   = "likes cats"
	labelHome    = "Home"
	labelWork    = "Work"
	labelHoliday = "Holiday"
	streetValue  = "Via Roma 1"
	cityValue    = "Milano"
	zipValue     = "20100"
	pageLimit    = 100
	smallPage    = 2
	customerRows = 3
	percentName  = "100%"
	plainName    = "100x"
	dogName      = "Rex"
	pricingValue = "hourly"

	serviceDefaultPrice = 500
	serviceCurrency     = "EUR"
	servicePriceSource  = "default"
	serviceStepMinutes  = 15
	roleValue           = "sitter"
	currencyEUR         = "EUR"
	firstStop           = 1
)

type env struct {
	pool     *pgxpool.Pool
	handlers *customers.Handlers
}

func newEnv(t *testing.T) env {
	t.Helper()
	if testing.Short() {
		t.Skip("integration test needs Postgres")
	}

	pool, err := pgxpool.New(t.Context(), "")
	require.NoError(t, err)
	t.Cleanup(pool.Close)

	return env{pool: pool, handlers: customers.NewHandlers(pool)}
}

func (e env) exec(t *testing.T, sql string, args pgx.NamedArgs) {
	t.Helper()
	_, err := e.pool.Exec(context.WithoutCancel(t.Context()), sql, args)
	require.NoError(t, err)
}

func (e env) createCustomer(t *testing.T, name string) api.Customer {
	t.Helper()
	resp, err := e.handlers.CreateCustomer(t.Context(), api.CreateCustomerRequestObject{Body: &api.CreateCustomerJSONRequestBody{Name: name}})
	require.NoError(t, err)
	created, ok := resp.(api.CreateCustomer201JSONResponse)
	require.True(t, ok)
	t.Cleanup(func() {
		e.exec(t, "DELETE FROM customers WHERE id = @id", pgx.NamedArgs{"id": created.Id})
	})

	return api.Customer(created)
}

func uniqueName() string {
	return namePrefix + "-" + uuid.NewString()
}

func page(limit, offset int) (*int, *int) {
	return &limit, &offset
}

func (e env) listCustomers(t *testing.T, q string, limit, offset int) api.CustomerList {
	t.Helper()
	limitPtr, offsetPtr := page(limit, offset)
	resp, err := e.handlers.ListCustomers(t.Context(), api.ListCustomersRequestObject{
		Params: api.ListCustomersParams{Q: &q, Limit: limitPtr, Offset: offsetPtr},
	})
	require.NoError(t, err)
	list, ok := resp.(api.ListCustomers200JSONResponse)
	require.True(t, ok)

	return api.CustomerList(list)
}

func TestCustomerCRUD(t *testing.T) {
	e := newEnv(t)
	name := uniqueName()
	phone, email, notes := phoneValue, emailValue, notesValue

	createResp, err := e.handlers.CreateCustomer(t.Context(), api.CreateCustomerRequestObject{
		Body: &api.CreateCustomerJSONRequestBody{Name: name, Phone: &phone, Email: &email, Notes: &notes},
	})
	require.NoError(t, err)
	created, ok := createResp.(api.CreateCustomer201JSONResponse)
	require.True(t, ok)
	t.Cleanup(func() {
		e.exec(t, "DELETE FROM customers WHERE id = @id", pgx.NamedArgs{"id": created.Id})
	})
	assert.Equal(t, name, created.Name)
	assert.Equal(t, &phone, created.Phone)
	assert.Equal(t, &email, created.Email)
	assert.Equal(t, &notes, created.Notes)

	getResp, err := e.handlers.GetCustomer(t.Context(), api.GetCustomerRequestObject{CustomerId: created.Id})
	require.NoError(t, err)
	assert.Equal(t, api.GetCustomer200JSONResponse(created), getResp)

	renamed := uniqueName()
	updateResp, err := e.handlers.UpdateCustomer(t.Context(), api.UpdateCustomerRequestObject{
		CustomerId: created.Id,
		Body:       &api.UpdateCustomerJSONRequestBody{Name: renamed},
	})
	require.NoError(t, err)
	updated, ok := updateResp.(api.UpdateCustomer200JSONResponse)
	require.True(t, ok)
	assert.Equal(t, created.Id, updated.Id)
	assert.Equal(t, renamed, updated.Name)
	assert.Nil(t, updated.Phone)
	assert.Nil(t, updated.Email)
	assert.Nil(t, updated.Notes)

	deleteResp, err := e.handlers.DeleteCustomer(t.Context(), api.DeleteCustomerRequestObject{CustomerId: created.Id})
	require.NoError(t, err)
	assert.Equal(t, api.DeleteCustomer204Response{}, deleteResp)

	_, err = e.handlers.GetCustomer(t.Context(), api.GetCustomerRequestObject{CustomerId: created.Id})
	require.ErrorIs(t, err, apperr.ErrNotFound)
	require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
}

func TestCustomerNotFound(t *testing.T) {
	e := newEnv(t)
	missing := uuid.New()

	_, err := e.handlers.GetCustomer(t.Context(), api.GetCustomerRequestObject{CustomerId: missing})
	require.ErrorIs(t, err, apperr.ErrNotFound)
	require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))

	_, err = e.handlers.UpdateCustomer(t.Context(), api.UpdateCustomerRequestObject{
		CustomerId: missing,
		Body:       &api.UpdateCustomerJSONRequestBody{Name: uniqueName()},
	})
	require.ErrorIs(t, err, apperr.ErrNotFound)
	require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))

	_, err = e.handlers.DeleteCustomer(t.Context(), api.DeleteCustomerRequestObject{CustomerId: missing})
	require.ErrorIs(t, err, apperr.ErrNotFound)
	require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
}

func TestListCustomersSearchAndPaging(t *testing.T) {
	e := newEnv(t)
	token := uuid.NewString()
	names := make([]string, 0, customerRows)
	for _, suffix := range []string{"c", "a", "b"} {
		names = append(names, token+"-"+suffix)
	}
	for _, name := range names {
		e.createCustomer(t, name)
	}

	t.Run("search is case-insensitive and ordered by name", func(t *testing.T) {
		list := e.listCustomers(t, strings.ToUpper(token), pageLimit, 0)

		assert.Equal(t, customerRows, list.Total)
		got := make([]string, 0, len(list.Items))
		for _, item := range list.Items {
			got = append(got, item.Name)
		}
		assert.Equal(t, []string{token + "-a", token + "-b", token + "-c"}, got)
	})

	t.Run("paging slices the result and keeps the total", func(t *testing.T) {
		first := e.listCustomers(t, token, smallPage, 0)
		second := e.listCustomers(t, token, smallPage, smallPage)

		assert.Equal(t, customerRows, first.Total)
		assert.Equal(t, customerRows, second.Total)
		require.Len(t, first.Items, smallPage)
		require.Len(t, second.Items, 1)
		assert.Equal(t, token+"-a", first.Items[0].Name)
		assert.Equal(t, token+"-c", second.Items[0].Name)
	})

	t.Run("search without match is empty", func(t *testing.T) {
		list := e.listCustomers(t, uuid.NewString(), pageLimit, 0)

		assert.Equal(t, 0, list.Total)
		assert.Empty(t, list.Items)
	})

	t.Run("percent in the search is literal", func(t *testing.T) {
		unique := uuid.NewString()
		e.createCustomer(t, unique+percentName)
		e.createCustomer(t, unique+plainName)

		list := e.listCustomers(t, unique+percentName, pageLimit, 0)

		require.Len(t, list.Items, 1)
		assert.Equal(t, unique+percentName, list.Items[0].Name)
		assert.Equal(t, 1, list.Total)
	})
}

func TestDeleteCustomerWithDogs(t *testing.T) {
	e := newEnv(t)
	customer := e.createCustomer(t, uniqueName())
	dogID := uuid.New()
	e.exec(t, "INSERT INTO dogs (id, customer_id, name) VALUES (@id, @customer_id, @name)",
		pgx.NamedArgs{"id": dogID, "customer_id": customer.Id, "name": dogName})
	t.Cleanup(func() {
		e.exec(t, "DELETE FROM dogs WHERE id = @id", pgx.NamedArgs{"id": dogID})
	})

	_, err := e.handlers.DeleteCustomer(t.Context(), api.DeleteCustomerRequestObject{CustomerId: customer.Id})

	require.ErrorIs(t, err, apperr.ErrForeignKey)
	require.Equal(t, apperr.ReasonStillReferenced, apperr.ReasonOf(err))
	_, err = e.handlers.GetCustomer(t.Context(), api.GetCustomerRequestObject{CustomerId: customer.Id})
	require.NoError(t, err)
}

func TestDeleteCustomerCascadesAddresses(t *testing.T) {
	e := newEnv(t)
	customer := e.createCustomer(t, uniqueName())
	address := e.createAddress(t, customer.Id, labelHome, false)

	_, err := e.handlers.DeleteCustomer(t.Context(), api.DeleteCustomerRequestObject{CustomerId: customer.Id})
	require.NoError(t, err)

	var remaining int
	row := e.pool.QueryRow(t.Context(), "SELECT count(*) FROM customer_addresses WHERE id = @id", pgx.NamedArgs{"id": address.Id})
	require.NoError(t, row.Scan(&remaining))
	assert.Equal(t, 0, remaining)
}
