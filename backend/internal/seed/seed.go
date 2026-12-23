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

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/identity"
)

const firstStopOrder = 1

var ErrNotEmpty = errors.New("database already holds customers")

type Params struct {
	User     config.LocalUser
	Currency string
	Location *time.Location
	Now      time.Time
}

type booking struct {
	day    time.Time
	status db.AppointmentStatus
	visit  visit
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
	existing, err := queries.CountCustomers(ctx, pgtype.Text{})
	if err != nil {
		return fmt.Errorf("count customers: %w", err)
	}
	if existing > 0 {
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

	customerIDs := make([]uuid.UUID, 0, len(demoCustomers))
	for _, item := range demoCustomers {
		created, createErr := queries.CreateCustomer(ctx, db.CreateCustomerParams{
			Name:  item.name,
			Phone: db.TextFromPtr(&item.phone),
			Email: db.TextFromPtr(&item.email),
		})
		if createErr != nil {
			return fmt.Errorf("create customer: %w", createErr)
		}
		customerIDs = append(customerIDs, created.ID)
	}

	addressIDs := make([]uuid.UUID, 0, len(demoAddresses))
	for _, item := range demoAddresses {
		created, createErr := queries.CreateCustomerAddress(ctx, db.CreateCustomerAddressParams{
			CustomerID: customerIDs[item.customer],
			Label:      item.label,
			Street:     item.street,
			City:       demoCity,
			Zip:        demoZip,
			IsDefault:  item.isDefault,
		})
		if createErr != nil {
			return fmt.Errorf("create customer address: %w", createErr)
		}
		addressIDs = append(addressIDs, created.ID)
	}

	dogIDs := make([]uuid.UUID, 0, len(demoDogs))
	for _, item := range demoDogs {
		created, createErr := queries.CreateDog(ctx, db.CreateDogParams{
			CustomerID: customerIDs[item.customer],
			Name:       item.name,
			Breed:      db.TextFromPtr(&item.breed),
		})
		if createErr != nil {
			return fmt.Errorf("create dog: %w", createErr)
		}
		dogIDs = append(dogIDs, created.ID)
	}

	serviceIDs := make([]uuid.UUID, 0, len(demoServices))
	for _, item := range demoServices {
		created, createErr := queries.CreateService(ctx, db.CreateServiceParams{
			Name:               item.name,
			Pricing:            item.pricing,
			BillingStepMinutes: item.stepMinutes,
		})
		if createErr != nil {
			return fmt.Errorf("create service: %w", createErr)
		}
		serviceIDs = append(serviceIDs, created.ID)
	}

	now := params.Now.In(params.Location)
	today := time.Date(now.Year(), now.Month(), now.Day(), 0, 0, 0, 0, params.Location)
	monthStart := time.Date(now.Year(), now.Month(), 1, 0, 0, 0, 0, params.Location)
	lastMonthStart := monthStart.AddDate(0, -1, 0)

	validFrom := time.Date(now.Year(), now.Month()-2, 1, 0, 0, 0, 0, time.UTC)
	for _, item := range demoPrices {
		if _, err = queries.CreateDogPrice(ctx, db.CreateDogPriceParams{
			DogID:     dogIDs[item.dog],
			ServiceID: serviceIDs[item.service],
			Amount:    item.cents,
			Currency:  params.Currency,
			ValidFrom: pgtype.Date{Time: validFrom, Valid: true},
		}); err != nil {
			return fmt.Errorf("create dog price: %w", err)
		}
	}

	bookings := []booking{
		{day: lastMonthStart.AddDate(0, 0, noShowDayOfLastMonth), status: db.AppointmentStatusNoShow, visit: noShowVisit},
		{day: lastMonthStart.AddDate(0, 0, cancelledDayOfLastMonth), status: db.AppointmentStatusCancelled, visit: cancelledVisit},
		{day: today.AddDate(0, 0, -overdueDaysAgo), status: db.AppointmentStatusScheduled, visit: overdueVisit},
	}
	lastMonthDays := monthStart.AddDate(0, 0, -1).Day()
	pastDays := lastMonthDays + now.Day() - 1
	for index, item := range doneVisits {
		offset := index * (pastDays - 1) / (len(doneVisits) - 1)
		bookings = append(bookings, booking{day: lastMonthStart.AddDate(0, 0, offset), status: db.AppointmentStatusDone, visit: item})
	}
	for _, item := range upcomingVisits {
		bookings = append(bookings, booking{day: today.AddDate(0, 0, item.daysAhead), status: db.AppointmentStatusScheduled, visit: item.visit})
	}

	for _, item := range bookings {
		start := time.Date(item.day.Year(), item.day.Month(), item.day.Day(), item.visit.hour, 0, 0, 0, params.Location)
		created, createErr := queries.CreateAppointment(ctx, db.CreateAppointmentParams{
			StartAt:   pgtype.Timestamptz{Time: start, Valid: true},
			EndAt:     pgtype.Timestamptz{Time: start.Add(item.visit.length), Valid: true},
			ServiceID: serviceIDs[item.visit.service],
			UserID:    userID,
		})
		if createErr != nil {
			return fmt.Errorf("create appointment: %w", createErr)
		}

		for index, visited := range item.visit.stops {
			if err = queries.CreateAppointmentDog(ctx, db.CreateAppointmentDogParams{
				AppointmentID: created.ID,
				CustomerID:    customerIDs[demoDogs[visited.dog].customer],
				DogID:         dogIDs[visited.dog],
				AddressID:     addressIDs[visited.address],
				StopOrder:     int32(index + firstStopOrder),
				PriceOverride: pgtype.Int8{Int64: visited.override, Valid: visited.override > 0},
				Currency:      params.Currency,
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
				DoneBy: uuid.NullUUID{UUID: userID, Valid: true},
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
	}

	if err = tx.Commit(ctx); err != nil {
		return fmt.Errorf("commit transaction: %w", err)
	}
	slog.LogAttrs(ctx, slog.LevelInfo, "demo data inserted",
		slog.Int("customers", len(customerIDs)),
		slog.Int("dogs", len(dogIDs)),
		slog.Int("appointments", len(bookings)),
	)

	return nil
}
