package invoices_test

import (
	"context"
	"slices"
	"sync"
	"testing"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/appointments"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/calendar"
)

const (
	dogFirstName = "Argo"
	dogLastName  = "Zoe"

	customerFirstName = "test-invoice-order-a"
	customerLastName  = "test-invoice-order-b"

	januaryStart  = "2026-01-15 09:00"
	januaryEnd    = "2026-01-15 10:00"
	januaryDay    = "2026-01-15"
	februaryStart = "2026-02-15 09:00"
	februaryEnd   = "2026-02-15 10:00"
	februaryDay   = "2026-02-15"
	marchEnd      = "2026-03-10 10:00"
)

func (e env) renameDog(t *testing.T, d dog, name string) {
	t.Helper()
	e.exec(t, "UPDATE dogs SET name = @name WHERE id = @id", pgx.NamedArgs{"id": d.dogID, "name": name})
}

func (e env) renameCustomer(t *testing.T, d dog, name string) {
	t.Helper()
	e.exec(t, "UPDATE customers SET name = @name WHERE id = @id", pgx.NamedArgs{"id": d.customerID, "name": name})
}

func (e env) billableCustomers(t *testing.T) []api.BillableCustomer {
	t.Helper()
	response, err := e.handlers.ListBillableCustomers(t.Context(), api.ListBillableCustomersRequestObject{})
	require.NoError(t, err)
	listed, ok := response.(api.ListBillableCustomers200JSONResponse)
	require.True(t, ok)

	return listed.Items
}

func (e env) findBillableCustomer(t *testing.T, customerID uuid.UUID) (api.BillableCustomer, bool) {
	t.Helper()
	items := e.billableCustomers(t)
	index := slices.IndexFunc(items, func(item api.BillableCustomer) bool { return item.CustomerId == customerID })
	if index < 0 {
		return api.BillableCustomer{}, false
	}

	return items[index], true
}

type billingCase struct {
	env      env
	service  uuid.UUID
	customer dog
}

func (e env) newBilling(t *testing.T) billingCase {
	t.Helper()
	service := e.newService(t, pricingUnit, stepFifteen)
	d := e.newCustomer(t)
	e.setPrice(t, d, service, perUnitPrice, currencyEUR, longAgo)

	return billingCase{env: e, service: service, customer: d}
}

func (b billingCase) done(t *testing.T, start, end string) uuid.UUID {
	t.Helper()

	return b.env.insert(t, b.env.newAppointment(b.service, start, end, line(b.customer)))
}

func (b billingCase) threeMonths(t *testing.T) (uuid.UUID, uuid.UUID, uuid.UUID) {
	t.Helper()
	march := b.done(t, morningTenth, marchEnd)
	january := b.done(t, januaryStart, januaryEnd)
	february := b.done(t, februaryStart, februaryEnd)

	return january, february, march
}

func requirePeriod(t *testing.T, invoice api.Invoice, from, to string) {
	t.Helper()
	assert.Equal(t, from, invoice.PeriodFrom.Format(layoutDate))
	assert.Equal(t, to, invoice.PeriodTo.Format(layoutDate))
}

func requireNotBillable(t *testing.T, err error) {
	t.Helper()
	require.ErrorIs(t, err, apperr.ErrConflict)
	require.Equal(t, apperr.ReasonAppointmentNotBillable, apperr.ReasonOf(err))
}

func appointmentIDs(invoice api.Invoice) []uuid.UUID {
	ids := make([]uuid.UUID, 0, len(invoice.Rows))
	for _, row := range invoice.Rows {
		ids = append(ids, row.AppointmentId)
	}

	return ids
}

func TestGenerateSelection(t *testing.T) {
	e := newEnv(t)

	t.Run("appointments of different months go on one invoice", func(t *testing.T) {
		b := e.newBilling(t)
		january, february, march := b.threeMonths(t)

		invoice, err := e.generate(t, b.customer.customerID, march, january, february)

		require.NoError(t, err)
		assert.Equal(t, []uuid.UUID{january, february, march}, appointmentIDs(invoice))
		requirePeriod(t, invoice, januaryDay, tenthMarch)
		assert.Equal(t, eur(3*perUnitPrice), invoice.Total)
	})

	t.Run("an appointment left out is offered again", func(t *testing.T) {
		b := e.newBilling(t)
		january, february, march := b.threeMonths(t)

		invoice, err := e.generate(t, b.customer.customerID, february)

		require.NoError(t, err)
		requirePeriod(t, invoice, februaryDay, februaryDay)
		left := e.billableAppointments(t, b.customer.customerID)
		require.Len(t, left, 2)
		assert.Equal(t, january, left[0].AppointmentId)
		assert.Equal(t, march, left[1].AppointmentId)
	})

	t.Run("one appointment that is not billable creates nothing", func(t *testing.T) {
		b := e.newBilling(t)
		other := e.newBilling(t)
		valid := b.done(t, morningTenth, marchEnd)
		billed := b.done(t, januaryStart, januaryEnd)
		_, err := e.generate(t, b.customer.customerID, billed)
		require.NoError(t, err)
		refused := map[string]uuid.UUID{
			"billed":           billed,
			"of another owner": other.done(t, morningTenth, marchEnd),
			"unknown":          uuid.New(),
		}
		for _, status := range []string{statusScheduled, statusCancelled, statusNoShow} {
			input := e.newAppointment(b.service, februaryStart, februaryEnd, line(b.customer))
			input.status = status
			refused[status] = e.insert(t, input)
		}

		for name, id := range refused {
			t.Run(name, func(t *testing.T) {
				_, err := e.generate(t, b.customer.customerID, valid, id)

				requireNotBillable(t, err)
				assert.Equal(t, 1, e.countInvoices(t, b.customer.customerID))
			})
		}
		assert.Len(t, e.billableAppointments(t, b.customer.customerID), 1)
	})

	t.Run("an appointment reopened in the meantime is refused", func(t *testing.T) {
		b := e.newBilling(t)
		kept := b.done(t, januaryStart, januaryEnd)
		reopened := b.done(t, morningTenth, marchEnd)
		require.Len(t, e.billableAppointments(t, b.customer.customerID), 2)
		handlers := appointments.NewHandlers(e.pool, calendar.Noop{}, currencyEUR, e.location)
		_, err := handlers.ReopenAppointment(t.Context(), api.ReopenAppointmentRequestObject{AppointmentId: reopened})
		require.NoError(t, err)

		_, err = e.generate(t, b.customer.customerID, kept, reopened)

		requireNotBillable(t, err)
		assert.Equal(t, 0, e.countInvoices(t, b.customer.customerID))
	})

	t.Run("an empty selection creates nothing", func(t *testing.T) {
		b := e.newBilling(t)
		b.done(t, morningTenth, marchEnd)

		_, err := e.generate(t, b.customer.customerID)

		requireNotBillable(t, err)
		assert.Equal(t, 0, e.countInvoices(t, b.customer.customerID))
	})

	t.Run("an unknown customer is 404", func(t *testing.T) {
		_, err := e.generateExpecting(t, uuid.New(), eur(zeroAmount), uuid.New())

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})

	t.Run("only the dogs of the customer are billed", func(t *testing.T) {
		b := e.newBilling(t)
		other := e.newCustomer(t)
		sibling := e.newDog(t, b.customer.customerID, b.customer.addressID)
		e.setPrice(t, sibling, b.service, perUnitPrice, currencyEUR, longAgo)
		e.setPrice(t, other, b.service, perUnitPrice, currencyEUR, longAgo)
		shared := e.insert(t, e.newAppointment(b.service, morningTenth, marchEnd, line(b.customer), line(sibling), line(other)))

		invoice, err := e.generate(t, b.customer.customerID, shared)

		require.NoError(t, err)
		require.Len(t, invoice.Rows, 2)
		assert.Equal(t, eur(2*perUnitPrice), invoice.Total)
		assert.Equal(t, api.Draft, invoice.Status)
		assert.Nil(t, invoice.Discount)
		assert.Nil(t, invoice.SentAt)
		assert.Empty(t, e.billableAppointments(t, b.customer.customerID))
		theirs := e.billableAppointments(t, other.customerID)
		require.Len(t, theirs, 1)
		assert.Equal(t, shared, theirs[0].AppointmentId)
		assert.Equal(t, eur(perUnitPrice), theirs[0].Amount)
	})

	t.Run("only the dog that is not billed yet is billed", func(t *testing.T) {
		b := e.newBilling(t)
		sibling := e.newDog(t, b.customer.customerID, b.customer.addressID)
		e.setPrice(t, sibling, b.service, amountPrice, currencyEUR, longAgo)
		shared := e.insert(t, e.newAppointment(b.service, morningTenth, marchEnd, line(b.customer), line(sibling)))
		draft := e.mustGenerate(t, b.customer.customerID)
		require.Len(t, draft.Rows, 2)
		index := slices.IndexFunc(draft.Rows, func(row api.InvoiceRow) bool { return row.DogId == sibling.dogID })
		_, err := e.deleteRow(t, draft.Id, draft.Rows[index].Id)
		require.NoError(t, err)

		left := e.billableAppointments(t, b.customer.customerID)
		invoice, err := e.generate(t, b.customer.customerID, shared)

		require.NoError(t, err)
		require.Len(t, left, 1)
		assert.Equal(t, eur(amountPrice), left[0].Amount)
		require.Len(t, invoice.Rows, 1)
		assert.Equal(t, sibling.dogID, invoice.Rows[0].DogId)
		assert.Equal(t, eur(amountPrice), invoice.Total)
	})

	t.Run("the period uses the dates of the business time zone", func(t *testing.T) {
		b := e.newBilling(t)
		before := b.done(t, "2026-03-31 23:30", "2026-04-01 00:30")
		after := b.done(t, "2026-04-01 00:00", "2026-04-01 01:00")
		winter := b.done(t, "2026-03-01 00:30", "2026-03-01 01:00")

		invoice, err := e.generate(t, b.customer.customerID, before, after, winter)

		require.NoError(t, err)
		requirePeriod(t, invoice, firstMarch, "2026-04-01")
		assert.Equal(t, lastMarch, invoice.Rows[1].ServiceDate.Format(layoutDate))
	})

	t.Run("two invoices that share an appointment cannot both be created", func(t *testing.T) {
		b := e.newBilling(t)
		january, february, march := b.threeMonths(t)
		selections := [][]uuid.UUID{{january, february}, {february, march}}
		start := make(chan struct{})
		errs := make(chan error, len(selections))
		var wg sync.WaitGroup
		for _, selection := range selections {
			wg.Go(func() {
				<-start
				_, err := e.generate(t, b.customer.customerID, selection...)
				errs <- err
			})
		}

		close(start)
		wg.Wait()
		close(errs)

		var refused []error
		for err := range errs {
			if err != nil {
				refused = append(refused, err)
			}
		}
		require.Len(t, refused, 1)
		requireNotBillable(t, refused[0])
		assert.Equal(t, 1, e.countInvoices(t, b.customer.customerID))
		assert.Len(t, e.billableAppointments(t, b.customer.customerID), 1)
	})
}

func requireTotalChanged(t *testing.T, err error) {
	t.Helper()
	require.ErrorIs(t, err, apperr.ErrConflict)
	require.Equal(t, apperr.ReasonInvoiceTotalChanged, apperr.ReasonOf(err))
}

func (b billingCase) reprice(t *testing.T, appointmentID uuid.UUID, start, end string, amount int64) {
	t.Helper()
	handlers := appointments.NewHandlers(b.env.pool, calendar.Noop{}, currencyEUR, b.env.location)
	_, err := handlers.ReopenAppointment(t.Context(), api.ReopenAppointmentRequestObject{AppointmentId: appointmentID})
	require.NoError(t, err)
	price := eur(amount)
	_, err = handlers.UpdateAppointment(t.Context(), api.UpdateAppointmentRequestObject{AppointmentId: appointmentID, Body: &api.AppointmentInput{
		StartAt: b.env.at(t, start), EndAt: b.env.at(t, end), ServiceId: b.service, UserId: b.env.userID,
		Dogs: []api.AppointmentDogInput{{DogId: b.customer.dogID, StopOrder: 1, PriceOverride: &price}},
	}})
	require.NoError(t, err)
	b.env.exec(t, "UPDATE appointments SET status = 'done', done_at = now(), done_by = @user_id WHERE id = @id",
		pgx.NamedArgs{"id": appointmentID, "user_id": b.env.userID})
}

func TestGenerateExpectedTotal(t *testing.T) {
	e := newEnv(t)

	t.Run("a price changed after the read creates nothing", func(t *testing.T) {
		b := e.newBilling(t)
		id := b.done(t, januaryStart, januaryEnd)
		shown := e.shownTotal(t, b.customer.customerID, []uuid.UUID{id})
		require.Equal(t, eur(perUnitPrice), shown)
		b.reprice(t, id, januaryStart, januaryEnd, 2*perUnitPrice)

		_, err := e.generateExpecting(t, b.customer.customerID, shown, id)

		requireTotalChanged(t, err)
		assert.Equal(t, 0, e.countInvoices(t, b.customer.customerID))
		invoice, err := e.generateExpecting(t, b.customer.customerID, eur(2*perUnitPrice), id)
		require.NoError(t, err)
		assert.Equal(t, eur(2*perUnitPrice), invoice.Total)
	})

	t.Run("a dog billed in the meantime creates nothing", func(t *testing.T) {
		b := e.newBilling(t)
		sibling := e.newDog(t, b.customer.customerID, b.customer.addressID)
		e.setPrice(t, sibling, b.service, amountPrice, currencyEUR, longAgo)
		shared := e.insert(t, e.newAppointment(b.service, morningTenth, marchEnd, line(b.customer), line(sibling)))
		shown := e.shownTotal(t, b.customer.customerID, []uuid.UUID{shared})
		require.Equal(t, eur(perUnitPrice+amountPrice), shown)
		draft := e.mustGenerate(t, b.customer.customerID)
		index := slices.IndexFunc(draft.Rows, func(row api.InvoiceRow) bool { return row.DogId == sibling.dogID })
		_, err := e.deleteRow(t, draft.Id, draft.Rows[index].Id)
		require.NoError(t, err)

		_, err = e.generateExpecting(t, b.customer.customerID, shown, shared)

		requireTotalChanged(t, err)
		assert.Equal(t, 1, e.countInvoices(t, b.customer.customerID))
		assert.Equal(t, eur(amountPrice), e.shownTotal(t, b.customer.customerID, []uuid.UUID{shared}))
	})

	t.Run("one minor unit of difference creates nothing", func(t *testing.T) {
		b := e.newBilling(t)
		id := b.done(t, januaryStart, januaryEnd)

		_, err := e.generateExpecting(t, b.customer.customerID, eur(perUnitPrice-1), id)

		requireTotalChanged(t, err)
		assert.Equal(t, 0, e.countInvoices(t, b.customer.customerID))
	})

	t.Run("an expected total in another currency is 422", func(t *testing.T) {
		b := e.newBilling(t)
		id := b.done(t, januaryStart, januaryEnd)

		_, err := e.generateExpecting(t, b.customer.customerID, api.Money{AmountMinor: perUnitPrice, Currency: currencyUSD}, id)

		require.ErrorIs(t, err, apperr.ErrInvalid)
		require.Equal(t, apperr.ReasonCurrencyMismatch, apperr.ReasonOf(err))
		assert.Equal(t, 0, e.countInvoices(t, b.customer.customerID))
	})

	t.Run("the other checks come before the total", func(t *testing.T) {
		b := e.newBilling(t)
		excessive := line(b.customer)
		excessive.discount = perUnitPrice + 1
		discounted := e.insert(t, e.newAppointment(b.service, januaryStart, januaryEnd, excessive))
		override := perUnitPrice
		foreign := line(b.customer)
		foreign.override = &override
		foreign.currency = currencyUSD
		inDollars := e.insert(t, e.newAppointment(b.service, morningTenth, marchEnd, foreign))
		wrong := eur(tinyPrice)

		_, unbillable := e.generateExpecting(t, b.customer.customerID, wrong, discounted, uuid.New())
		_, mismatched := e.generateExpecting(t, b.customer.customerID, wrong, discounted, inDollars)
		_, expectedInDollars := e.generateExpecting(t, b.customer.customerID, api.Money{Currency: currencyUSD}, discounted)
		_, exceeding := e.generateExpecting(t, b.customer.customerID, wrong, discounted)

		requireNotBillable(t, unbillable)
		assert.Equal(t, apperr.ReasonCurrencyMismatch, apperr.ReasonOf(mismatched))
		assert.Equal(t, apperr.ReasonCurrencyMismatch, apperr.ReasonOf(expectedInDollars))
		assert.Equal(t, apperr.ReasonDiscountExceedsAmount, apperr.ReasonOf(exceeding))
		assert.Equal(t, 0, e.countInvoices(t, b.customer.customerID))
	})
}

func TestDeleteInvoiceRowConcurrently(t *testing.T) {
	e := newEnv(t)

	t.Run("removing every row at once leaves one with its total and dates", func(t *testing.T) {
		b := e.newBilling(t)
		b.threeMonths(t)
		draft := e.mustGenerate(t, b.customer.customerID)
		ctx := context.WithoutCancel(t.Context())
		observer, err := pgx.Connect(ctx, "")
		require.NoError(t, err)
		t.Cleanup(func() { require.NoError(t, observer.Close(ctx)) })
		tx, err := e.pool.Begin(ctx)
		require.NoError(t, err)
		t.Cleanup(func() { _ = tx.Rollback(ctx) })
		_, err = tx.Exec(ctx, "SELECT id FROM invoices WHERE id = @id FOR UPDATE", pgx.NamedArgs{"id": draft.Id})
		require.NoError(t, err)
		errs := make(chan error, len(draft.Rows))
		for _, row := range draft.Rows {
			go func() {
				_, deleteErr := e.deleteRow(t, draft.Id, row.Id)
				errs <- deleteErr
			}()
		}
		require.Eventually(t, func() bool {
			var waiting int
			countErr := observer.QueryRow(ctx, "SELECT count(*) FROM pg_stat_activity WHERE datname = current_database() AND wait_event_type = 'Lock'").Scan(&waiting)

			return countErr == nil && waiting == len(draft.Rows)
		}, blockTimeout, blockPoll)

		require.NoError(t, tx.Commit(ctx))

		var refused []error
		for range draft.Rows {
			if got := <-errs; got != nil {
				refused = append(refused, got)
			}
		}
		require.Len(t, refused, 1)
		require.ErrorIs(t, refused[0], apperr.ErrConflict)
		assert.Equal(t, apperr.ReasonLastInvoiceRow, apperr.ReasonOf(refused[0]))
		stored, err := e.get(t, draft.Id)
		require.NoError(t, err)
		require.Len(t, stored.Rows, 1)
		assert.Equal(t, eur(perUnitPrice), stored.Subtotal)
		assert.Equal(t, eur(perUnitPrice), stored.Total)
		assert.Equal(t, stored.Rows[0].ServiceDate, stored.PeriodFrom)
		assert.Equal(t, stored.Rows[0].ServiceDate, stored.PeriodTo)
	})
}

func TestListBillableCustomers(t *testing.T) {
	e := newEnv(t)

	t.Run("summarises what the customer has to bill", func(t *testing.T) {
		b := e.newBilling(t)
		namesake := e.newDog(t, b.customer.customerID, b.customer.addressID)
		last := e.newDog(t, b.customer.customerID, b.customer.addressID)
		other := e.newCustomer(t)
		e.renameDog(t, b.customer, dogFirstName)
		e.renameDog(t, namesake, dogFirstName)
		e.renameDog(t, last, dogLastName)
		discounted := line(last)
		discounted.discount = cheapDiscount
		e.insert(t, e.newAppointment(b.service, januaryStart, januaryEnd, discounted, line(b.customer), line(other)))
		e.insert(t, e.newAppointment(b.service, morningTenth, marchEnd, line(namesake), line(b.customer)))

		summary, listed := e.findBillableCustomer(t, b.customer.customerID)
		invoice := e.mustGenerate(t, b.customer.customerID)

		require.True(t, listed)
		assert.Equal(t, []string{dogFirstName, dogFirstName, dogLastName}, summary.DogNames)
		assert.Equal(t, 2, summary.AppointmentCount)
		assert.Equal(t, januaryDay, summary.FirstServiceDate.Format(layoutDate))
		assert.Equal(t, tenthMarch, summary.LastServiceDate.Format(layoutDate))
		require.NotNil(t, summary.Total)
		assert.Equal(t, invoice.Total, *summary.Total)
		_, stillListed := e.findBillableCustomer(t, b.customer.customerID)
		assert.False(t, stillListed)
	})

	t.Run("a customer without done work is not listed", func(t *testing.T) {
		b := e.newBilling(t)
		input := e.newAppointment(b.service, morningTenth, marchEnd, line(b.customer))
		input.status = statusScheduled
		e.insert(t, input)

		_, listed := e.findBillableCustomer(t, b.customer.customerID)

		assert.False(t, listed)
	})

	t.Run("customers are ordered by name", func(t *testing.T) {
		later := e.newBilling(t)
		earlier := e.newBilling(t)
		e.renameCustomer(t, later.customer, customerLastName)
		e.renameCustomer(t, earlier.customer, customerFirstName)
		later.done(t, januaryStart, januaryEnd)
		earlier.done(t, morningTenth, marchEnd)

		items := e.billableCustomers(t)

		position := func(customerID uuid.UUID) int {
			return slices.IndexFunc(items, func(item api.BillableCustomer) bool { return item.CustomerId == customerID })
		}
		require.GreaterOrEqual(t, position(earlier.customer.customerID), 0)
		assert.Less(t, position(earlier.customer.customerID), position(later.customer.customerID))
	})

	t.Run("the total is null with another currency", func(t *testing.T) {
		b := e.newBilling(t)
		b.done(t, januaryStart, januaryEnd)
		override := perUnitPrice
		foreign := line(b.customer)
		foreign.override = &override
		foreign.currency = currencyUSD
		e.insert(t, e.newAppointment(b.service, morningTenth, marchEnd, foreign))

		summary, listed := e.findBillableCustomer(t, b.customer.customerID)
		billable := e.billableAppointments(t, b.customer.customerID)

		require.True(t, listed)
		assert.Nil(t, summary.Total)
		assert.Equal(t, 2, summary.AppointmentCount)
		require.Len(t, billable, 2)
		assert.Equal(t, eur(perUnitPrice), billable[0].Amount)
		assert.Equal(t, api.Money{AmountMinor: perUnitPrice, Currency: currencyUSD}, billable[1].Amount)
	})

	t.Run("a row discount above the row amount counts as zero", func(t *testing.T) {
		b := e.newBilling(t)
		b.done(t, januaryStart, januaryEnd)
		excessive := line(b.customer)
		excessive.discount = perUnitPrice + 1
		e.insert(t, e.newAppointment(b.service, morningTenth, marchEnd, excessive))

		summary, listed := e.findBillableCustomer(t, b.customer.customerID)
		billable := e.billableAppointments(t, b.customer.customerID)

		require.True(t, listed)
		require.NotNil(t, summary.Total)
		assert.Equal(t, eur(perUnitPrice), *summary.Total)
		require.Len(t, billable, 2)
		assert.Equal(t, eur(zeroAmount), billable[1].Amount)
	})
}

func TestListBillableAppointments(t *testing.T) {
	e := newEnv(t)

	t.Run("lists the work from the oldest with the amount of its rows", func(t *testing.T) {
		const (
			secondDogPrice    int64 = 1100
			secondDogDiscount int64 = 150
			expectedAmount    int64 = 2650
		)
		service := e.newService(t, pricingHourly, stepTwenty)
		d := e.newCustomer(t)
		second := e.newDog(t, d.customerID, d.addressID)
		e.renameDog(t, d, dogLastName)
		e.renameDog(t, second, dogFirstName)
		e.setPrice(t, d, service, hourlyPrice, currencyEUR, longAgo)
		e.setPrice(t, second, service, secondDogPrice, currencyEUR, longAgo)
		discounted := line(second)
		discounted.discount = secondDogDiscount
		newer := e.insert(t, e.newAppointment(service, morningTenth, "2026-03-10 10:20", line(d), discounted))
		older := e.insert(t, e.newAppointment(service, januaryStart, januaryEnd, line(d)))

		billable := e.billableAppointments(t, d.customerID)
		invoice := e.mustGenerate(t, d.customerID)

		require.Len(t, billable, 2)
		assert.Equal(t, older, billable[0].AppointmentId)
		assert.Equal(t, newer, billable[1].AppointmentId)
		assert.Equal(t, januaryDay, billable[0].ServiceDate.Format(layoutDate))
		assert.True(t, e.at(t, januaryStart).Equal(billable[0].StartAt))
		assert.True(t, e.at(t, januaryEnd).Equal(billable[0].EndAt))
		assert.Equal(t, namePrefix+"-"+service.String(), billable[0].ServiceName)
		assert.Equal(t, []string{dogLastName, dogFirstName}, billable[1].DogNames)
		assert.Equal(t, eur(expectedAmount), billable[1].Amount)
		assert.Equal(t, invoice.Total.AmountMinor, billable[0].Amount.AmountMinor+billable[1].Amount.AmountMinor)
	})

	t.Run("a customer with nothing to bill has an empty list", func(t *testing.T) {
		d := e.newCustomer(t)

		assert.Empty(t, e.billableAppointments(t, d.customerID))
	})

	t.Run("an unknown customer is 404", func(t *testing.T) {
		_, err := e.handlers.ListBillableAppointments(t.Context(), api.ListBillableAppointmentsRequestObject{CustomerId: uuid.New()})

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})
}

func TestInvoicePeriodFollowsRows(t *testing.T) {
	e := newEnv(t)

	t.Run("removing the first row moves the start", func(t *testing.T) {
		b := e.newBilling(t)
		january, _, _ := b.threeMonths(t)
		draft := e.mustGenerate(t, b.customer.customerID)

		updated, err := e.deleteRow(t, draft.Id, draft.Rows[0].Id)

		require.NoError(t, err)
		requirePeriod(t, updated, februaryDay, tenthMarch)
		left := e.billableAppointments(t, b.customer.customerID)
		require.Len(t, left, 1)
		assert.Equal(t, january, left[0].AppointmentId)
	})

	t.Run("removing the last row moves the end", func(t *testing.T) {
		b := e.newBilling(t)
		b.threeMonths(t)
		draft := e.mustGenerate(t, b.customer.customerID)

		updated, err := e.deleteRow(t, draft.Id, draft.Rows[2].Id)
		require.NoError(t, err)
		stored, err := e.get(t, draft.Id)

		require.NoError(t, err)
		requirePeriod(t, updated, januaryDay, februaryDay)
		requirePeriod(t, stored, januaryDay, februaryDay)
	})

	t.Run("an existing period and amounts stay until a row is removed", func(t *testing.T) {
		b := e.newBilling(t)
		b.threeMonths(t)
		draft := e.mustGenerate(t, b.customer.customerID)
		e.exec(t, "UPDATE invoices SET period_from = @from::date, period_to = @to::date WHERE id = @id",
			pgx.NamedArgs{"id": draft.Id, "from": longAgo, "to": lastMarch})

		updated, err := e.update(t, draft.Id, api.InvoiceUpdateInput{Discount: percent(t, percentTen)})

		require.NoError(t, err)
		requirePeriod(t, updated, longAgo, lastMarch)
		assert.Equal(t, draft.Subtotal, updated.Subtotal)
	})
}
