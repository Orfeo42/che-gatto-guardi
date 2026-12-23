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
	Amount int64
	Source db.PriceSource
}

type PriceRequest struct {
	ServiceID uuid.UUID
	StartAt   time.Time
	Location  *time.Location
	Currency  string
	DogIDs    []uuid.UUID
	Fixed     map[uuid.UUID]Price
}

func ResolvePrices(ctx context.Context, queries *db.Queries, request PriceRequest) (map[uuid.UUID]Price, error) {
	prices := make(map[uuid.UUID]Price, len(request.DogIDs))
	pending := make([]uuid.UUID, 0, len(request.DogIDs))
	for _, dogID := range request.DogIDs {
		if fixed, ok := request.Fixed[dogID]; ok {
			prices[dogID] = fixed

			continue
		}
		pending = append(pending, dogID)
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
		prices[price.DogID] = Price{Amount: price.Amount, Source: db.PriceSourceList}
	}
	if len(listed) == len(pending) {
		return prices, nil
	}

	service, err := queries.GetService(ctx, request.ServiceID)
	if err != nil {
		return nil, fmt.Errorf("get service: %w", apperr.FromDB(err))
	}
	if service.Currency != request.Currency {
		return nil, fmt.Errorf("default price currency: %w", apperr.With(apperr.ReasonCurrencyMismatch, apperr.ErrInvalid))
	}
	for _, dogID := range pending {
		if _, ok := prices[dogID]; !ok {
			prices[dogID] = Price{Amount: service.DefaultPrice, Source: db.PriceSourceDefault}
		}
	}

	return prices, nil
}
