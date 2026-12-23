package seed_test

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
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db/dbtest"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/invoices"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/migrate"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/seed"
)

const (
	currency = "EUR"
	timezone = "Europe/Rome"

	seedYear  = 2026
	seedMonth = time.March
	midDay    = 18
	firstDay  = 1
	noon      = 12

	lastDayOfPreviousMonth = 0

	wantUsers           = 1
	wantCustomers       = 4
	wantAddresses       = 5
	wantDogs            = 6
	wantServices        = 3
	wantPrices          = 9
	wantAppointments    = 29
	wantAppointmentDogs = 31
	wantDone            = 20
	wantDoneDogs        = 21
	wantLastMonthDogs   = 14
	wantNoShow          = 1
	wantCancelled       = 1
	wantScheduled       = 7

	countRows = `SELECT
  (SELECT count(*) FROM users),
  (SELECT count(*) FROM customers),
  (SELECT count(*) FROM customer_addresses),
  (SELECT count(*) FROM dogs),
  (SELECT count(*) FROM services),
  (SELECT count(*) FROM dog_prices),
  (SELECT count(*) FROM appointments),
  (SELECT count(*) FROM appointment_dogs),
  (SELECT count(*) FROM invoices),
  (SELECT count(*) FROM appointments WHERE status = 'done'),
  (SELECT count(*) FROM appointments WHERE status = 'no_show'),
  (SELECT count(*) FROM appointments WHERE status = 'cancelled'),
  (SELECT count(*) FROM appointments WHERE status = 'scheduled')`
	selectBillableCustomers = `SELECT DISTINCT appointment_dogs.customer_id FROM appointment_dogs
JOIN appointments ON appointments.id = appointment_dogs.appointment_id WHERE appointments.status = 'done'`
	countInvoiceRows = "SELECT count(*) FROM invoice_rows"
	countInvoices    = "SELECT count(*) FROM invoices"
	selectLatestDone = "SELECT max(start_at) FROM appointments WHERE status = 'done'"
)

type rowCounts struct {
	users, customers, addresses, dogs, services, prices, appointments, appointmentDogs, invoices int
	done, noShow, cancelled, scheduled                                                           int
}

var wantCounts = rowCounts{
	users:           wantUsers,
	customers:       wantCustomers,
	addresses:       wantAddresses,
	dogs:            wantDogs,
	services:        wantServices,
	prices:          wantPrices,
	appointments:    wantAppointments,
	appointmentDogs: wantAppointmentDogs,
	done:            wantDone,
	noShow:          wantNoShow,
	cancelled:       wantCancelled,
	scheduled:       wantScheduled,
}

func newDatabase(t *testing.T) *pgxpool.Pool {
	t.Helper()
	pg := dbtest.NewScratchDatabase(t)
	ctx := context.Background()
	require.NoError(t, migrate.Up(ctx, pg))
	pool, err := db.NewPool(ctx, pg)
	require.NoError(t, err)
	t.Cleanup(pool.Close)

	return pool
}

func params(t *testing.T, day int) seed.Params {
	t.Helper()
	location, err := time.LoadLocation(timezone)
	require.NoError(t, err)

	return seed.Params{
		User:     config.LocalUser{Name: "Sitter", Email: "sitter@example.com"},
		Currency: currency,
		Location: location,
		Now:      time.Date(seedYear, seedMonth, day, noon, 0, 0, 0, location),
	}
}

func counts(t *testing.T, pool *pgxpool.Pool) rowCounts {
	t.Helper()
	var c rowCounts
	require.NoError(t, pool.QueryRow(context.Background(), countRows).Scan(
		&c.users, &c.customers, &c.addresses, &c.dogs, &c.services, &c.prices, &c.appointments, &c.appointmentDogs, &c.invoices,
		&c.done, &c.noShow, &c.cancelled, &c.scheduled,
	))

	return c
}

func billedRows(t *testing.T, pool *pgxpool.Pool, p seed.Params, periodTo time.Time) int {
	t.Helper()
	ctx := context.Background()
	found, err := pool.Query(ctx, selectBillableCustomers)
	require.NoError(t, err)
	customerIDs, err := pgx.CollectRows(found, pgx.RowTo[uuid.UUID])
	require.NoError(t, err)

	handlers := invoices.NewHandlers(pool, p.Currency, p.Location)
	for _, customerID := range customerIDs {
		response, generateErr := handlers.GenerateInvoice(ctx, api.GenerateInvoiceRequestObject{Body: &api.GenerateInvoiceJSONRequestBody{
			CustomerId: customerID,
			PeriodFrom: openapi_types.Date{Time: time.Date(seedYear, seedMonth-1, firstDay, 0, 0, 0, 0, time.UTC)},
			PeriodTo:   openapi_types.Date{Time: time.Date(periodTo.Year(), periodTo.Month(), periodTo.Day(), 0, 0, 0, 0, time.UTC)},
		}})
		require.NoError(t, generateErr)
		require.IsType(t, api.GenerateInvoice201JSONResponse{}, response)
	}

	var rows int
	require.NoError(t, pool.QueryRow(ctx, countInvoiceRows).Scan(&rows))

	return rows
}

func TestRun(t *testing.T) {
	t.Run("inserts billable demo data and refuses a second run", func(t *testing.T) {
		pool := newDatabase(t)
		p := params(t, midDay)
		ctx := context.Background()

		require.NoError(t, seed.Run(ctx, pool, p))
		assert.Equal(t, wantCounts, counts(t, pool))

		err := seed.Run(ctx, pool, p)

		require.ErrorIs(t, err, seed.ErrNotEmpty)
		assert.Equal(t, wantCounts, counts(t, pool))
		assert.Equal(t, wantDoneDogs, billedRows(t, pool, p, p.Now))
	})

	t.Run("bills the previous month alone for every customer with done work", func(t *testing.T) {
		pool := newDatabase(t)
		p := params(t, midDay)
		ctx := context.Background()
		require.NoError(t, seed.Run(ctx, pool, p))

		rows := billedRows(t, pool, p, time.Date(seedYear, seedMonth, lastDayOfPreviousMonth, 0, 0, 0, 0, p.Location))

		assert.Equal(t, wantLastMonthDogs, rows)
		var generated int
		require.NoError(t, pool.QueryRow(ctx, countInvoices).Scan(&generated))
		assert.Equal(t, wantCustomers, generated)
	})

	t.Run("on the first of the month puts the done work in the previous month", func(t *testing.T) {
		pool := newDatabase(t)
		p := params(t, firstDay)

		ctx := context.Background()

		require.NoError(t, seed.Run(ctx, pool, p))

		assert.Equal(t, wantCounts, counts(t, pool))
		var latestDone time.Time
		require.NoError(t, pool.QueryRow(ctx, selectLatestDone).Scan(&latestDone))
		assert.Less(t, latestDone, time.Date(seedYear, seedMonth, firstDay, 0, 0, 0, 0, p.Location))
		assert.Equal(t, wantDoneDogs, billedRows(t, pool, p, p.Now))
	})
}
