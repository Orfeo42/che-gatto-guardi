package appointments

import (
	"context"
	"fmt"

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

	var saved map[uuid.UUID]db.AppointmentDog
	if body.AppointmentId != nil {
		appointment, getErr := queries.GetAppointment(ctx, *body.AppointmentId)
		if getErr != nil {
			return nil, fmt.Errorf("get appointment: %w", apperr.FromDB(getErr))
		}
		rows, listErr := queries.ListAppointmentDogs(ctx, []uuid.UUID{appointment.ID})
		if listErr != nil {
			return nil, fmt.Errorf("list appointment dogs: %w", apperr.FromDB(listErr))
		}
		saved = keptDogs(rows, appointment.ServiceID, body.ServiceId)
	}

	found, err := queries.CountDogsByID(ctx, dogIDs)
	if err != nil {
		return nil, fmt.Errorf("count dogs: %w", apperr.FromDB(err))
	}
	if found != int64(len(dogIDs)) {
		return nil, fmt.Errorf("dog not found: %w", apperr.With(apperr.ReasonNotFound, apperr.ErrNotFound))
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
		price := applied[input.DogId]
		replaced := withoutOverride[input.DogId]
		item := api.AppointmentPreviewDog{
			DogId: input.DogId,
			Applied: api.AppliedPrice{
				Price:       api.Money{AmountMinor: price.Amount, Currency: h.currency},
				PriceSource: api.PriceSource(price.Source),
				Pricing:     api.ServicePricing(price.Pricing),
			},
			WithoutOverride: api.AppliedPrice{
				Price:       api.Money{AmountMinor: replaced.Amount, Currency: h.currency},
				PriceSource: api.PriceSource(replaced.Source),
				Pricing:     api.ServicePricing(replaced.Pricing),
			},
		}
		if body.EndAt != nil {
			quantity, gross := billing.BilledLine(price.Pricing, body.StartAt, *body.EndAt, price.BillingStepMinutes, price.Amount, h.location)
			item.Billing = &api.AppointmentPreviewBilling{
				Qty:   fmt.Sprintf(quantityFormat, quantity/billing.Hundredths, quantity%billing.Hundredths),
				Gross: api.Money{AmountMinor: gross, Currency: h.currency},
			}
			var discount int64
			if input.Discount != nil {
				discount = input.Discount.AmountMinor
			}
			if discount <= gross {
				item.Billing.Total = &api.Money{AmountMinor: gross - discount, Currency: h.currency}
			}
		}
		items = append(items, item)
	}

	return api.PreviewAppointment200JSONResponse{Dogs: items}, nil
}
