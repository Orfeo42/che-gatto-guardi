package seed

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5/pgtype"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/appointments"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/identity"
)

const firstStopOrder = 1

var ErrNotEmpty = errors.New("database already holds data")

type Params struct {
	User     config.LocalUser
	Currency string
	Location *time.Location
	Now      time.Time
}

type booking struct {
	start  time.Time
	status db.AppointmentStatus
	visit  visit
}

type references struct {
	userID      uuid.UUID
	currency    string
	location    *time.Location
	customerIDs []uuid.UUID
	addressIDs  []uuid.UUID
	dogIDs      []uuid.UUID
	serviceIDs  []uuid.UUID
}

func Run(ctx context.Context, pool *pgxpool.Pool, params Params) error {
	tx, err := pool.Begin(ctx)
	if err != nil {
		return fmt.Errorf("begin transaction: %w", err)
	}
	defer func() { _ = tx.Rollback(ctx) }()
	queries := db.New(tx)

	if err = queries.LockCustomersTable(ctx); err != nil {
		return fmt.Errorf("lock customers: %w", err)
	}
	if err = queries.LockServicesTable(ctx); err != nil {
		return fmt.Errorf("lock services: %w", err)
	}
	existingCustomers, err := queries.CountCustomers(ctx, pgtype.Text{})
	if err != nil {
		return fmt.Errorf("count customers: %w", err)
	}
	existingServices, err := queries.CountServices(ctx)
	if err != nil {
		return fmt.Errorf("count services: %w", err)
	}
	if existingCustomers > 0 || existingServices > 0 {
		return ErrNotEmpty
	}

	local, err := identity.NewLocal(ctx, queries, params.User)
	if err != nil {
		return fmt.Errorf("init local identity: %w", err)
	}
	userID, err := local.Resolve(nil)
	if err != nil {
		return fmt.Errorf("resolve local identity: %w", err)
	}

	refs := references{userID: userID, currency: params.Currency, location: params.Location}
	if refs.customerIDs, err = createCustomers(ctx, queries); err != nil {
		return err
	}
	if refs.addressIDs, err = createAddresses(ctx, queries, refs.customerIDs); err != nil {
		return err
	}
	if refs.dogIDs, err = createDogs(ctx, queries, refs.customerIDs); err != nil {
		return err
	}
	if refs.serviceIDs, err = createServices(ctx, queries, params.Currency); err != nil {
		return err
	}
	if err = createPrices(ctx, queries, refs, params.Now.In(params.Location)); err != nil {
		return err
	}
	planned := bookings(params.Now, params.Location)
	for _, item := range planned {
		if err = createAppointment(ctx, queries, refs, item); err != nil {
			return err
		}
	}

	if err = tx.Commit(ctx); err != nil {
		return fmt.Errorf("commit transaction: %w", err)
	}
	slog.LogAttrs(ctx, slog.LevelInfo, "demo data inserted",
		slog.Int("customers", len(refs.customerIDs)),
		slog.Int("dogs", len(refs.dogIDs)),
		slog.Int("appointments", len(planned)),
	)

	return nil
}

func createCustomers(ctx context.Context, queries *db.Queries) ([]uuid.UUID, error) {
	ids := make([]uuid.UUID, 0, len(demoCustomers))
	for _, item := range demoCustomers {
		created, err := queries.CreateCustomer(ctx, db.CreateCustomerParams{
			Name:  item.name,
			Phone: db.TextFromPtr(&item.phone),
			Email: db.TextFromPtr(&item.email),
		})
		if err != nil {
			return nil, fmt.Errorf("create customer: %w", err)
		}
		ids = append(ids, created.ID)
	}

	return ids, nil
}

func createAddresses(ctx context.Context, queries *db.Queries, customerIDs []uuid.UUID) ([]uuid.UUID, error) {
	ids := make([]uuid.UUID, 0, len(demoAddresses))
	for _, item := range demoAddresses {
		created, err := queries.CreateCustomerAddress(ctx, db.CreateCustomerAddressParams{
			CustomerID: customerIDs[item.customer],
			Label:      item.label,
			Street:     item.street,
			City:       demoCity,
			Zip:        demoZip,
			IsDefault:  item.isDefault,
		})
		if err != nil {
			return nil, fmt.Errorf("create customer address: %w", err)
		}
		ids = append(ids, created.ID)
	}

	return ids, nil
}

func createDogs(ctx context.Context, queries *db.Queries, customerIDs []uuid.UUID) ([]uuid.UUID, error) {
	ids := make([]uuid.UUID, 0, len(demoDogs))
	for _, item := range demoDogs {
		created, err := queries.CreateDog(ctx, db.CreateDogParams{
			CustomerID: customerIDs[item.customer],
			Name:       item.name,
			Breed:      db.TextFromPtr(&item.breed),
		})
		if err != nil {
			return nil, fmt.Errorf("create dog: %w", err)
		}
		ids = append(ids, created.ID)
	}

	return ids, nil
}

func createServices(ctx context.Context, queries *db.Queries, currency string) ([]uuid.UUID, error) {
	ids := make([]uuid.UUID, 0, len(demoServices))
	for _, item := range demoServices {
		created, err := queries.CreateService(ctx, db.CreateServiceParams{
			Name:               item.name,
			Pricing:            item.pricing,
			BillingStepMinutes: item.stepMinutes,
			DefaultPrice:       item.defaultCents,
			Currency:           currency,
		})
		if err != nil {
			return nil, fmt.Errorf("create service: %w", err)
		}
		ids = append(ids, created.ID)
	}

	return ids, nil
}

func createPrices(ctx context.Context, queries *db.Queries, refs references, now time.Time) error {
	validFrom := time.Date(now.Year(), now.Month()-2, 1, 0, 0, 0, 0, time.UTC)
	for _, item := range demoPrices {
		if _, err := queries.CreateDogPrice(ctx, db.CreateDogPriceParams{
			DogID:     refs.dogIDs[item.dog],
			ServiceID: refs.serviceIDs[item.service],
			Amount:    item.cents,
			Currency:  refs.currency,
			ValidFrom: pgtype.Date{Time: validFrom, Valid: true},
		}); err != nil {
			return fmt.Errorf("create dog price: %w", err)
		}
	}

	return nil
}

func bookings(now time.Time, location *time.Location) []booking {
	local := now.In(location)
	today := time.Date(local.Year(), local.Month(), local.Day(), 0, 0, 0, 0, location)
	monthStart := time.Date(local.Year(), local.Month(), 1, 0, 0, 0, 0, location)
	lastMonthStart := monthStart.AddDate(0, -1, 0)

	planned := []booking{
		{start: lastMonthStart.AddDate(0, 0, noShowDayOfLastMonth), status: db.AppointmentStatusNoShow, visit: noShowVisit},
		{start: lastMonthStart.AddDate(0, 0, cancelledDayOfLastMonth), status: db.AppointmentStatusCancelled, visit: cancelledVisit},
		{start: today.AddDate(0, 0, -overdueDaysAgo), status: db.AppointmentStatusScheduled, visit: overdueVisit},
	}
	lastMonthDays := monthStart.AddDate(0, 0, -1).Day()
	pastDays := lastMonthDays + local.Day() - 1
	for index, item := range doneVisits {
		offset := index * (pastDays - 1) / (len(doneVisits) - 1)
		planned = append(planned, booking{start: lastMonthStart.AddDate(0, 0, offset), status: db.AppointmentStatusDone, visit: item})
	}
	for _, item := range upcomingVisits {
		planned = append(planned, booking{start: today.AddDate(0, 0, item.daysAhead), status: db.AppointmentStatusScheduled, visit: item.visit})
	}

	for index, item := range planned {
		planned[index].start = time.Date(item.start.Year(), item.start.Month(), item.start.Day(), item.visit.hour, 0, 0, 0, location)
	}

	return planned
}

func createAppointment(ctx context.Context, queries *db.Queries, refs references, item booking) error {
	created, err := queries.CreateAppointment(ctx, db.CreateAppointmentParams{
		StartAt:   pgtype.Timestamptz{Time: item.start, Valid: true},
		EndAt:     pgtype.Timestamptz{Time: item.start.Add(item.visit.length), Valid: true},
		ServiceID: refs.serviceIDs[item.visit.service],
		UserID:    refs.userID,
	})
	if err != nil {
		return fmt.Errorf("create appointment: %w", err)
	}

	dogIDs := make([]uuid.UUID, 0, len(item.visit.stops))
	overrides := make(map[uuid.UUID]int64, len(item.visit.stops))
	for _, visited := range item.visit.stops {
		dogIDs = append(dogIDs, refs.dogIDs[visited.dog])
		if visited.override > 0 {
			overrides[refs.dogIDs[visited.dog]] = visited.override
		}
	}
	prices, err := appointments.ResolvePrices(ctx, queries, appointments.PriceRequest{
		ServiceID: created.ServiceID,
		StartAt:   item.start,
		Location:  refs.location,
		Currency:  refs.currency,
		DogIDs:    dogIDs,
		Overrides: overrides,
	})
	if err != nil {
		return fmt.Errorf("resolve appointment prices: %w", err)
	}

	for index, visited := range item.visit.stops {
		price := prices[refs.dogIDs[visited.dog]]
		if err = queries.CreateAppointmentDog(ctx, db.CreateAppointmentDogParams{
			AppointmentID:      created.ID,
			CustomerID:         refs.customerIDs[demoDogs[visited.dog].customer],
			DogID:              refs.dogIDs[visited.dog],
			AddressID:          refs.addressIDs[visited.address],
			StopOrder:          int32(index + firstStopOrder),
			Price:              price.Amount,
			PriceSource:        price.Source,
			Pricing:            price.Pricing,
			BillingStepMinutes: price.BillingStepMinutes,
			Currency:           refs.currency,
		}); err != nil {
			return fmt.Errorf("create appointment dog: %w", err)
		}
	}

	if _, err = queries.SetCalendarSynced(ctx, db.SetCalendarSyncedParams{ID: created.ID}); err != nil {
		return fmt.Errorf("set calendar synced: %w", err)
	}

	switch item.status {
	case db.AppointmentStatusDone:
		_, err = queries.MarkScheduledAppointmentDone(ctx, db.MarkScheduledAppointmentDoneParams{
			ID:     created.ID,
			DoneBy: uuid.NullUUID{UUID: refs.userID, Valid: true},
		})
	case db.AppointmentStatusNoShow:
		_, err = queries.MarkScheduledAppointmentNoShow(ctx, created.ID)
	case db.AppointmentStatusCancelled:
		if _, err = queries.CancelScheduledAppointment(ctx, created.ID); err == nil {
			_, err = queries.SetCalendarEventDeleted(ctx, created.ID)
		}
	case db.AppointmentStatusScheduled:
	}
	if err != nil {
		return fmt.Errorf("set appointment status: %w", err)
	}

	return nil
}
