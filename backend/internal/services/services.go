package services

import (
	"context"
	"fmt"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
)

type Handlers struct {
	queries  *db.Queries
	currency string
}

func NewHandlers(pool *pgxpool.Pool, currency string) *Handlers {
	return &Handlers{queries: db.New(pool), currency: currency}
}

func (h *Handlers) ListServices(ctx context.Context, request api.ListServicesRequestObject) (api.ListServicesResponseObject, error) {
	rows, err := h.queries.ListServices(ctx, db.ListServicesParams{
		PageOffset: int32(*request.Params.Offset),
		PageLimit:  int32(*request.Params.Limit),
	})
	if err != nil {
		return nil, fmt.Errorf("list services: %w", apperr.FromDB(err))
	}

	total, err := h.queries.CountServices(ctx)
	if err != nil {
		return nil, fmt.Errorf("count services: %w", apperr.FromDB(err))
	}

	items := make([]api.Service, 0, len(rows))
	for _, row := range rows {
		items = append(items, toService(row))
	}

	return api.ListServices200JSONResponse(api.ServiceList{Items: items, Total: int(total)}), nil
}

func (h *Handlers) CreateService(ctx context.Context, request api.CreateServiceRequestObject) (api.CreateServiceResponseObject, error) {
	if request.Body.DefaultPrice.Currency != h.currency {
		return nil, fmt.Errorf("create service: %w", apperr.With(apperr.ReasonCurrencyMismatch, apperr.ErrInvalid))
	}

	created, err := h.queries.CreateService(ctx, db.CreateServiceParams{
		Name:               request.Body.Name,
		Pricing:            db.ServicePricing(request.Body.Pricing),
		BillingStepMinutes: int32(request.Body.BillingStepMinutes),
		DefaultPrice:       request.Body.DefaultPrice.AmountMinor,
		Currency:           request.Body.DefaultPrice.Currency,
	})
	if err != nil {
		return nil, fmt.Errorf("create service: %w", apperr.FromDB(err))
	}

	return api.CreateService201JSONResponse(toService(created)), nil
}

func (h *Handlers) UpdateService(ctx context.Context, request api.UpdateServiceRequestObject) (api.UpdateServiceResponseObject, error) {
	if request.Body.DefaultPrice.Currency != h.currency {
		return nil, fmt.Errorf("update service: %w", apperr.With(apperr.ReasonCurrencyMismatch, apperr.ErrInvalid))
	}

	updated, err := h.queries.UpdateService(ctx, db.UpdateServiceParams{
		ID:                 request.ServiceId,
		Name:               request.Body.Name,
		Pricing:            db.ServicePricing(request.Body.Pricing),
		BillingStepMinutes: int32(request.Body.BillingStepMinutes),
		DefaultPrice:       request.Body.DefaultPrice.AmountMinor,
		Currency:           request.Body.DefaultPrice.Currency,
	})
	if err != nil {
		return nil, fmt.Errorf("update service: %w", apperr.FromDB(err))
	}

	return api.UpdateService200JSONResponse(toService(updated)), nil
}

func (h *Handlers) DeleteService(ctx context.Context, request api.DeleteServiceRequestObject) (api.DeleteServiceResponseObject, error) {
	deleted, err := h.queries.DeleteService(ctx, request.ServiceId)
	if err != nil {
		return nil, fmt.Errorf("delete service: %w", apperr.FromDB(err))
	}
	if deleted == 0 {
		return nil, fmt.Errorf("delete service: %w", apperr.With(apperr.ReasonNotFound, apperr.ErrNotFound))
	}

	return api.DeleteService204Response{}, nil
}

func toService(service db.Service) api.Service {
	return api.Service{
		Id:                 service.ID,
		Name:               service.Name,
		Pricing:            api.ServicePricing(service.Pricing),
		BillingStepMinutes: int(service.BillingStepMinutes),
		DefaultPrice:       api.Money{AmountMinor: service.DefaultPrice, Currency: service.Currency},
	}
}
