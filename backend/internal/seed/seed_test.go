package seed_test

import (
	"context"
	"sync"
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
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
	wantPrices          = 7
	wantAppointments    = 29
	wantAppointmentDogs = 31
	wantDone            = 20
	wantDoneDogs        = 21
	wantLastMonthDogs   = 14
	wantNoShow          = 1
	wantCancelled       = 1
	wantScheduled       = 7
	wantUnsynced        = 0

	wantExistingServices = 1

	lowestWalkPrice   int64 = 1200
	highestWalkPrice  int64 = 1600
	setPrice          int64 = 2000
	boardingDefault   int64 = 3000
	boardingLunaPrice int64 = 3500
	visitDefault      int64 = 1000
	visitNinaPrice    int64 = 1100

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
  (SELECT count(*) FROM appointments WHERE status = 'scheduled'),
  (SELECT count(*) FROM appointments WHERE calendar_sync_status <> 'synced')`
	selectPriceSources = `SELECT services.name, appointment_dogs.price_source::text, min(appointment_dogs.price), max(appointment_dogs.price)
FROM appointment_dogs
JOIN appointments ON appointments.id = appointment_dogs.appointment_id
JOIN services ON services.id = appointments.service_id
GROUP BY services.name, appointment_dogs.price_source
ORDER BY services.name, appointment_dogs.price_source::text`
	countInvoiceRows = "SELECT count(*) FROM invoice_rows"
	countCustomers   = "SELECT count(*) FROM customers"
	countInvoices    = "SELECT count(*) FROM invoices"
	selectLatestDone = "SELECT max(start_at) FROM appointments WHERE status = 'done'"

	insertCustomer   = "INSERT INTO customers (name) VALUES ('Concurrent customer')"
	insertService    = "INSERT INTO services (name, pricing, default_price, currency) VALUES ('Passeggiata', 'hourly', 500, 'EUR')"
	lockDogs         = "LOCK TABLE dogs IN EXCLUSIVE MODE"
	lockCustomerRows = "LOCK TABLE customers IN ROW EXCLUSIVE MODE"

	countWaitingOnCustomers = `SELECT count(*) FROM pg_locks WHERE NOT granted AND relation = 'customers'::regclass
AND database = (SELECT oid FROM pg_database WHERE datname = current_database())`
	countWaitingOnDogs = `SELECT count(*) FROM pg_locks WHERE NOT granted AND relation = 'dogs'::regclass
AND database = (SELECT oid FROM pg_database WHERE datname = current_database())`

	oneWaiter   = 1
	twoWaiters  = 2
	waitTimeout = 10 * time.Second
	waitPoll    = 20 * time.Millisecond
)

type savedPrices struct {
	Service string
	Source  string
	Lowest  int64
	Highest int64
}

type rowCounts struct {
	users, customers, addresses, dogs, services, prices, appointments, appointmentDogs, invoices int
	done, noShow, cancelled, scheduled, unsynced                                                 int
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
	unsynced:        wantUnsynced,
}

func newDatabase(t *testing.T) *pgxpool.Pool {
	t.Helper()
	pg := dbtest.NewScratchDatabase(t)
	ctx := context.Background()
	require.NoError(t, migrate.Up(ctx, pg, migrate.Wait{Interval: time.Second, AttemptTimeout: time.Minute, Limit: time.Minute}))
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
		&c.done, &c.noShow, &c.cancelled, &c.scheduled, &c.unsynced,
	))

	return c
}

func billedRows(t *testing.T, pool *pgxpool.Pool, p seed.Params, periodTo time.Time) int {
	t.Helper()
	ctx := context.Background()
	handlers := invoices.NewHandlers(pool, p.Currency, p.Location)
	listed, err := handlers.ListBillableCustomers(ctx, api.ListBillableCustomersRequestObject{})
	require.NoError(t, err)
	customers, ok := listed.(api.ListBillableCustomers200JSONResponse)
	require.True(t, ok)

	lastDay := db.LocalDate(periodTo, p.Location).Time
	for _, customer := range customers.Items {
		ids, total := billableUpTo(t, handlers, customer.CustomerId, lastDay)
		response, generateErr := handlers.GenerateInvoice(ctx, api.GenerateInvoiceRequestObject{Body: &api.GenerateInvoiceJSONRequestBody{
			CustomerId:     customer.CustomerId,
			AppointmentIds: ids,
			ExpectedTotal:  api.Money{AmountMinor: total, Currency: p.Currency},
		}})
		require.NoError(t, generateErr)
		require.IsType(t, api.GenerateInvoice201JSONResponse{}, response)
	}

	var rows int
	require.NoError(t, pool.QueryRow(ctx, countInvoiceRows).Scan(&rows))

	return rows
}

func billableUpTo(t *testing.T, handlers *invoices.Handlers, customerID uuid.UUID, lastDay time.Time) ([]uuid.UUID, int64) {
	t.Helper()
	response, err := handlers.ListBillableAppointments(context.Background(), api.ListBillableAppointmentsRequestObject{CustomerId: customerID})
	require.NoError(t, err)
	billable, ok := response.(api.ListBillableAppointments200JSONResponse)
	require.True(t, ok)

	ids := make([]uuid.UUID, 0, len(billable.Items))
	var total int64
	for _, item := range billable.Items {
		if !item.ServiceDate.After(lastDay) {
			ids = append(ids, item.AppointmentId)
			total += item.Amount.AmountMinor
		}
	}

	return ids, total
}

func waitForLockWaiters(t *testing.T, pool *pgxpool.Pool, query string, want int) {
	t.Helper()
	require.Eventually(t, func() bool {
		var waiting int
		err := pool.QueryRow(context.Background(), query).Scan(&waiting)

		return err == nil && waiting == want
	}, waitTimeout, waitPoll)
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

	t.Run("saves each appointment price with its source", func(t *testing.T) {
		pool := newDatabase(t)
		ctx := context.Background()
		require.NoError(t, seed.Run(ctx, pool, params(t, midDay)))

		found, err := pool.Query(ctx, selectPriceSources)
		require.NoError(t, err)
		got, err := pgx.CollectRows(found, pgx.RowToStructByPos[savedPrices])
		require.NoError(t, err)

		assert.Equal(t, []savedPrices{
			{Service: "Passeggiata", Source: "list", Lowest: lowestWalkPrice, Highest: highestWalkPrice},
			{Service: "Passeggiata", Source: "override", Lowest: setPrice, Highest: setPrice},
			{Service: "Pensione", Source: "default", Lowest: boardingDefault, Highest: boardingDefault},
			{Service: "Pensione", Source: "list", Lowest: boardingLunaPrice, Highest: boardingLunaPrice},
			{Service: "Visita a domicilio", Source: "default", Lowest: visitDefault, Highest: visitDefault},
			{Service: "Visita a domicilio", Source: "list", Lowest: visitNinaPrice, Highest: visitNinaPrice},
		}, got)
	})

	t.Run("refuses a database that holds only a service", func(t *testing.T) {
		pool := newDatabase(t)
		ctx := context.Background()
		_, err := pool.Exec(ctx, insertService)
		require.NoError(t, err)

		err = seed.Run(ctx, pool, params(t, midDay))

		require.ErrorIs(t, err, seed.ErrNotEmpty)
		assert.Equal(t, rowCounts{services: wantExistingServices}, counts(t, pool))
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

	t.Run("refuses when a concurrent customer insert wins the race", func(t *testing.T) {
		pool := newDatabase(t)
		p := params(t, midDay)
		ctx, cancel := context.WithTimeout(context.Background(), waitTimeout)
		defer cancel()
		insert, err := pool.Begin(ctx)
		require.NoError(t, err)
		defer func() { _ = insert.Rollback(ctx) }()
		_, err = insert.Exec(ctx, insertCustomer)
		require.NoError(t, err)

		var runs sync.WaitGroup
		var seedErr error
		runs.Go(func() { seedErr = seed.Run(ctx, pool, p) })
		waitForLockWaiters(t, pool, countWaitingOnCustomers, oneWaiter)
		require.NoError(t, insert.Commit(ctx))
		runs.Wait()

		require.ErrorIs(t, seedErr, seed.ErrNotEmpty)
		var customers int
		require.NoError(t, pool.QueryRow(ctx, countCustomers).Scan(&customers))
		assert.Equal(t, oneWaiter, customers)
	})

	t.Run("makes a concurrent customer insert wait for the commit", func(t *testing.T) {
		pool := newDatabase(t)
		p := params(t, midDay)
		ctx, cancel := context.WithTimeout(context.Background(), waitTimeout)
		defer cancel()
		blocker, err := pool.Begin(ctx)
		require.NoError(t, err)
		defer func() { _ = blocker.Rollback(ctx) }()
		_, err = blocker.Exec(ctx, lockDogs)
		require.NoError(t, err)

		var runs sync.WaitGroup
		var seedErr, insertErr, countErr error
		var customersAfterInsert int
		runs.Go(func() { seedErr = seed.Run(ctx, pool, p) })
		waitForLockWaiters(t, pool, countWaitingOnDogs, oneWaiter)
		runs.Go(func() {
			if _, insertErr = pool.Exec(ctx, insertCustomer); insertErr == nil {
				countErr = pool.QueryRow(ctx, countCustomers).Scan(&customersAfterInsert)
			}
		})
		waitForLockWaiters(t, pool, countWaitingOnCustomers, oneWaiter)
		require.NoError(t, blocker.Rollback(ctx))
		runs.Wait()

		require.NoError(t, seedErr)
		require.NoError(t, insertErr)
		require.NoError(t, countErr)
		assert.Equal(t, wantCustomers+oneWaiter, customersAfterInsert)
	})

	t.Run("lets exactly one of two concurrent runs succeed", func(t *testing.T) {
		pool := newDatabase(t)
		p := params(t, midDay)
		ctx, cancel := context.WithTimeout(context.Background(), waitTimeout)
		defer cancel()
		blocker, err := pool.Begin(ctx)
		require.NoError(t, err)
		defer func() { _ = blocker.Rollback(ctx) }()
		_, err = blocker.Exec(ctx, lockCustomerRows)
		require.NoError(t, err)

		var runs sync.WaitGroup
		var firstErr, secondErr error
		runs.Go(func() { firstErr = seed.Run(ctx, pool, p) })
		runs.Go(func() { secondErr = seed.Run(ctx, pool, p) })
		waitForLockWaiters(t, pool, countWaitingOnCustomers, twoWaiters)
		require.NoError(t, blocker.Rollback(ctx))
		runs.Wait()

		succeeded, refused := firstErr, secondErr
		if firstErr != nil {
			succeeded, refused = secondErr, firstErr
		}
		require.NoError(t, succeeded)
		require.ErrorIs(t, refused, seed.ErrNotEmpty)
		assert.Equal(t, wantCounts, counts(t, pool))
	})
}
