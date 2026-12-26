package appointments_test

import (
	"context"
	"errors"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/appointments"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/calendar"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/calendar/calendarmock"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/identity"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/identity/identitymock"
)

const (
	currencyEUR   = "EUR"
	currencyUSD   = "USD"
	namePrefix    = "test-appointment"
	pricingValue  = "hourly"
	roleValue     = "sitter"
	emailValue    = "appointments@example.com"
	streetHome    = "Via Roma 1"
	streetWork    = "Via Dante 2"
	streetNew     = "Corso Italia 3"
	cityValue     = "Milano"
	zipValue      = "20100"
	labelHome     = "Home"
	labelWork     = "Work"
	labelNew      = "Inline"
	pageLimit     = 100
	smallPage     = 1
	firstStop     = 1
	secondStop    = 2
	thirdStop     = 3
	priceAmount   = 1500
	defaultPrice  = 900
	dogPrice      = 1100
	changedPrice  = 2500
	defaultStep   = 15
	changedStep   = 30
	zoneName      = "Europe/Rome"
	longAgo       = "2020-01-01"
	priceFromDay  = "2030-03-10"
	dayBeforeFrom = "2030-03-09 12:00"
	afterMidnight = "2030-03-10 00:30"
	localLayout   = "2006-01-02 15:04"
	discountValue = 200
	pastHours     = 4
	futureHours   = 48
	durationHours = 1
	invoiceQty    = 1
	invoiceAmount = 1000
	eventID       = "event-1"
	dogName       = "Rex"
	otherDogName  = "Luna"
	blockTimeout  = 10 * time.Second
	blockPoll     = 20 * time.Millisecond
)

func fixedResolver(id uuid.UUID) *identitymock.MockResolver {
	return &identitymock.MockResolver{
		ResolveFunc: func(*http.Request) (uuid.UUID, error) { return id, nil },
	}
}

func newMockSync(upsertErr, deleteErr error) *calendarmock.MockSync {
	return &calendarmock.MockSync{
		UpsertFunc: func(context.Context, calendar.Event) (string, error) { return eventID, upsertErr },
		DeleteFunc: func(context.Context, string) error { return deleteErr },
	}
}

type env struct {
	location  *time.Location
	pool      *pgxpool.Pool
	sync      *calendarmock.MockSync
	handlers  *appointments.Handlers
	userID    uuid.UUID
	serviceID uuid.UUID
}

func newEnv(t *testing.T) env {
	t.Helper()
	if testing.Short() {
		t.Skip("integration test needs Postgres")
	}

	pool, err := pgxpool.New(t.Context(), "")
	require.NoError(t, err)
	t.Cleanup(pool.Close)

	location, err := time.LoadLocation(zoneName)
	require.NoError(t, err)
	sync := newMockSync(nil, nil)
	e := env{pool: pool, location: location, sync: sync, handlers: appointments.NewHandlers(pool, sync, currencyEUR, location)}
	e.userID = e.createUser(t)
	e.serviceID = e.createService(t)

	return e
}

func (e env) exec(t *testing.T, sql string, args pgx.NamedArgs) {
	t.Helper()
	_, err := e.pool.Exec(context.WithoutCancel(t.Context()), sql, args)
	require.NoError(t, err)
}

func (e env) createUser(t *testing.T) uuid.UUID {
	t.Helper()
	id := uuid.New()
	e.exec(t, "INSERT INTO users (id, oidc_subject, name, email, role) VALUES (@id, @subject, @name, @email, @role)",
		pgx.NamedArgs{"id": id, "subject": namePrefix + "-" + id.String(), "name": namePrefix, "email": emailValue, "role": roleValue})
	t.Cleanup(func() { e.exec(t, "DELETE FROM users WHERE id = @id", pgx.NamedArgs{"id": id}) })

	return id
}

func (e env) createService(t *testing.T) uuid.UUID {
	t.Helper()
	id := uuid.New()
	e.exec(t, "INSERT INTO services (id, name, pricing, default_price, currency) VALUES (@id, @name, @pricing, @default_price, @currency)",
		pgx.NamedArgs{"id": id, "name": namePrefix + "-" + id.String(), "pricing": pricingValue, "default_price": defaultPrice, "currency": currencyEUR})
	t.Cleanup(func() { e.exec(t, "DELETE FROM services WHERE id = @id", pgx.NamedArgs{"id": id}) })

	return id
}

func (e env) createCustomer(t *testing.T) uuid.UUID {
	t.Helper()
	id := uuid.New()
	e.exec(t, "INSERT INTO customers (id, name) VALUES (@id, @name)", pgx.NamedArgs{"id": id, "name": namePrefix + "-" + id.String()})
	t.Cleanup(func() { e.exec(t, "DELETE FROM customers WHERE id = @id", pgx.NamedArgs{"id": id}) })

	return id
}

func (e env) createAddress(t *testing.T, customerID uuid.UUID, label, street string, isDefault bool) uuid.UUID {
	t.Helper()
	id := uuid.New()
	e.exec(t, "INSERT INTO customer_addresses (id, customer_id, label, street, city, zip, is_default) VALUES (@id, @customer_id, @label, @street, @city, @zip, @is_default)",
		pgx.NamedArgs{"id": id, "customer_id": customerID, "label": label, "street": street, "city": cityValue, "zip": zipValue, "is_default": isDefault})

	return id
}

func (e env) createDog(t *testing.T, customerID uuid.UUID) uuid.UUID {
	t.Helper()

	return e.createNamedDog(t, customerID, dogName)
}

func (e env) createNamedDog(t *testing.T, customerID uuid.UUID, name string) uuid.UUID {
	t.Helper()
	id := uuid.New()
	e.exec(t, "INSERT INTO dogs (id, customer_id, name) VALUES (@id, @customer_id, @name)", pgx.NamedArgs{"id": id, "customer_id": customerID, "name": name})
	t.Cleanup(func() { e.exec(t, "DELETE FROM dogs WHERE id = @id", pgx.NamedArgs{"id": id}) })

	return id
}

type customerFixture struct {
	customerID uuid.UUID
	addressID  uuid.UUID
	dogID      uuid.UUID
}

func (e env) createCustomerWithDog(t *testing.T) customerFixture {
	t.Helper()
	customerID := e.createCustomer(t)
	addressID := e.createAddress(t, customerID, labelHome, streetHome+" "+customerID.String(), true)

	return customerFixture{customerID: customerID, addressID: addressID, dogID: e.createDog(t, customerID)}
}

func (e env) actingContext(t *testing.T) context.Context {
	t.Helper()
	var acting context.Context
	capture := http.HandlerFunc(func(_ http.ResponseWriter, r *http.Request) { acting = r.Context() })
	request := httptest.NewRequestWithContext(t.Context(), http.MethodGet, "/", nil)
	identity.Middleware(fixedResolver(e.userID))(capture).ServeHTTP(httptest.NewRecorder(), request)
	require.NotNil(t, acting)

	return acting
}

func eur(amount int64) api.Money {
	return api.Money{AmountMinor: amount, Currency: currencyEUR}
}

func (e env) setDogPrice(t *testing.T, dogID, serviceID uuid.UUID, amount int64, currency, validFrom string) {
	t.Helper()
	id := uuid.New()
	e.exec(t, "INSERT INTO dog_prices (id, dog_id, service_id, amount, currency, valid_from) VALUES (@id, @dog_id, @service_id, @amount, @currency, @valid_from::date)",
		pgx.NamedArgs{"id": id, "dog_id": dogID, "service_id": serviceID, "amount": amount, "currency": currency, "valid_from": validFrom})
	t.Cleanup(func() { e.exec(t, "DELETE FROM dog_prices WHERE id = @id", pgx.NamedArgs{"id": id}) })
}

func (e env) setDefaultPrice(t *testing.T, serviceID uuid.UUID, amount int64, currency string) {
	t.Helper()
	e.exec(t, "UPDATE services SET default_price = @price, currency = @currency WHERE id = @id",
		pgx.NamedArgs{"id": serviceID, "price": amount, "currency": currency})
}

func (e env) setTerms(t *testing.T, serviceID uuid.UUID, pricing api.ServicePricing, step int) {
	t.Helper()
	e.exec(t, "UPDATE services SET pricing = @pricing, billing_step_minutes = @step WHERE id = @id",
		pgx.NamedArgs{"id": serviceID, "pricing": pricing, "step": step})
}

func (e env) savedStep(t *testing.T, appointmentID, dogID uuid.UUID) int {
	t.Helper()
	var step int
	require.NoError(t, e.pool.QueryRow(t.Context(), "SELECT billing_step_minutes FROM appointment_dogs WHERE appointment_id = @appointment_id AND dog_id = @dog_id",
		pgx.NamedArgs{"appointment_id": appointmentID, "dog_id": dogID}).Scan(&step))

	return step
}

func (e env) inputAt(t *testing.T, start string, dogs ...api.AppointmentDogInput) *api.AppointmentInput {
	t.Helper()
	parsed, err := time.ParseInLocation(localLayout, start, e.location)
	require.NoError(t, err)
	body := e.input(futureStart(), dogs...)
	body.StartAt = parsed.UTC()
	body.EndAt = body.StartAt.Add(durationHours * time.Hour)

	return body
}

func (e env) mustUpdate(t *testing.T, id uuid.UUID, body *api.AppointmentInput) api.Appointment {
	t.Helper()
	resp, err := e.update(t, id, body)
	require.NoError(t, err)
	updated, ok := resp.(api.UpdateAppointment200JSONResponse)
	require.True(t, ok)

	return api.Appointment(updated)
}

func (e env) fetch(t *testing.T, id uuid.UUID) api.Appointment {
	t.Helper()
	resp, err := e.handlers.GetAppointment(t.Context(), api.GetAppointmentRequestObject{AppointmentId: id})
	require.NoError(t, err)
	found, ok := resp.(api.GetAppointment200JSONResponse)
	require.True(t, ok)

	return api.Appointment(found)
}

func requirePrice(t *testing.T, dog api.AppointmentDog, amount int64, source api.PriceSource) {
	t.Helper()
	assert.Equal(t, eur(amount), dog.Price)
	assert.Equal(t, source, dog.PriceSource)
}

func (e env) input(startOffset time.Duration, dogs ...api.AppointmentDogInput) *api.AppointmentInput {
	start := time.Now().Add(startOffset).Truncate(time.Second)

	return &api.AppointmentInput{
		StartAt:   start,
		EndAt:     start.Add(durationHours * time.Hour),
		ServiceId: e.serviceID,
		UserId:    e.userID,
		Dogs:      dogs,
	}
}

func stop(dogID uuid.UUID, order int) api.AppointmentDogInput {
	return api.AppointmentDogInput{DogId: dogID, StopOrder: order}
}

func pastStart() time.Duration {
	return -pastHours * time.Hour
}

func futureStart() time.Duration {
	return futureHours * time.Hour
}

func (e env) create(t *testing.T, body *api.AppointmentInput) api.Appointment {
	t.Helper()
	resp, err := e.handlers.CreateAppointment(t.Context(), api.CreateAppointmentRequestObject{Body: body})
	require.NoError(t, err)
	created, ok := resp.(api.CreateAppointment201JSONResponse)
	require.True(t, ok)
	t.Cleanup(func() { e.exec(t, "DELETE FROM appointments WHERE id = @id", pgx.NamedArgs{"id": created.Id}) })

	return api.Appointment(created)
}

func (e env) status(t *testing.T, id uuid.UUID) string {
	t.Helper()
	var status string
	require.NoError(t, e.pool.QueryRow(t.Context(), "SELECT status::text FROM appointments WHERE id = @id", pgx.NamedArgs{"id": id}).Scan(&status))

	return status
}

func (e env) setStatus(t *testing.T, id uuid.UUID, status string) {
	t.Helper()
	e.exec(t, "UPDATE appointments SET status = @status::appointment_status, done_at = CASE WHEN @status = 'done' THEN now() END, done_by = CASE WHEN @status = 'done' THEN @user_id::uuid END WHERE id = @id",
		pgx.NamedArgs{"id": id, "status": status, "user_id": e.userID})
}

func (e env) done(t *testing.T, id uuid.UUID) (api.MarkAppointmentDoneResponseObject, error) {
	t.Helper()

	return e.handlers.MarkAppointmentDone(e.actingContext(t), api.MarkAppointmentDoneRequestObject{AppointmentId: id})
}

func (e env) noShow(t *testing.T, id uuid.UUID) (api.MarkAppointmentNoShowResponseObject, error) {
	t.Helper()

	return e.handlers.MarkAppointmentNoShow(t.Context(), api.MarkAppointmentNoShowRequestObject{AppointmentId: id})
}

func (e env) cancel(t *testing.T, id uuid.UUID) (api.CancelAppointmentResponseObject, error) {
	t.Helper()

	return e.handlers.CancelAppointment(t.Context(), api.CancelAppointmentRequestObject{AppointmentId: id})
}

func (e env) reopen(t *testing.T, id uuid.UUID) (api.ReopenAppointmentResponseObject, error) {
	t.Helper()

	return e.handlers.ReopenAppointment(t.Context(), api.ReopenAppointmentRequestObject{AppointmentId: id})
}

func (e env) update(t *testing.T, id uuid.UUID, body *api.AppointmentInput) (api.UpdateAppointmentResponseObject, error) {
	t.Helper()

	return e.handlers.UpdateAppointment(t.Context(), api.UpdateAppointmentRequestObject{AppointmentId: id, Body: body})
}

func (e env) createErr(t *testing.T, body *api.AppointmentInput) error {
	t.Helper()
	_, err := e.handlers.CreateAppointment(t.Context(), api.CreateAppointmentRequestObject{Body: body})

	return err
}

func (e env) list(t *testing.T, params api.ListAppointmentsParams) api.AppointmentList {
	t.Helper()
	if params.Limit == nil {
		limit := pageLimit
		params.Limit = &limit
	}
	if params.Offset == nil {
		offset := 0
		params.Offset = &offset
	}
	resp, err := e.handlers.ListAppointments(t.Context(), api.ListAppointmentsRequestObject{Params: params})
	require.NoError(t, err)
	list, ok := resp.(api.ListAppointments200JSONResponse)
	require.True(t, ok)

	return api.AppointmentList(list)
}

func ids(list api.AppointmentList) []uuid.UUID {
	result := make([]uuid.UUID, 0, len(list.Items))
	for _, item := range list.Items {
		result = append(result, item.Id)
	}

	return result
}

func TestCreateAppointment(t *testing.T) {
	e := newEnv(t)

	t.Run("uses the default address and syncs the calendar", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)

		created := e.create(t, e.input(futureStart(), stop(fixture.dogID, firstStop)))

		assert.Equal(t, api.Scheduled, created.Status)
		assert.Equal(t, api.Synced, created.CalendarSyncStatus)
		require.Len(t, created.Dogs, 1)
		assert.Equal(t, fixture.addressID, created.Dogs[0].Address.Id)
		assert.Equal(t, api.Money{Currency: currencyEUR}, created.Dogs[0].Discount)
		assert.Equal(t, eur(defaultPrice), created.Dogs[0].Price)
		assert.Equal(t, api.Default, created.Dogs[0].PriceSource)
		assert.Contains(t, created.RouteUrl, "destination=")
		assert.NotContains(t, created.RouteUrl, "origin=")
	})

	t.Run("stores the calendar event id from the sync", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)

		created := e.create(t, e.input(futureStart(), stop(fixture.dogID, firstStop)))

		var stored *string
		require.NoError(t, e.pool.QueryRow(t.Context(), "SELECT calendar_event_id FROM appointments WHERE id = @id", pgx.NamedArgs{"id": created.Id}).Scan(&stored))
		require.NotNil(t, stored)
		assert.Equal(t, eventID, *stored)
	})

	t.Run("uses an existing address of the dog customer", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		other := e.createAddress(t, fixture.customerID, labelWork, streetWork, false)
		dog := stop(fixture.dogID, firstStop)
		dog.AddressId = &other

		created := e.create(t, e.input(futureStart(), dog))

		assert.Equal(t, other, created.Dogs[0].Address.Id)
		assert.Equal(t, streetWork, created.Dogs[0].Address.Street)
	})

	t.Run("saves a new inline address as an alternative", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		dog := stop(fixture.dogID, firstStop)
		dog.NewAddress = &api.NewAddress{Label: labelNew, Street: streetNew, City: cityValue, Zip: zipValue}

		created := e.create(t, e.input(futureStart(), dog))

		address := created.Dogs[0].Address
		assert.Equal(t, streetNew, address.Street)
		assert.False(t, address.IsDefault)
		assert.NotEqual(t, fixture.addressID, address.Id)
		var addresses int
		require.NoError(t, e.pool.QueryRow(t.Context(), "SELECT count(*) FROM customer_addresses WHERE customer_id = @id", pgx.NamedArgs{"id": fixture.customerID}).Scan(&addresses))
		assert.Equal(t, secondStop, addresses)
	})

	t.Run("a new inline address becomes the default for a customer without addresses", func(t *testing.T) {
		customerID := e.createCustomer(t)
		dog := stop(e.createDog(t, customerID), firstStop)
		dog.NewAddress = &api.NewAddress{Label: labelNew, Street: streetNew, City: cityValue, Zip: zipValue}

		created := e.create(t, e.input(futureStart(), dog))

		assert.True(t, created.Dogs[0].Address.IsDefault)
	})

	t.Run("stores price override and discount", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		dog := stop(fixture.dogID, firstStop)
		dog.PriceOverride = &api.Money{AmountMinor: priceAmount, Currency: currencyEUR}
		dog.Discount = &api.Money{AmountMinor: discountValue, Currency: currencyEUR}

		created := e.create(t, e.input(futureStart(), dog))

		assert.Equal(t, eur(priceAmount), created.Dogs[0].Price)
		assert.Equal(t, api.Override, created.Dogs[0].PriceSource)
		assert.Equal(t, api.Money{AmountMinor: discountValue, Currency: currencyEUR}, created.Dogs[0].Discount)
	})

	t.Run("saves the dog price over the default price", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		e.setDogPrice(t, fixture.dogID, e.serviceID, dogPrice, currencyEUR, longAgo)

		created := e.create(t, e.input(futureStart(), stop(fixture.dogID, firstStop)))

		requirePrice(t, created.Dogs[0], dogPrice, api.List)
	})

	t.Run("saves the override over the dog price and the default price", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		e.setDogPrice(t, fixture.dogID, e.serviceID, dogPrice, currencyEUR, longAgo)
		dog := stop(fixture.dogID, firstStop)
		dog.PriceOverride = &api.Money{AmountMinor: priceAmount, Currency: currencyEUR}

		created := e.create(t, e.input(futureStart(), dog))

		requirePrice(t, created.Dogs[0], priceAmount, api.Override)
	})

	t.Run("saves the default price when the dog price starts after the service date", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		e.setDogPrice(t, fixture.dogID, e.serviceID, dogPrice, currencyEUR, priceFromDay)

		created := e.create(t, e.inputAt(t, dayBeforeFrom, stop(fixture.dogID, firstStop)))

		requirePrice(t, created.Dogs[0], defaultPrice, api.Default)
	})

	t.Run("takes the service date in the business time zone", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		e.setDogPrice(t, fixture.dogID, e.serviceID, dogPrice, currencyEUR, priceFromDay)

		created := e.create(t, e.inputAt(t, afterMidnight, stop(fixture.dogID, firstStop)))

		requirePrice(t, created.Dogs[0], dogPrice, api.List)
	})

	t.Run("a dog price in another currency is invalid", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		e.setDogPrice(t, fixture.dogID, e.serviceID, dogPrice, currencyUSD, longAgo)

		got := e.createErr(t, e.input(futureStart(), stop(fixture.dogID, firstStop)))

		assert.ErrorIs(t, got, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonCurrencyMismatch, apperr.ReasonOf(got))
	})

	t.Run("a default price in another currency is invalid", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		body := e.input(futureStart(), stop(fixture.dogID, firstStop))
		body.ServiceId = e.createService(t)
		e.setDefaultPrice(t, body.ServiceId, defaultPrice, currencyUSD)

		got := e.createErr(t, body)

		assert.ErrorIs(t, got, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonCurrencyMismatch, apperr.ReasonOf(got))
	})

	t.Run("later price changes leave the saved price", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		body := e.input(futureStart(), stop(fixture.dogID, firstStop))
		body.ServiceId = e.createService(t)
		created := e.create(t, body)

		e.setDefaultPrice(t, body.ServiceId, changedPrice, currencyEUR)
		e.setDogPrice(t, fixture.dogID, body.ServiceId, dogPrice, currencyEUR, longAgo)

		requirePrice(t, e.fetch(t, created.Id).Dogs[0], defaultPrice, api.Default)
	})

	t.Run("orders dogs by stop order and builds the route", func(t *testing.T) {
		first := e.createCustomerWithDog(t)
		second := e.createCustomerWithDog(t)
		third := e.createCustomerWithDog(t)

		created := e.create(t, e.input(futureStart(), stop(third.dogID, thirdStop), stop(first.dogID, firstStop), stop(second.dogID, secondStop)))

		require.Len(t, created.Dogs, thirdStop)
		assert.Equal(t, first.dogID, created.Dogs[0].DogId)
		assert.Equal(t, second.dogID, created.Dogs[1].DogId)
		assert.Equal(t, third.dogID, created.Dogs[2].DogId)
		assert.Contains(t, created.RouteUrl, "origin=")
		assert.Contains(t, created.RouteUrl, "waypoints=")
	})

	t.Run("calendar failure is recorded and the request still succeeds", func(t *testing.T) {
		failing := newMockSync(errors.New("calendar down"), nil)
		failingEnv := env{pool: e.pool, location: e.location, sync: failing, handlers: appointments.NewHandlers(e.pool, failing, currencyEUR, e.location), userID: e.userID, serviceID: e.serviceID}
		fixture := e.createCustomerWithDog(t)

		created := failingEnv.create(t, e.input(futureStart(), stop(fixture.dogID, firstStop)))

		assert.Equal(t, api.Error, created.CalendarSyncStatus)
	})

	t.Run("unknown service is not found", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		body := e.input(futureStart(), stop(fixture.dogID, firstStop))
		body.ServiceId = uuid.New()

		got := e.createErr(t, body)
		assert.ErrorIs(t, got, apperr.ErrNotFound)
		assert.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(got))
	})

	t.Run("unknown user is not found", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		body := e.input(futureStart(), stop(fixture.dogID, firstStop))
		body.UserId = uuid.New()

		got := e.createErr(t, body)
		assert.ErrorIs(t, got, apperr.ErrNotFound)
		assert.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(got))
	})

	t.Run("unknown dog is not found", func(t *testing.T) {
		body := e.input(futureStart(), stop(uuid.New(), firstStop))

		got := e.createErr(t, body)
		assert.ErrorIs(t, got, apperr.ErrNotFound)
		assert.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(got))
	})

	t.Run("address of another customer is invalid", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		stranger := e.createCustomerWithDog(t)
		dog := stop(fixture.dogID, firstStop)
		dog.AddressId = &stranger.addressID

		got := e.createErr(t, e.input(futureStart(), dog))
		assert.ErrorIs(t, got, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonAddressNotOfCustomer, apperr.ReasonOf(got))
	})

	t.Run("customer without a default address is invalid", func(t *testing.T) {
		customerID := e.createCustomer(t)
		dogID := e.createDog(t, customerID)

		got := e.createErr(t, e.input(futureStart(), stop(dogID, firstStop)))
		assert.ErrorIs(t, got, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonNoDefaultAddress, apperr.ReasonOf(got))
	})

	t.Run("address id and new address together are invalid", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		dog := stop(fixture.dogID, firstStop)
		dog.AddressId = &fixture.addressID
		dog.NewAddress = &api.NewAddress{Label: labelNew, Street: streetNew, City: cityValue, Zip: zipValue}

		got := e.createErr(t, e.input(futureStart(), dog))
		assert.ErrorIs(t, got, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonAddressAmbiguous, apperr.ReasonOf(got))
	})

	t.Run("price override in another currency is invalid", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		dog := stop(fixture.dogID, firstStop)
		dog.PriceOverride = &api.Money{AmountMinor: priceAmount, Currency: currencyUSD}

		got := e.createErr(t, e.input(futureStart(), dog))
		assert.ErrorIs(t, got, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonCurrencyMismatch, apperr.ReasonOf(got))
	})

	t.Run("discount in another currency is invalid", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		dog := stop(fixture.dogID, firstStop)
		dog.Discount = &api.Money{AmountMinor: discountValue, Currency: currencyUSD}

		got := e.createErr(t, e.input(futureStart(), dog))
		assert.ErrorIs(t, got, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonCurrencyMismatch, apperr.ReasonOf(got))
	})

	t.Run("end before start is invalid", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		body := e.input(futureStart(), stop(fixture.dogID, firstStop))
		body.EndAt = body.StartAt.Add(-time.Hour)

		got := e.createErr(t, body)
		assert.ErrorIs(t, got, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonInvalid, apperr.ReasonOf(got))
	})

	t.Run("duplicate dog is invalid", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)

		err := e.createErr(t, e.input(futureStart(), stop(fixture.dogID, firstStop), stop(fixture.dogID, secondStop)))

		assert.ErrorIs(t, err, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonDuplicateDog, apperr.ReasonOf(err))
	})

	t.Run("duplicate stop order is invalid", func(t *testing.T) {
		first := e.createCustomerWithDog(t)
		second := e.createCustomerWithDog(t)

		err := e.createErr(t, e.input(futureStart(), stop(first.dogID, firstStop), stop(second.dogID, firstStop)))

		assert.ErrorIs(t, err, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonDuplicateStopOrder, apperr.ReasonOf(err))
	})

	t.Run("a failed create leaves no appointment and no inline address", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		inline := stop(fixture.dogID, firstStop)
		inline.NewAddress = &api.NewAddress{Label: labelNew, Street: streetNew, City: cityValue, Zip: zipValue}
		body := e.input(futureStart(), inline, stop(uuid.New(), secondStop))

		require.ErrorIs(t, e.createErr(t, body), apperr.ErrNotFound)

		var addresses int
		require.NoError(t, e.pool.QueryRow(t.Context(), "SELECT count(*) FROM customer_addresses WHERE customer_id = @id", pgx.NamedArgs{"id": fixture.customerID}).Scan(&addresses))
		assert.Equal(t, 1, addresses)
	})
}

func TestGetAppointment(t *testing.T) {
	e := newEnv(t)

	t.Run("returns the appointment", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		created := e.create(t, e.input(futureStart(), stop(fixture.dogID, firstStop)))

		resp, err := e.handlers.GetAppointment(t.Context(), api.GetAppointmentRequestObject{AppointmentId: created.Id})

		require.NoError(t, err)
		got, ok := resp.(api.GetAppointment200JSONResponse)
		require.True(t, ok)
		assert.Equal(t, created.Id, got.Id)
		assert.Equal(t, created.RouteUrl, got.RouteUrl)
	})

	t.Run("unknown appointment is not found", func(t *testing.T) {
		_, err := e.handlers.GetAppointment(t.Context(), api.GetAppointmentRequestObject{AppointmentId: uuid.New()})

		assert.ErrorIs(t, err, apperr.ErrNotFound)
		assert.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})
}

func TestUpdateAppointment(t *testing.T) {
	e := newEnv(t)

	t.Run("replaces the appointment fields and its dogs", func(t *testing.T) {
		first := e.createCustomerWithDog(t)
		second := e.createCustomerWithDog(t)
		otherUser := e.createUser(t)
		created := e.create(t, e.input(futureStart(), stop(first.dogID, firstStop)))
		body := e.input(futureStart()+time.Hour, stop(second.dogID, firstStop))
		body.UserId = otherUser

		resp, err := e.update(t, created.Id, body)

		require.NoError(t, err)
		updated, ok := resp.(api.UpdateAppointment200JSONResponse)
		require.True(t, ok)
		assert.Equal(t, otherUser, updated.UserId)
		assert.True(t, body.StartAt.Equal(updated.StartAt))
		require.Len(t, updated.Dogs, 1)
		assert.Equal(t, second.dogID, updated.Dogs[0].DogId)
		assert.Equal(t, api.Synced, updated.CalendarSyncStatus)
	})

	t.Run("keeps the saved default price when only the dates change", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		body := e.input(futureStart(), stop(fixture.dogID, firstStop))
		body.ServiceId = e.createService(t)
		created := e.create(t, body)
		e.setDefaultPrice(t, body.ServiceId, changedPrice, currencyEUR)
		e.setDogPrice(t, fixture.dogID, body.ServiceId, dogPrice, currencyEUR, longAgo)
		body.StartAt = body.StartAt.Add(durationHours * time.Hour)
		body.EndAt = body.EndAt.Add(durationHours * time.Hour)

		updated := e.mustUpdate(t, created.Id, body)

		requirePrice(t, updated.Dogs[0], defaultPrice, api.Default)
	})

	t.Run("keeps the saved dog price", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		e.setDogPrice(t, fixture.dogID, e.serviceID, dogPrice, currencyEUR, longAgo)
		body := e.input(futureStart(), stop(fixture.dogID, firstStop))
		created := e.create(t, body)
		e.setDogPrice(t, fixture.dogID, e.serviceID, changedPrice, currencyEUR, priceFromDay)

		updated := e.mustUpdate(t, created.Id, e.inputAt(t, afterMidnight, stop(fixture.dogID, firstStop)))

		requirePrice(t, updated.Dogs[0], dogPrice, api.List)
	})

	t.Run("looks the price up again when the service changes", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		body := e.input(futureStart(), stop(fixture.dogID, firstStop))
		otherServiceID := e.createService(t)
		e.setDefaultPrice(t, otherServiceID, changedPrice, currencyEUR)
		created := e.create(t, body)
		body.ServiceId = otherServiceID

		updated := e.mustUpdate(t, created.Id, body)

		requirePrice(t, updated.Dogs[0], changedPrice, api.Default)
	})

	t.Run("looks the price up again when the override is removed", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		dog := stop(fixture.dogID, firstStop)
		dog.PriceOverride = &api.Money{AmountMinor: priceAmount, Currency: currencyEUR}
		created := e.create(t, e.input(futureStart(), dog))

		updated := e.mustUpdate(t, created.Id, e.input(futureStart(), stop(fixture.dogID, firstStop)))

		requirePrice(t, updated.Dogs[0], defaultPrice, api.Default)
	})

	t.Run("saves a new override over the saved price", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		created := e.create(t, e.input(futureStart(), stop(fixture.dogID, firstStop)))
		dog := stop(fixture.dogID, firstStop)
		dog.PriceOverride = &api.Money{AmountMinor: priceAmount, Currency: currencyEUR}

		updated := e.mustUpdate(t, created.Id, e.input(futureStart(), dog))

		requirePrice(t, updated.Dogs[0], priceAmount, api.Override)
	})

	t.Run("looks up the price of an added dog and keeps the others", func(t *testing.T) {
		first := e.createCustomerWithDog(t)
		second := e.createCustomerWithDog(t)
		body := e.input(futureStart(), stop(first.dogID, firstStop))
		body.ServiceId = e.createService(t)
		created := e.create(t, body)
		e.setDefaultPrice(t, body.ServiceId, changedPrice, currencyEUR)
		body.Dogs = append(body.Dogs, stop(second.dogID, secondStop))

		updated := e.mustUpdate(t, created.Id, body)

		require.Len(t, updated.Dogs, secondStop)
		requirePrice(t, updated.Dogs[0], defaultPrice, api.Default)
		requirePrice(t, updated.Dogs[1], changedPrice, api.Default)
	})

	t.Run("keeps the saved pricing and step when only the dates change", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		body := e.input(futureStart(), stop(fixture.dogID, firstStop))
		body.ServiceId = e.createService(t)
		created := e.create(t, body)
		e.setTerms(t, body.ServiceId, api.Daily, changedStep)
		body.StartAt = body.StartAt.Add(durationHours * time.Hour)
		body.EndAt = body.EndAt.Add(durationHours * time.Hour)

		updated := e.mustUpdate(t, created.Id, body)

		assert.Equal(t, api.Hourly, updated.Dogs[0].Pricing)
		assert.Equal(t, defaultStep, e.savedStep(t, created.Id, fixture.dogID))
	})

	t.Run("keeps the saved pricing and step when an override is sent for a saved dog", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		body := e.input(futureStart(), stop(fixture.dogID, firstStop))
		body.ServiceId = e.createService(t)
		created := e.create(t, body)
		e.setTerms(t, body.ServiceId, api.Daily, changedStep)
		body.Dogs[0].PriceOverride = &api.Money{AmountMinor: priceAmount, Currency: currencyEUR}

		updated := e.mustUpdate(t, created.Id, body)

		requirePrice(t, updated.Dogs[0], priceAmount, api.Override)
		assert.Equal(t, api.Hourly, updated.Dogs[0].Pricing)
		assert.Equal(t, defaultStep, e.savedStep(t, created.Id, fixture.dogID))
	})

	t.Run("takes the current pricing and step when the override is removed", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		dog := stop(fixture.dogID, firstStop)
		dog.PriceOverride = &api.Money{AmountMinor: priceAmount, Currency: currencyEUR}
		body := e.input(futureStart(), dog)
		body.ServiceId = e.createService(t)
		created := e.create(t, body)
		e.setTerms(t, body.ServiceId, api.Daily, changedStep)
		body.Dogs[0].PriceOverride = nil

		updated := e.mustUpdate(t, created.Id, body)

		assert.Equal(t, api.Daily, updated.Dogs[0].Pricing)
		assert.Equal(t, changedStep, e.savedStep(t, created.Id, fixture.dogID))
	})

	t.Run("takes the pricing and step of a changed service", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		body := e.input(futureStart(), stop(fixture.dogID, firstStop))
		otherServiceID := e.createService(t)
		e.setTerms(t, otherServiceID, api.Daily, changedStep)
		created := e.create(t, body)
		body.ServiceId = otherServiceID

		updated := e.mustUpdate(t, created.Id, body)

		assert.Equal(t, api.Daily, updated.Dogs[0].Pricing)
		assert.Equal(t, changedStep, e.savedStep(t, created.Id, fixture.dogID))
	})

	t.Run("gives a dog added later the current pricing and step", func(t *testing.T) {
		first := e.createCustomerWithDog(t)
		second := e.createCustomerWithDog(t)
		body := e.input(futureStart(), stop(first.dogID, firstStop))
		body.ServiceId = e.createService(t)
		created := e.create(t, body)
		e.setTerms(t, body.ServiceId, api.Daily, changedStep)
		body.Dogs = append(body.Dogs, stop(second.dogID, secondStop))

		updated := e.mustUpdate(t, created.Id, body)

		require.Len(t, updated.Dogs, secondStop)
		assert.Equal(t, api.Hourly, updated.Dogs[0].Pricing)
		assert.Equal(t, api.Daily, updated.Dogs[1].Pricing)
		assert.Equal(t, defaultStep, e.savedStep(t, created.Id, first.dogID))
		assert.Equal(t, changedStep, e.savedStep(t, created.Id, second.dogID))
	})

	t.Run("a kept price in another currency is invalid", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		body := e.input(futureStart(), stop(fixture.dogID, firstStop))
		created := e.create(t, body)
		e.exec(t, "UPDATE appointment_dogs SET currency = @currency WHERE appointment_id = @id", pgx.NamedArgs{"id": created.Id, "currency": currencyUSD})

		_, err := e.update(t, created.Id, body)

		assert.ErrorIs(t, err, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonCurrencyMismatch, apperr.ReasonOf(err))
	})

	t.Run("passes the stored calendar event id to the sync", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		created := e.create(t, e.input(futureStart(), stop(fixture.dogID, firstStop)))
		require.Empty(t, e.sync.UpsertCalls()[len(e.sync.UpsertCalls())-1].Appointment.EventID)

		_, err := e.update(t, created.Id, e.input(futureStart(), stop(fixture.dogID, firstStop)))

		require.NoError(t, err)
		assert.Equal(t, eventID, e.sync.UpsertCalls()[len(e.sync.UpsertCalls())-1].Appointment.EventID)
	})

	t.Run("a done appointment conflicts", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		created := e.create(t, e.input(pastStart(), stop(fixture.dogID, firstStop)))
		e.setStatus(t, created.Id, string(api.Done))

		_, err := e.update(t, created.Id, e.input(futureStart(), stop(fixture.dogID, firstStop)))

		assert.ErrorIs(t, err, apperr.ErrConflict)
		assert.Equal(t, apperr.ReasonAppointmentNotScheduled, apperr.ReasonOf(err))
	})

	t.Run("unknown appointment is not found", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)

		_, err := e.update(t, uuid.New(), e.input(futureStart(), stop(fixture.dogID, firstStop)))

		assert.ErrorIs(t, err, apperr.ErrNotFound)
		assert.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})

	t.Run("a rejected replace keeps the previous dogs", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		created := e.create(t, e.input(futureStart(), stop(fixture.dogID, firstStop)))

		_, err := e.update(t, created.Id, e.input(futureStart(), stop(uuid.New(), firstStop)))

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
		resp, getErr := e.handlers.GetAppointment(t.Context(), api.GetAppointmentRequestObject{AppointmentId: created.Id})
		require.NoError(t, getErr)
		got, ok := resp.(api.GetAppointment200JSONResponse)
		require.True(t, ok)
		require.Len(t, got.Dogs, 1)
		assert.Equal(t, fixture.dogID, got.Dogs[0].DogId)
	})

	t.Run("unknown service is not found", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		created := e.create(t, e.input(futureStart(), stop(fixture.dogID, firstStop)))
		body := e.input(futureStart(), stop(fixture.dogID, firstStop))
		body.ServiceId = uuid.New()

		_, err := e.update(t, created.Id, body)

		assert.ErrorIs(t, err, apperr.ErrNotFound)
		assert.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})
}

func TestCancelAppointment(t *testing.T) {
	e := newEnv(t)

	t.Run("cancels a scheduled appointment and deletes its calendar event", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		created := e.create(t, e.input(futureStart(), stop(fixture.dogID, firstStop)))

		resp, err := e.cancel(t, created.Id)

		require.NoError(t, err)
		cancelled, ok := resp.(api.CancelAppointment200JSONResponse)
		require.True(t, ok)
		assert.Equal(t, api.Cancelled, cancelled.Status)
		var deleted []string
		for _, call := range e.sync.DeleteCalls() {
			deleted = append(deleted, call.EventID)
		}
		assert.Contains(t, deleted, eventID)
		var stored *string
		require.NoError(t, e.pool.QueryRow(t.Context(), "SELECT calendar_event_id FROM appointments WHERE id = @id", pgx.NamedArgs{"id": created.Id}).Scan(&stored))
		assert.Nil(t, stored)
	})

	t.Run("a failing calendar delete is recorded and the request still succeeds", func(t *testing.T) {
		failing := newMockSync(nil, errors.New("calendar down"))
		failingEnv := env{pool: e.pool, location: e.location, sync: failing, handlers: appointments.NewHandlers(e.pool, failing, currencyEUR, e.location), userID: e.userID, serviceID: e.serviceID}
		fixture := e.createCustomerWithDog(t)
		created := failingEnv.create(t, e.input(futureStart(), stop(fixture.dogID, firstStop)))

		resp, err := failingEnv.cancel(t, created.Id)

		require.NoError(t, err)
		cancelled, ok := resp.(api.CancelAppointment200JSONResponse)
		require.True(t, ok)
		assert.Equal(t, api.Error, cancelled.CalendarSyncStatus)
	})

	t.Run("an appointment without a stored event id ends synced", func(t *testing.T) {
		failing := newMockSync(errors.New("calendar down"), nil)
		failingEnv := env{pool: e.pool, location: e.location, sync: failing, handlers: appointments.NewHandlers(e.pool, failing, currencyEUR, e.location), userID: e.userID, serviceID: e.serviceID}
		fixture := e.createCustomerWithDog(t)
		created := failingEnv.create(t, e.input(futureStart(), stop(fixture.dogID, firstStop)))
		require.Equal(t, api.Error, created.CalendarSyncStatus)

		resp, err := failingEnv.cancel(t, created.Id)

		require.NoError(t, err)
		cancelled, ok := resp.(api.CancelAppointment200JSONResponse)
		require.True(t, ok)
		assert.Equal(t, api.Synced, cancelled.CalendarSyncStatus)
		assert.Empty(t, failing.DeleteCalls())
	})

	t.Run("a cancelled appointment conflicts", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		created := e.create(t, e.input(futureStart(), stop(fixture.dogID, firstStop)))
		_, err := e.cancel(t, created.Id)
		require.NoError(t, err)

		_, err = e.cancel(t, created.Id)

		assert.ErrorIs(t, err, apperr.ErrConflict)
		assert.Equal(t, apperr.ReasonAppointmentNotScheduled, apperr.ReasonOf(err))
	})

	t.Run("unknown appointment is not found", func(t *testing.T) {
		_, err := e.cancel(t, uuid.New())

		assert.ErrorIs(t, err, apperr.ErrNotFound)
		assert.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})
}

func TestMarkAppointmentDone(t *testing.T) {
	e := newEnv(t)

	t.Run("marks a started appointment done by the acting user", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		created := e.create(t, e.input(pastStart(), stop(fixture.dogID, firstStop)))

		resp, err := e.done(t, created.Id)

		require.NoError(t, err)
		marked, ok := resp.(api.MarkAppointmentDone200JSONResponse)
		require.True(t, ok)
		assert.Equal(t, api.Done, marked.Status)
		assert.NotNil(t, marked.DoneAt)
		require.NotNil(t, marked.DoneBy)
		assert.Equal(t, e.userID, *marked.DoneBy)
	})

	t.Run("an appointment in the future conflicts", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		created := e.create(t, e.input(futureStart(), stop(fixture.dogID, firstStop)))

		_, err := e.done(t, created.Id)

		assert.ErrorIs(t, err, apperr.ErrConflict)
		assert.Equal(t, apperr.ReasonAppointmentNotStarted, apperr.ReasonOf(err))
		assert.Equal(t, string(api.Scheduled), e.status(t, created.Id))
	})

	t.Run("a done appointment conflicts", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		created := e.create(t, e.input(pastStart(), stop(fixture.dogID, firstStop)))
		_, err := e.done(t, created.Id)
		require.NoError(t, err)

		_, err = e.done(t, created.Id)

		assert.ErrorIs(t, err, apperr.ErrConflict)
		assert.Equal(t, apperr.ReasonAppointmentNotScheduled, apperr.ReasonOf(err))
	})

	t.Run("a cancelled appointment conflicts", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		created := e.create(t, e.input(pastStart(), stop(fixture.dogID, firstStop)))
		_, err := e.cancel(t, created.Id)
		require.NoError(t, err)

		_, err = e.done(t, created.Id)

		assert.ErrorIs(t, err, apperr.ErrConflict)
		assert.Equal(t, apperr.ReasonAppointmentNotScheduled, apperr.ReasonOf(err))
	})

	t.Run("unknown appointment is not found", func(t *testing.T) {
		_, err := e.done(t, uuid.New())

		assert.ErrorIs(t, err, apperr.ErrNotFound)
		assert.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})

	t.Run("missing identity fails", func(t *testing.T) {
		_, err := e.handlers.MarkAppointmentDone(t.Context(), api.MarkAppointmentDoneRequestObject{AppointmentId: uuid.New()})

		assert.Error(t, err)
	})
}

func TestMarkAppointmentNoShow(t *testing.T) {
	e := newEnv(t)

	t.Run("marks a started appointment no-show", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		created := e.create(t, e.input(pastStart(), stop(fixture.dogID, firstStop)))

		resp, err := e.noShow(t, created.Id)

		require.NoError(t, err)
		marked, ok := resp.(api.MarkAppointmentNoShow200JSONResponse)
		require.True(t, ok)
		assert.Equal(t, api.NoShow, marked.Status)
		assert.Nil(t, marked.DoneAt)
	})

	t.Run("an appointment in the future conflicts", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		created := e.create(t, e.input(futureStart(), stop(fixture.dogID, firstStop)))

		_, err := e.noShow(t, created.Id)

		assert.ErrorIs(t, err, apperr.ErrConflict)
		assert.Equal(t, apperr.ReasonAppointmentNotStarted, apperr.ReasonOf(err))
	})

	t.Run("a no-show appointment conflicts", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		created := e.create(t, e.input(pastStart(), stop(fixture.dogID, firstStop)))
		_, err := e.noShow(t, created.Id)
		require.NoError(t, err)

		_, err = e.noShow(t, created.Id)

		assert.ErrorIs(t, err, apperr.ErrConflict)
		assert.Equal(t, apperr.ReasonAppointmentNotScheduled, apperr.ReasonOf(err))
	})

	t.Run("unknown appointment is not found", func(t *testing.T) {
		_, err := e.noShow(t, uuid.New())

		assert.ErrorIs(t, err, apperr.ErrNotFound)
		assert.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})
}

func TestReopenAppointment(t *testing.T) {
	e := newEnv(t)

	t.Run("reopens a done appointment and clears done fields", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		created := e.create(t, e.input(pastStart(), stop(fixture.dogID, firstStop)))
		_, err := e.done(t, created.Id)
		require.NoError(t, err)

		resp, err := e.reopen(t, created.Id)

		require.NoError(t, err)
		reopened, ok := resp.(api.ReopenAppointment200JSONResponse)
		require.True(t, ok)
		assert.Equal(t, api.Scheduled, reopened.Status)
		assert.Nil(t, reopened.DoneAt)
		assert.Nil(t, reopened.DoneBy)
	})

	t.Run("reopens a cancelled appointment", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		created := e.create(t, e.input(futureStart(), stop(fixture.dogID, firstStop)))
		_, err := e.cancel(t, created.Id)
		require.NoError(t, err)
		upsertsBefore := len(e.sync.UpsertCalls())

		_, err = e.reopen(t, created.Id)

		require.NoError(t, err)
		assert.Equal(t, string(api.Scheduled), e.status(t, created.Id))
		assert.Greater(t, len(e.sync.UpsertCalls()), upsertsBefore)
	})

	t.Run("reopens a no-show appointment", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		created := e.create(t, e.input(pastStart(), stop(fixture.dogID, firstStop)))
		_, err := e.noShow(t, created.Id)
		require.NoError(t, err)

		_, err = e.reopen(t, created.Id)

		require.NoError(t, err)
		assert.Equal(t, string(api.Scheduled), e.status(t, created.Id))
	})

	t.Run("a scheduled appointment conflicts", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		created := e.create(t, e.input(futureStart(), stop(fixture.dogID, firstStop)))

		_, err := e.reopen(t, created.Id)

		assert.ErrorIs(t, err, apperr.ErrConflict)
		assert.Equal(t, apperr.ReasonAppointmentAlreadyScheduled, apperr.ReasonOf(err))
	})

	t.Run("an invoiced appointment conflicts", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		created := e.create(t, e.input(pastStart(), stop(fixture.dogID, firstStop)))
		_, err := e.done(t, created.Id)
		require.NoError(t, err)
		invoiceID := uuid.New()
		e.exec(t, "INSERT INTO invoices (id, customer_id, period_from, period_to, subtotal, total, currency) VALUES (@id, @customer_id, current_date, current_date, @amount, @amount, @currency)",
			pgx.NamedArgs{"id": invoiceID, "customer_id": fixture.customerID, "amount": invoiceAmount, "currency": currencyEUR})
		t.Cleanup(func() { e.exec(t, "DELETE FROM invoices WHERE id = @id", pgx.NamedArgs{"id": invoiceID}) })
		e.exec(t, "INSERT INTO invoice_rows (invoice_id, customer_id, appointment_id, dog_id, service_date, service_name, pricing, qty, unit_price, price_source, amount, currency) VALUES (@invoice_id, @customer_id, @appointment_id, @dog_id, current_date, @service_name, @pricing, @qty, @amount, 'list', @amount, @currency)",
			pgx.NamedArgs{"invoice_id": invoiceID, "customer_id": fixture.customerID, "appointment_id": created.Id, "dog_id": fixture.dogID, "service_name": namePrefix, "pricing": pricingValue, "qty": invoiceQty, "amount": invoiceAmount, "currency": currencyEUR})

		_, err = e.reopen(t, created.Id)

		assert.ErrorIs(t, err, apperr.ErrConflict)
		assert.Equal(t, apperr.ReasonAppointmentInvoiced, apperr.ReasonOf(err))
		assert.Equal(t, string(api.Done), e.status(t, created.Id))
	})

	t.Run("a reopen waiting on a generation that bills the appointment conflicts", func(t *testing.T) {
		fixture := e.createCustomerWithDog(t)
		created := e.create(t, e.input(pastStart(), stop(fixture.dogID, firstStop)))
		_, err := e.done(t, created.Id)
		require.NoError(t, err)
		ctx := context.WithoutCancel(t.Context())
		tx, err := e.pool.Begin(ctx)
		require.NoError(t, err)
		t.Cleanup(func() { _ = tx.Rollback(ctx) })
		var pid int32
		require.NoError(t, tx.QueryRow(ctx, "SELECT pg_backend_pid()").Scan(&pid))
		_, err = tx.Exec(ctx, "SELECT id FROM appointments WHERE id = @id FOR UPDATE", pgx.NamedArgs{"id": created.Id})
		require.NoError(t, err)
		invoiceID := uuid.New()
		_, err = tx.Exec(ctx, "INSERT INTO invoices (id, customer_id, period_from, period_to, subtotal, total, currency) VALUES (@id, @customer_id, current_date, current_date, @amount, @amount, @currency)",
			pgx.NamedArgs{"id": invoiceID, "customer_id": fixture.customerID, "amount": invoiceAmount, "currency": currencyEUR})
		require.NoError(t, err)
		t.Cleanup(func() { e.exec(t, "DELETE FROM invoices WHERE id = @id", pgx.NamedArgs{"id": invoiceID}) })
		_, err = tx.Exec(ctx, "INSERT INTO invoice_rows (invoice_id, customer_id, appointment_id, dog_id, service_date, service_name, pricing, qty, unit_price, price_source, amount, currency) VALUES (@invoice_id, @customer_id, @appointment_id, @dog_id, current_date, @service_name, @pricing, @qty, @amount, 'list', @amount, @currency)",
			pgx.NamedArgs{"invoice_id": invoiceID, "customer_id": fixture.customerID, "appointment_id": created.Id, "dog_id": fixture.dogID, "service_name": namePrefix, "pricing": pricingValue, "qty": invoiceQty, "amount": invoiceAmount, "currency": currencyEUR})
		require.NoError(t, err)
		reopened := make(chan error, 1)
		go func() {
			_, reopenErr := e.reopen(t, created.Id)
			reopened <- reopenErr
		}()
		require.Eventually(t, func() bool {
			var blocked int
			countErr := e.pool.QueryRow(ctx, "SELECT count(*) FROM pg_stat_activity WHERE @pid = ANY(pg_blocking_pids(pid))", pgx.NamedArgs{"pid": pid}).Scan(&blocked)

			return countErr == nil && blocked > 0
		}, blockTimeout, blockPoll)

		require.NoError(t, tx.Commit(ctx))

		got := <-reopened
		assert.ErrorIs(t, got, apperr.ErrConflict)
		assert.Equal(t, apperr.ReasonAppointmentInvoiced, apperr.ReasonOf(got))
		assert.Equal(t, string(api.Done), e.status(t, created.Id))
	})

	t.Run("unknown appointment is not found", func(t *testing.T) {
		_, err := e.reopen(t, uuid.New())

		assert.ErrorIs(t, err, apperr.ErrNotFound)
		assert.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})
}

func TestListAppointments(t *testing.T) {
	e := newEnv(t)
	first := e.createCustomerWithDog(t)
	second := e.createCustomerWithDog(t)
	otherUser := e.createUser(t)
	early := e.create(t, e.input(pastStart(), stop(first.dogID, firstStop)))
	middle := e.create(t, e.input(futureStart(), stop(second.dogID, firstStop), stop(first.dogID, secondStop)))
	lateBody := e.input(futureStart()*thirdStop, stop(second.dogID, firstStop))
	lateBody.UserId = otherUser
	late := e.create(t, lateBody)
	_, err := e.cancel(t, late.Id)
	require.NoError(t, err)

	t.Run("filters by customer", func(t *testing.T) {
		list := e.list(t, api.ListAppointmentsParams{CustomerId: &first.customerID})

		assert.Equal(t, []uuid.UUID{early.Id, middle.Id}, ids(list))
		assert.Equal(t, secondStop, list.Total)
	})

	t.Run("filters by user", func(t *testing.T) {
		list := e.list(t, api.ListAppointmentsParams{UserId: &otherUser})

		assert.Equal(t, []uuid.UUID{late.Id}, ids(list))
	})

	t.Run("filters by status", func(t *testing.T) {
		status := api.Cancelled
		list := e.list(t, api.ListAppointmentsParams{Status: &status, CustomerId: &second.customerID})

		assert.Equal(t, []uuid.UUID{late.Id}, ids(list))
	})

	t.Run("filters by from and to", func(t *testing.T) {
		from := middle.StartAt
		to := middle.StartAt
		list := e.list(t, api.ListAppointmentsParams{From: &from, To: &to, CustomerId: &second.customerID})

		assert.Equal(t, []uuid.UUID{middle.Id}, ids(list))
	})

	t.Run("orders by start time and loads dogs for the page", func(t *testing.T) {
		list := e.list(t, api.ListAppointmentsParams{CustomerId: &first.customerID})

		require.Len(t, list.Items, secondStop)
		assert.Len(t, list.Items[0].Dogs, 1)
		require.Len(t, list.Items[1].Dogs, secondStop)
		assert.Equal(t, second.dogID, list.Items[1].Dogs[0].DogId)
		assert.Equal(t, first.dogID, list.Items[1].Dogs[1].DogId)
	})

	t.Run("pages with limit and offset and reports the total", func(t *testing.T) {
		limit := smallPage
		offset := smallPage
		list := e.list(t, api.ListAppointmentsParams{CustomerId: &first.customerID, Limit: &limit, Offset: &offset})

		assert.Equal(t, []uuid.UUID{middle.Id}, ids(list))
		assert.Equal(t, secondStop, list.Total)
	})

	t.Run("an empty result is an empty list", func(t *testing.T) {
		stranger := uuid.New()
		list := e.list(t, api.ListAppointmentsParams{CustomerId: &stranger})

		assert.NotNil(t, list.Items)
		assert.Empty(t, list.Items)
		assert.Zero(t, list.Total)
	})
}

func TestNotificationsReset(t *testing.T) {
	e := newEnv(t)
	fixture := e.createCustomerWithDog(t)
	otherDog := e.createNamedDog(t, fixture.customerID, otherDogName)
	otherService := e.createService(t)
	otherUser := e.createUser(t)
	notified := func(t *testing.T, input *api.AppointmentInput) uuid.UUID {
		t.Helper()
		id := e.create(t, input).Id
		e.exec(t, `INSERT INTO appointment_notifications (appointment_id, kind, attempts, next_attempt_at, delivered_at, closed_at)
			SELECT @id, kind, 1, now(), now(), now() FROM unnest(enum_range(NULL::notification_kind)) AS kind`, pgx.NamedArgs{"id": id})

		return id
	}
	count := func(t *testing.T, id uuid.UUID) int {
		t.Helper()
		var found int
		require.NoError(t, e.pool.QueryRow(t.Context(), "SELECT count(*) FROM appointment_notifications WHERE appointment_id = @id", pgx.NamedArgs{"id": id}).Scan(&found))

		return found
	}

	const kinds = 2
	tests := []struct {
		name   string
		change func(input *api.AppointmentInput)
		want   int
	}{
		{name: "saving without changes keeps them", change: func(*api.AppointmentInput) {}, want: kinds},
		{name: "a discount keeps them", change: func(input *api.AppointmentInput) {
			input.Dogs[0].Discount = &api.Money{AmountMinor: 1, Currency: currencyEUR}
		}, want: kinds},
		{name: "another dog keeps them", change: func(input *api.AppointmentInput) { input.Dogs[0].DogId = otherDog }, want: kinds},
		{name: "another service keeps them", change: func(input *api.AppointmentInput) { input.ServiceId = otherService }, want: kinds},
		{name: "another start keeps them", change: func(input *api.AppointmentInput) { input.StartAt = input.StartAt.Add(-time.Minute) }, want: kinds},
		{name: "another end deletes them", change: func(input *api.AppointmentInput) { input.EndAt = input.EndAt.Add(time.Minute) }},
		{name: "another user deletes them", change: func(input *api.AppointmentInput) { input.UserId = otherUser }},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			input := e.input(futureStart(), stop(fixture.dogID, firstStop))
			id := notified(t, input)
			other := notified(t, input)
			test.change(input)

			_, err := e.update(t, id, input)

			require.NoError(t, err)
			assert.Equal(t, test.want, count(t, id))
			assert.Equal(t, kinds, count(t, other))
		})
	}

	t.Run("reopen deletes them", func(t *testing.T) {
		input := e.input(futureStart(), stop(fixture.dogID, firstStop))
		id, other := notified(t, input), notified(t, input)
		_, err := e.cancel(t, id)
		require.NoError(t, err)
		require.Equal(t, kinds, count(t, id))

		_, err = e.reopen(t, id)

		require.NoError(t, err)
		assert.Zero(t, count(t, id))
		assert.Equal(t, kinds, count(t, other))
	})
}

func TestAppointmentDogNames(t *testing.T) {
	e := newEnv(t)
	firstCustomer := e.createCustomer(t)
	e.createAddress(t, firstCustomer, labelHome, streetHome+" "+firstCustomer.String(), true)
	firstDog := e.createNamedDog(t, firstCustomer, dogName)
	secondCustomer := e.createCustomer(t)
	e.createAddress(t, secondCustomer, labelHome, streetHome+" "+secondCustomer.String(), true)
	secondDog := e.createNamedDog(t, secondCustomer, otherDogName)
	created := e.create(t, e.input(futureStart(), stop(firstDog, firstStop), stop(secondDog, secondStop)))

	assertNames := func(t *testing.T, got api.Appointment) {
		t.Helper()
		require.Len(t, got.Dogs, 2)
		assert.Equal(t, dogName, got.Dogs[0].DogName)
		assert.Equal(t, firstCustomer, got.Dogs[0].CustomerId)
		assert.Equal(t, namePrefix+"-"+firstCustomer.String(), got.Dogs[0].CustomerName)
		assert.Equal(t, otherDogName, got.Dogs[1].DogName)
		assert.Equal(t, secondCustomer, got.Dogs[1].CustomerId)
		assert.Equal(t, namePrefix+"-"+secondCustomer.String(), got.Dogs[1].CustomerName)
	}

	t.Run("the created appointment carries the names", func(t *testing.T) {
		assertNames(t, created)
	})

	t.Run("the fetched appointment carries the names", func(t *testing.T) {
		resp, err := e.handlers.GetAppointment(t.Context(), api.GetAppointmentRequestObject{AppointmentId: created.Id})

		require.NoError(t, err)
		got, ok := resp.(api.GetAppointment200JSONResponse)
		require.True(t, ok)
		assertNames(t, api.Appointment(got))
	})

	t.Run("the listed appointment carries the names", func(t *testing.T) {
		list := e.list(t, api.ListAppointmentsParams{CustomerId: &firstCustomer})

		require.Len(t, list.Items, 1)
		assertNames(t, list.Items[0])
	})
}

func TestUpdateAppointmentInvalidInput(t *testing.T) {
	e := newEnv(t)
	fixture := e.createCustomerWithDog(t)
	created := e.create(t, e.input(futureStart(), stop(fixture.dogID, firstStop)))

	t.Run("duplicate dog is invalid", func(t *testing.T) {
		_, err := e.update(t, created.Id, e.input(futureStart(), stop(fixture.dogID, firstStop), stop(fixture.dogID, secondStop)))

		assert.ErrorIs(t, err, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonDuplicateDog, apperr.ReasonOf(err))
	})

	t.Run("duplicate stop order is invalid", func(t *testing.T) {
		second := e.createCustomerWithDog(t)

		_, err := e.update(t, created.Id, e.input(futureStart(), stop(fixture.dogID, firstStop), stop(second.dogID, firstStop)))

		assert.ErrorIs(t, err, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonDuplicateStopOrder, apperr.ReasonOf(err))
	})

	t.Run("price override in another currency is invalid", func(t *testing.T) {
		dog := stop(fixture.dogID, firstStop)
		dog.PriceOverride = &api.Money{AmountMinor: priceAmount, Currency: currencyUSD}

		_, err := e.update(t, created.Id, e.input(futureStart(), dog))

		assert.ErrorIs(t, err, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonCurrencyMismatch, apperr.ReasonOf(err))
	})

	t.Run("address id and new address together are invalid", func(t *testing.T) {
		dog := stop(fixture.dogID, firstStop)
		dog.AddressId = &fixture.addressID
		dog.NewAddress = &api.NewAddress{Label: labelNew, Street: streetNew, City: cityValue, Zip: zipValue}

		_, err := e.update(t, created.Id, e.input(futureStart(), dog))

		assert.ErrorIs(t, err, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonAddressAmbiguous, apperr.ReasonOf(err))
	})

	t.Run("address of another customer is invalid", func(t *testing.T) {
		stranger := e.createCustomerWithDog(t)
		dog := stop(fixture.dogID, firstStop)
		dog.AddressId = &stranger.addressID

		_, err := e.update(t, created.Id, e.input(futureStart(), dog))

		assert.ErrorIs(t, err, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonAddressNotOfCustomer, apperr.ReasonOf(err))
	})

	t.Run("customer without a default address is invalid", func(t *testing.T) {
		customerID := e.createCustomer(t)
		dogID := e.createDog(t, customerID)

		_, err := e.update(t, created.Id, e.input(futureStart(), stop(dogID, firstStop)))

		assert.ErrorIs(t, err, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonNoDefaultAddress, apperr.ReasonOf(err))
	})

	t.Run("end before start is invalid", func(t *testing.T) {
		body := e.input(futureStart(), stop(fixture.dogID, firstStop))
		body.EndAt = body.StartAt.Add(-time.Hour)

		_, err := e.update(t, created.Id, body)

		assert.ErrorIs(t, err, apperr.ErrInvalid)
		assert.Equal(t, apperr.ReasonInvalid, apperr.ReasonOf(err))
	})
}
