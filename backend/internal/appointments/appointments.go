package appointments

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgtype"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/calendar"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/customers"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/identity"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/users"
)

const (
	serviceForeignKey = "appointments_service_id_fkey"
	userForeignKey    = "appointments_user_id_fkey"
	locationSeparator = "; "
)

type Handlers struct {
	pool     *pgxpool.Pool
	queries  *db.Queries
	sync     calendar.Sync
	currency string
	location *time.Location
}

func NewHandlers(pool *pgxpool.Pool, sync calendar.Sync, currency string, location *time.Location) *Handlers {
	return &Handlers{pool: pool, queries: db.New(pool), sync: sync, currency: currency, location: location}
}

func (h *Handlers) ListAppointments(ctx context.Context, request api.ListAppointmentsRequestObject) (api.ListAppointmentsResponseObject, error) {
	params := request.Params
	var status db.NullAppointmentStatus
	if params.Status != nil {
		status = db.NullAppointmentStatus{AppointmentStatus: db.AppointmentStatus(*params.Status), Valid: true}
	}
	fromAt := db.TimestamptzFromPtr(params.From)
	toAt := db.TimestamptzFromPtr(params.To)
	userID := db.NullUUIDFromPtr(params.UserId)
	customerID := db.NullUUIDFromPtr(params.CustomerId)

	rows, err := h.queries.ListAppointments(ctx, db.ListAppointmentsParams{
		FromAt:     fromAt,
		ToAt:       toAt,
		UserID:     userID,
		Status:     status,
		CustomerID: customerID,
		PageOffset: int32(*params.Offset),
		PageLimit:  int32(*params.Limit),
	})
	if err != nil {
		return nil, fmt.Errorf("list appointments: %w", apperr.FromDB(err))
	}

	total, err := h.queries.CountAppointments(ctx, db.CountAppointmentsParams{
		FromAt:     fromAt,
		ToAt:       toAt,
		UserID:     userID,
		Status:     status,
		CustomerID: customerID,
	})
	if err != nil {
		return nil, fmt.Errorf("count appointments: %w", apperr.FromDB(err))
	}

	ids := make([]uuid.UUID, 0, len(rows))
	for _, row := range rows {
		ids = append(ids, row.ID)
	}
	dogRows, err := h.queries.ListAppointmentDogs(ctx, ids)
	if err != nil {
		return nil, fmt.Errorf("list appointment dogs: %w", apperr.FromDB(err))
	}
	dogsByAppointment := make(map[uuid.UUID][]db.ListAppointmentDogsRow, len(rows))
	for _, dogRow := range dogRows {
		id := dogRow.AppointmentDog.AppointmentID
		dogsByAppointment[id] = append(dogsByAppointment[id], dogRow)
	}

	items := make([]api.Appointment, 0, len(rows))
	for _, row := range rows {
		items = append(items, toAppointment(row, dogsByAppointment[row.ID]))
	}

	return api.ListAppointments200JSONResponse(api.AppointmentList{Items: items, Total: int(total)}), nil
}

func (h *Handlers) CreateAppointment(ctx context.Context, request api.CreateAppointmentRequestObject) (api.CreateAppointmentResponseObject, error) {
	body := request.Body
	if err := h.validateDogs(body.Dogs); err != nil {
		return nil, fmt.Errorf("create appointment: %w", err)
	}

	tx, err := h.pool.Begin(ctx)
	if err != nil {
		return nil, fmt.Errorf("begin transaction: %w", err)
	}
	defer func() { _ = tx.Rollback(ctx) }()

	row, err := db.New(tx).CreateAppointment(ctx, db.CreateAppointmentParams{
		StartAt:   pgtype.Timestamptz{Time: body.StartAt, Valid: true},
		EndAt:     pgtype.Timestamptz{Time: body.EndAt, Valid: true},
		ServiceID: body.ServiceId,
		UserID:    body.UserId,
	})
	if err != nil {
		return nil, fmt.Errorf("create appointment: %w", mapWriteError(err))
	}

	if err = h.insertDogs(ctx, tx, row, body.Dogs, nil); err != nil {
		return nil, err
	}

	dogs, title, err := h.eventInputs(ctx, db.New(tx), row)
	if err != nil {
		return nil, err
	}

	if err = tx.Commit(ctx); err != nil {
		return nil, fmt.Errorf("commit transaction: %w", err)
	}

	return api.CreateAppointment201JSONResponse(h.upsertEvent(ctx, row, dogs, title)), nil
}

func (h *Handlers) GetAppointment(ctx context.Context, request api.GetAppointmentRequestObject) (api.GetAppointmentResponseObject, error) {
	row, err := h.queries.GetAppointment(ctx, request.AppointmentId)
	if err != nil {
		return nil, fmt.Errorf("get appointment: %w", apperr.FromDB(err))
	}

	dogs, err := h.queries.ListAppointmentDogs(ctx, []uuid.UUID{row.ID})
	if err != nil {
		return nil, fmt.Errorf("list appointment dogs: %w", apperr.FromDB(err))
	}

	return api.GetAppointment200JSONResponse(toAppointment(row, dogs)), nil
}

func (h *Handlers) UpdateAppointment(ctx context.Context, request api.UpdateAppointmentRequestObject) (api.UpdateAppointmentResponseObject, error) {
	body := request.Body
	if err := h.validateDogs(body.Dogs); err != nil {
		return nil, fmt.Errorf("update appointment: %w", err)
	}

	tx, err := h.pool.Begin(ctx)
	if err != nil {
		return nil, fmt.Errorf("begin transaction: %w", err)
	}
	defer func() { _ = tx.Rollback(ctx) }()
	queries := db.New(tx)

	locked, err := queries.LockAppointment(ctx, request.AppointmentId)
	if err != nil {
		return nil, fmt.Errorf("lock appointment: %w", apperr.FromDB(err))
	}
	saved, err := queries.ListAppointmentDogs(ctx, []uuid.UUID{locked.ID})
	if err != nil {
		return nil, fmt.Errorf("list appointment dogs: %w", apperr.FromDB(err))
	}
	kept := keptDogs(saved, locked.ServiceID, body.ServiceId)

	endAt := pgtype.Timestamptz{Time: body.EndAt, Valid: true}
	if err = queries.ResetMovedNotifications(ctx, db.ResetMovedNotificationsParams{AppointmentID: locked.ID, EndAt: endAt, UserID: body.UserId}); err != nil {
		return nil, fmt.Errorf("reset notifications: %w", apperr.FromDB(err))
	}
	row, err := queries.UpdateScheduledAppointment(ctx, db.UpdateScheduledAppointmentParams{
		ID:        request.AppointmentId,
		StartAt:   pgtype.Timestamptz{Time: body.StartAt, Valid: true},
		EndAt:     endAt,
		ServiceID: body.ServiceId,
		UserID:    body.UserId,
	})
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, h.missingOrConflict(ctx, request.AppointmentId, apperr.ReasonAppointmentNotScheduled)
	}
	if err != nil {
		return nil, fmt.Errorf("update appointment: %w", mapWriteError(err))
	}

	if err = queries.DeleteAppointmentDogs(ctx, row.ID); err != nil {
		return nil, fmt.Errorf("delete appointment dogs: %w", apperr.FromDB(err))
	}
	if err = h.insertDogs(ctx, tx, row, body.Dogs, kept); err != nil {
		return nil, err
	}

	dogs, title, err := h.eventInputs(ctx, queries, row)
	if err != nil {
		return nil, err
	}

	if err = tx.Commit(ctx); err != nil {
		return nil, fmt.Errorf("commit transaction: %w", err)
	}

	return api.UpdateAppointment200JSONResponse(h.upsertEvent(ctx, row, dogs, title)), nil
}

func (h *Handlers) CancelAppointment(ctx context.Context, request api.CancelAppointmentRequestObject) (api.CancelAppointmentResponseObject, error) {
	tx, err := h.pool.Begin(ctx)
	if err != nil {
		return nil, fmt.Errorf("begin transaction: %w", err)
	}
	defer func() { _ = tx.Rollback(ctx) }()
	queries := db.New(tx)

	row, err := queries.CancelScheduledAppointment(ctx, request.AppointmentId)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, h.missingOrConflict(ctx, request.AppointmentId, apperr.ReasonAppointmentNotScheduled)
	}
	if err != nil {
		return nil, fmt.Errorf("cancel appointment: %w", apperr.FromDB(err))
	}

	dogs, err := queries.ListAppointmentDogs(ctx, []uuid.UUID{row.ID})
	if err != nil {
		return nil, fmt.Errorf("list appointment dogs: %w", apperr.FromDB(err))
	}

	if err = tx.Commit(ctx); err != nil {
		return nil, fmt.Errorf("commit transaction: %w", err)
	}

	return api.CancelAppointment200JSONResponse(h.deleteEvent(ctx, row, dogs)), nil
}

func (h *Handlers) MarkAppointmentDone(ctx context.Context, request api.MarkAppointmentDoneRequestObject) (api.MarkAppointmentDoneResponseObject, error) {
	userID, ok := identity.UserID(ctx)
	if !ok {
		return nil, users.ErrNoIdentity
	}

	tx, err := h.pool.Begin(ctx)
	if err != nil {
		return nil, fmt.Errorf("begin transaction: %w", err)
	}
	defer func() { _ = tx.Rollback(ctx) }()
	queries := db.New(tx)

	row, err := queries.MarkScheduledAppointmentDone(ctx, db.MarkScheduledAppointmentDoneParams{
		ID:     request.AppointmentId,
		DoneBy: uuid.NullUUID{UUID: userID, Valid: true},
	})
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, h.missingOrConflict(ctx, request.AppointmentId, apperr.ReasonAppointmentNotStarted)
	}
	if err != nil {
		return nil, fmt.Errorf("mark appointment done: %w", apperr.FromDB(err))
	}

	dogs, err := queries.ListAppointmentDogs(ctx, []uuid.UUID{row.ID})
	if err != nil {
		return nil, fmt.Errorf("list appointment dogs: %w", apperr.FromDB(err))
	}

	if err = tx.Commit(ctx); err != nil {
		return nil, fmt.Errorf("commit transaction: %w", err)
	}

	return api.MarkAppointmentDone200JSONResponse(toAppointment(row, dogs)), nil
}

func (h *Handlers) MarkAppointmentNoShow(ctx context.Context, request api.MarkAppointmentNoShowRequestObject) (api.MarkAppointmentNoShowResponseObject, error) {
	tx, err := h.pool.Begin(ctx)
	if err != nil {
		return nil, fmt.Errorf("begin transaction: %w", err)
	}
	defer func() { _ = tx.Rollback(ctx) }()
	queries := db.New(tx)

	row, err := queries.MarkScheduledAppointmentNoShow(ctx, request.AppointmentId)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, h.missingOrConflict(ctx, request.AppointmentId, apperr.ReasonAppointmentNotStarted)
	}
	if err != nil {
		return nil, fmt.Errorf("mark appointment no-show: %w", apperr.FromDB(err))
	}

	dogs, err := queries.ListAppointmentDogs(ctx, []uuid.UUID{row.ID})
	if err != nil {
		return nil, fmt.Errorf("list appointment dogs: %w", apperr.FromDB(err))
	}

	if err = tx.Commit(ctx); err != nil {
		return nil, fmt.Errorf("commit transaction: %w", err)
	}

	return api.MarkAppointmentNoShow200JSONResponse(toAppointment(row, dogs)), nil
}

func (h *Handlers) ReopenAppointment(ctx context.Context, request api.ReopenAppointmentRequestObject) (api.ReopenAppointmentResponseObject, error) {
	tx, err := h.pool.Begin(ctx)
	if err != nil {
		return nil, fmt.Errorf("begin transaction: %w", err)
	}
	defer func() { _ = tx.Rollback(ctx) }()
	queries := db.New(tx)

	locked, err := queries.LockAppointment(ctx, request.AppointmentId)
	if err != nil {
		return nil, fmt.Errorf("lock appointment: %w", apperr.FromDB(err))
	}

	row, err := queries.ReopenAppointment(ctx, request.AppointmentId)
	if errors.Is(err, pgx.ErrNoRows) {
		if locked.Status == db.AppointmentStatusScheduled {
			return nil, fmt.Errorf("appointment is already scheduled: %w", apperr.With(apperr.ReasonAppointmentAlreadyScheduled, apperr.ErrConflict))
		}

		return nil, fmt.Errorf("appointment is invoiced: %w", apperr.With(apperr.ReasonAppointmentInvoiced, apperr.ErrConflict))
	}
	if err != nil {
		return nil, fmt.Errorf("reopen appointment: %w", apperr.FromDB(err))
	}
	if err = queries.ResetNotifications(ctx, row.ID); err != nil {
		return nil, fmt.Errorf("reset notifications: %w", apperr.FromDB(err))
	}

	dogs, title, err := h.eventInputs(ctx, queries, row)
	if err != nil {
		return nil, err
	}

	if err = tx.Commit(ctx); err != nil {
		return nil, fmt.Errorf("commit transaction: %w", err)
	}

	return api.ReopenAppointment200JSONResponse(h.upsertEvent(ctx, row, dogs, title)), nil
}

func (h *Handlers) missingOrConflict(ctx context.Context, id uuid.UUID, scheduledReason apperr.Reason) error {
	current, err := h.queries.GetAppointment(ctx, id)
	if err != nil {
		return fmt.Errorf("get appointment: %w", apperr.FromDB(err))
	}
	if current.Status != db.AppointmentStatusScheduled {
		return fmt.Errorf("appointment is not scheduled: %w", apperr.With(apperr.ReasonAppointmentNotScheduled, apperr.ErrConflict))
	}

	return fmt.Errorf("appointment state does not allow the change: %w", apperr.With(scheduledReason, apperr.ErrConflict))
}

func (h *Handlers) validateDogs(inputs []api.AppointmentDogInput) error {
	seenDogs := make(map[uuid.UUID]struct{}, len(inputs))
	seenStops := make(map[int]struct{}, len(inputs))
	for _, input := range inputs {
		if err := h.validateDog(seenDogs, input.DogId, input.PriceOverride, input.Discount); err != nil {
			return err
		}
		if _, seen := seenStops[input.StopOrder]; seen {
			return fmt.Errorf("duplicate stop order: %w", apperr.With(apperr.ReasonDuplicateStopOrder, apperr.ErrInvalid))
		}
		seenStops[input.StopOrder] = struct{}{}
		if input.AddressId != nil && input.NewAddress != nil {
			return fmt.Errorf("address id and new address together: %w", apperr.With(apperr.ReasonAddressAmbiguous, apperr.ErrInvalid))
		}
	}

	return nil
}

func (h *Handlers) validateDog(seen map[uuid.UUID]struct{}, dogID uuid.UUID, priceOverride, discount *api.Money) error {
	if _, ok := seen[dogID]; ok {
		return fmt.Errorf("duplicate dog: %w", apperr.With(apperr.ReasonDuplicateDog, apperr.ErrInvalid))
	}
	seen[dogID] = struct{}{}
	if priceOverride != nil && priceOverride.Currency != h.currency {
		return fmt.Errorf("price override currency: %w", apperr.With(apperr.ReasonCurrencyMismatch, apperr.ErrInvalid))
	}
	if discount != nil && discount.Currency != h.currency {
		return fmt.Errorf("discount currency: %w", apperr.With(apperr.ReasonCurrencyMismatch, apperr.ErrInvalid))
	}

	return nil
}

func keptDogs(saved []db.ListAppointmentDogsRow, savedServiceID, serviceID uuid.UUID) map[uuid.UUID]db.AppointmentDog {
	kept := make(map[uuid.UUID]db.AppointmentDog, len(saved))
	if savedServiceID == serviceID {
		for _, dog := range saved {
			kept[dog.AppointmentDog.DogID] = dog.AppointmentDog
		}
	}

	return kept
}

func (h *Handlers) priceRequest(serviceID uuid.UUID, startAt time.Time, dogIDs []uuid.UUID, overrides map[uuid.UUID]int64, saved map[uuid.UUID]db.AppointmentDog) PriceRequest {
	return PriceRequest{
		ServiceID: serviceID,
		StartAt:   startAt,
		Location:  h.location,
		Currency:  h.currency,
		DogIDs:    dogIDs,
		Overrides: overrides,
		Saved:     saved,
	}
}

func (h *Handlers) insertDogs(ctx context.Context, tx pgx.Tx, appointment db.Appointment, inputs []api.AppointmentDogInput, saved map[uuid.UUID]db.AppointmentDog) error {
	queries := db.New(tx)
	dogIDs := make([]uuid.UUID, 0, len(inputs))
	overrides := make(map[uuid.UUID]int64, len(inputs))
	for _, input := range inputs {
		dogIDs = append(dogIDs, input.DogId)
		if input.PriceOverride != nil {
			overrides[input.DogId] = input.PriceOverride.AmountMinor
		}
	}
	prices, err := ResolvePrices(ctx, queries, h.priceRequest(appointment.ServiceID, appointment.StartAt.Time, dogIDs, overrides, saved))
	if err != nil {
		return err
	}

	for _, input := range inputs {
		dog, err := queries.GetDog(ctx, input.DogId)
		if err != nil {
			return fmt.Errorf("get dog: %w", apperr.FromDB(err))
		}

		var address db.CustomerAddress
		switch {
		case input.AddressId != nil:
			address, err = queries.GetCustomerAddress(ctx, db.GetCustomerAddressParams{ID: *input.AddressId, CustomerID: dog.CustomerID})
			if errors.Is(err, pgx.ErrNoRows) {
				return fmt.Errorf("address of another customer: %w", apperr.With(apperr.ReasonAddressNotOfCustomer, apperr.ErrInvalid))
			}
			if err != nil {
				return fmt.Errorf("get customer address: %w", apperr.FromDB(err))
			}
		case input.NewAddress != nil:
			address, err = customers.AddAddress(ctx, tx, dog.CustomerID, *input.NewAddress, false)
			if err != nil {
				return fmt.Errorf("add customer address: %w", err)
			}
		default:
			address, err = queries.GetDefaultCustomerAddress(ctx, dog.CustomerID)
			if errors.Is(err, pgx.ErrNoRows) {
				return fmt.Errorf("customer without default address: %w", apperr.With(apperr.ReasonNoDefaultAddress, apperr.ErrInvalid))
			}
			if err != nil {
				return fmt.Errorf("get default customer address: %w", apperr.FromDB(err))
			}
		}

		var discount int64
		if input.Discount != nil {
			discount = input.Discount.AmountMinor
		}

		price := prices[input.DogId]
		if err = queries.CreateAppointmentDog(ctx, db.CreateAppointmentDogParams{
			AppointmentID:      appointment.ID,
			CustomerID:         dog.CustomerID,
			DogID:              dog.ID,
			AddressID:          address.ID,
			StopOrder:          int32(input.StopOrder),
			Price:              price.Amount,
			PriceSource:        price.Source,
			Pricing:            price.Pricing,
			BillingStepMinutes: price.BillingStepMinutes,
			Discount:           discount,
			Currency:           h.currency,
		}); err != nil {
			return fmt.Errorf("create appointment dog: %w", apperr.FromDB(err))
		}
	}

	return nil
}

func mapWriteError(err error) error {
	var pgErr *pgconn.PgError
	if errors.As(err, &pgErr) && (pgErr.ConstraintName == serviceForeignKey || pgErr.ConstraintName == userForeignKey) {
		return apperr.With(apperr.ReasonNotFound, errors.Join(apperr.ErrNotFound, err))
	}

	return apperr.FromDB(err)
}

func (h *Handlers) eventInputs(ctx context.Context, queries *db.Queries, row db.Appointment) ([]db.ListAppointmentDogsRow, string, error) {
	dogs, err := queries.ListAppointmentDogs(ctx, []uuid.UUID{row.ID})
	if err != nil {
		return nil, "", fmt.Errorf("list appointment dogs: %w", apperr.FromDB(err))
	}
	title, err := queries.GetServiceName(ctx, row.ServiceID)
	if err != nil {
		return nil, "", fmt.Errorf("get service name: %w", apperr.FromDB(err))
	}

	return dogs, title, nil
}

func (h *Handlers) upsertEvent(ctx context.Context, row db.Appointment, dogs []db.ListAppointmentDogsRow, title string) api.Appointment {
	addresses := make([]string, 0, len(dogs))
	for _, dog := range dogs {
		addresses = append(addresses, formatAddress(dog.CustomerAddress))
	}

	var stored db.Appointment
	var err error
	eventID, syncErr := h.sync.Upsert(ctx, calendar.Event{
		AppointmentID: row.ID,
		EventID:       row.CalendarEventID.String,
		StartAt:       row.StartAt.Time,
		EndAt:         row.EndAt.Time,
		Title:         title,
		Location:      strings.Join(addresses, locationSeparator),
	})
	if syncErr != nil {
		slog.WarnContext(ctx, "calendar upsert failed", slog.String("appointment_id", row.ID.String()), slog.Any("error", syncErr))
		stored, err = h.queries.SetCalendarError(ctx, row.ID)
	} else {
		stored, err = h.queries.SetCalendarSynced(ctx, db.SetCalendarSyncedParams{
			ID:              row.ID,
			CalendarEventID: pgtype.Text{String: eventID, Valid: eventID != ""},
		})
	}
	if err != nil {
		slog.WarnContext(ctx, "set calendar sync status failed", slog.String("appointment_id", row.ID.String()), slog.Any("error", err))

		return toAppointment(row, dogs)
	}

	return toAppointment(stored, dogs)
}

func (h *Handlers) deleteEvent(ctx context.Context, row db.Appointment, dogs []db.ListAppointmentDogsRow) api.Appointment {
	var stored db.Appointment
	var err error
	if row.CalendarEventID.Valid {
		if syncErr := h.sync.Delete(ctx, row.CalendarEventID.String); syncErr != nil {
			slog.WarnContext(ctx, "calendar delete failed", slog.String("appointment_id", row.ID.String()), slog.Any("error", syncErr))
			stored, err = h.queries.SetCalendarError(ctx, row.ID)
		} else {
			stored, err = h.queries.SetCalendarEventDeleted(ctx, row.ID)
		}
	} else {
		stored, err = h.queries.SetCalendarEventDeleted(ctx, row.ID)
	}
	if err != nil {
		slog.WarnContext(ctx, "set calendar sync status failed", slog.String("appointment_id", row.ID.String()), slog.Any("error", err))

		return toAppointment(row, dogs)
	}

	return toAppointment(stored, dogs)
}

func toAppointment(row db.Appointment, dogs []db.ListAppointmentDogsRow) api.Appointment {
	items := make([]api.AppointmentDog, 0, len(dogs))
	addresses := make([]string, 0, len(dogs))
	for _, dog := range dogs {
		item := api.AppointmentDog{
			DogId:        dog.AppointmentDog.DogID,
			DogName:      dog.DogName,
			CustomerId:   dog.AppointmentDog.CustomerID,
			CustomerName: dog.CustomerName,
			Address:      customers.ToAddress(dog.CustomerAddress),
			StopOrder:    int(dog.AppointmentDog.StopOrder),
			Discount:     api.Money{AmountMinor: dog.AppointmentDog.Discount, Currency: dog.AppointmentDog.Currency},
			Price:        api.Money{AmountMinor: dog.AppointmentDog.Price, Currency: dog.AppointmentDog.Currency},
			PriceSource:  api.PriceSource(dog.AppointmentDog.PriceSource),
			Pricing:      api.ServicePricing(dog.AppointmentDog.Pricing),
		}
		items = append(items, item)
		addresses = append(addresses, formatAddress(dog.CustomerAddress))
	}

	appointment := api.Appointment{
		Id:                 row.ID,
		StartAt:            row.StartAt.Time,
		EndAt:              row.EndAt.Time,
		ServiceId:          row.ServiceID,
		UserId:             row.UserID,
		Status:             api.AppointmentStatus(row.Status),
		CalendarSyncStatus: api.CalendarSyncStatus(row.CalendarSyncStatus),
		Dogs:               items,
		RouteUrl:           routeURL(addresses),
	}
	if row.DoneAt.Valid {
		appointment.DoneAt = &row.DoneAt.Time
	}
	if row.DoneBy.Valid {
		appointment.DoneBy = &row.DoneBy.UUID
	}

	return appointment
}
