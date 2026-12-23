package appointments

import (
	"context"
	"fmt"
	"time"

	"github.com/google/uuid"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
)

type Price struct {
	Amount             int64
	Source             db.PriceSource
	Pricing            db.ServicePricing
	BillingStepMinutes int32
}

type PriceRequest struct {
	ServiceID uuid.UUID
	StartAt   time.Time
	Location  *time.Location
	Currency  string
	DogIDs    []uuid.UUID
	Overrides map[uuid.UUID]int64
	Saved     map[uuid.UUID]db.AppointmentDog
}

func ResolvePrices(ctx context.Context, queries *db.Queries, request PriceRequest) (map[uuid.UUID]Price, error) {
	prices := make(map[uuid.UUID]Price, len(request.DogIDs))
	pending := make([]uuid.UUID, 0, len(request.DogIDs))
	added := make([]uuid.UUID, 0, len(request.DogIDs))
	for _, dogID := range request.DogIDs {
		saved, onAppointment := request.Saved[dogID]
		override, overridden := request.Overrides[dogID]
		switch {
		case overridden:
			prices[dogID] = Price{Amount: override, Source: db.PriceSourceOverride, Pricing: saved.Pricing, BillingStepMinutes: saved.BillingStepMinutes}
			if !onAppointment {
				added = append(added, dogID)
			}
		case onAppointment && saved.PriceSource != db.PriceSourceOverride:
			if saved.Currency != request.Currency {
				return nil, fmt.Errorf("saved price currency: %w", apperr.With(apperr.ReasonCurrencyMismatch, apperr.ErrInvalid))
			}
			prices[dogID] = Price{Amount: saved.Price, Source: saved.PriceSource, Pricing: saved.Pricing, BillingStepMinutes: saved.BillingStepMinutes}
		default:
			pending = append(pending, dogID)
		}
	}
	if len(pending) == 0 && len(added) == 0 {
		return prices, nil
	}

	service, err := queries.GetService(ctx, request.ServiceID)
	if err != nil {
		return nil, fmt.Errorf("get service: %w", apperr.FromDB(err))
	}
	for _, dogID := range added {
		price := prices[dogID]
		price.Pricing = service.Pricing
		price.BillingStepMinutes = service.BillingStepMinutes
		prices[dogID] = price
	}
	if len(pending) == 0 {
		return prices, nil
	}

	listed, err := queries.ListDogPricesOn(ctx, db.ListDogPricesOnParams{
		DogIds:    pending,
		ServiceID: request.ServiceID,
		OnDate:    db.LocalDate(request.StartAt, request.Location),
	})
	if err != nil {
		return nil, fmt.Errorf("list dog prices on the service date: %w", apperr.FromDB(err))
	}
	for _, price := range listed {
		if price.Currency != request.Currency {
			return nil, fmt.Errorf("dog price currency: %w", apperr.With(apperr.ReasonCurrencyMismatch, apperr.ErrInvalid))
		}
		prices[price.DogID] = Price{Amount: price.Amount, Source: db.PriceSourceList, Pricing: service.Pricing, BillingStepMinutes: service.BillingStepMinutes}
	}
	if len(listed) == len(pending) {
		return prices, nil
	}

	if service.Currency != request.Currency {
		return nil, fmt.Errorf("default price currency: %w", apperr.With(apperr.ReasonCurrencyMismatch, apperr.ErrInvalid))
	}
	for _, dogID := range pending {
		if _, ok := prices[dogID]; !ok {
			prices[dogID] = Price{Amount: service.DefaultPrice, Source: db.PriceSourceDefault, Pricing: service.Pricing, BillingStepMinutes: service.BillingStepMinutes}
		}
	}

	return prices, nil
}
