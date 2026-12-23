package appointments

import (
	"context"
	"fmt"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/billing"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
)

const quantityFormat = "%d.%02d"

func (h *Handlers) PreviewAppointment(ctx context.Context, request api.PreviewAppointmentRequestObject) (api.PreviewAppointmentResponseObject, error) {
	body := request.Body
	if body.EndAt != nil && !body.EndAt.After(body.StartAt) {
		return nil, fmt.Errorf("end is not after start: %w", apperr.With(apperr.ReasonInvalid, apperr.ErrInvalid))
	}
	seenDogs := make(map[uuid.UUID]struct{}, len(body.Dogs))
	dogIDs := make([]uuid.UUID, 0, len(body.Dogs))
	overrides := make(map[uuid.UUID]int64, len(body.Dogs))
	for _, input := range body.Dogs {
		if err := h.validateDog(seenDogs, input.DogId, input.PriceOverride, input.Discount); err != nil {
			return nil, fmt.Errorf("preview appointment: %w", err)
		}
		dogIDs = append(dogIDs, input.DogId)
		if input.PriceOverride != nil {
			overrides[input.DogId] = input.PriceOverride.AmountMinor
		}
	}

	tx, err := h.pool.BeginTx(ctx, pgx.TxOptions{IsoLevel: pgx.RepeatableRead, AccessMode: pgx.ReadOnly})
	if err != nil {
		return nil, fmt.Errorf("begin transaction: %w", err)
	}
	defer func() { _ = tx.Rollback(ctx) }()
	queries := db.New(tx)

	saved, err := savedDogs(ctx, queries, body.AppointmentId, body.ServiceId)
	if err != nil {
		return nil, err
	}
	if err = requireDogs(ctx, queries, dogIDs); err != nil {
		return nil, err
	}

	applied, err := ResolvePrices(ctx, queries, h.priceRequest(body.ServiceId, body.StartAt, dogIDs, overrides, saved))
	if err != nil {
		return nil, fmt.Errorf("resolve applied prices: %w", err)
	}
	withoutOverride, err := ResolvePrices(ctx, queries, h.priceRequest(body.ServiceId, body.StartAt, dogIDs, nil, saved))
	if err != nil {
		return nil, fmt.Errorf("resolve prices without override: %w", err)
	}

	items := make([]api.AppointmentPreviewDog, 0, len(body.Dogs))
	for _, input := range body.Dogs {
		items = append(items, h.toPreviewDog(input, applied[input.DogId], withoutOverride[input.DogId], body.StartAt, body.EndAt))
	}

	return api.PreviewAppointment200JSONResponse{Dogs: items}, nil
}

func savedDogs(ctx context.Context, queries *db.Queries, appointmentID *uuid.UUID, serviceID uuid.UUID) (map[uuid.UUID]db.AppointmentDog, error) {
	if appointmentID == nil {
		return nil, nil
	}
	appointment, err := queries.GetAppointment(ctx, *appointmentID)
	if err != nil {
		return nil, fmt.Errorf("get appointment: %w", apperr.FromDB(err))
	}
	rows, err := queries.ListAppointmentDogs(ctx, []uuid.UUID{appointment.ID})
	if err != nil {
		return nil, fmt.Errorf("list appointment dogs: %w", apperr.FromDB(err))
	}

	return keptDogs(rows, appointment.ServiceID, serviceID), nil
}

func requireDogs(ctx context.Context, queries *db.Queries, dogIDs []uuid.UUID) error {
	found, err := queries.CountDogsByID(ctx, dogIDs)
	if err != nil {
		return fmt.Errorf("count dogs: %w", apperr.FromDB(err))
	}
	if found != int64(len(dogIDs)) {
		return fmt.Errorf("dog not found: %w", apperr.With(apperr.ReasonNotFound, apperr.ErrNotFound))
	}

	return nil
}

func (h *Handlers) toPreviewDog(input api.AppointmentPreviewDogInput, price, replaced Price, startAt time.Time, endAt *time.Time) api.AppointmentPreviewDog {
	item := api.AppointmentPreviewDog{
		DogId:           input.DogId,
		Applied:         h.toAppliedPrice(price),
		WithoutOverride: h.toAppliedPrice(replaced),
	}
	if endAt == nil {
		return item
	}

	line := billing.BilledLine(price.Pricing, startAt, *endAt, price.BillingStepMinutes, price.Amount, h.location)
	item.Billing = &api.AppointmentPreviewBilling{
		Qty:   fmt.Sprintf(quantityFormat, line.QtyHundredths/billing.Hundredths, line.QtyHundredths%billing.Hundredths),
		Gross: api.Money{AmountMinor: line.Gross, Currency: h.currency},
	}
	var discount int64
	if input.Discount != nil {
		discount = input.Discount.AmountMinor
	}
	if discount <= line.Gross {
		item.Billing.Total = &api.Money{AmountMinor: line.Gross - discount, Currency: h.currency}
	}

	return item
}

func (h *Handlers) toAppliedPrice(price Price) api.AppliedPrice {
	return api.AppliedPrice{
		Price:       api.Money{AmountMinor: price.Amount, Currency: h.currency},
		PriceSource: api.PriceSource(price.Source),
		Pricing:     api.ServicePricing(price.Pricing),
	}
}
