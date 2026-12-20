package services

import (
	"context"
	"fmt"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
)

const defaultBillingStepMinutes = 15

type Handlers struct {
	queries *db.Queries
}

func NewHandlers(pool *pgxpool.Pool) *Handlers {
	return &Handlers{queries: db.New(pool)}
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
	created, err := h.queries.CreateService(ctx, db.CreateServiceParams{
		Name:               request.Body.Name,
		Unit:               db.ServiceUnit(request.Body.Unit),
		BillingStepMinutes: billingStep(request.Body.BillingStepMinutes),
	})
	if err != nil {
		return nil, fmt.Errorf("create service: %w", apperr.FromDB(err))
	}

	return api.CreateService201JSONResponse(toService(created)), nil
}

func (h *Handlers) UpdateService(ctx context.Context, request api.UpdateServiceRequestObject) (api.UpdateServiceResponseObject, error) {
	updated, err := h.queries.UpdateService(ctx, db.UpdateServiceParams{
		ID:                 request.ServiceId,
		Name:               request.Body.Name,
		Unit:               db.ServiceUnit(request.Body.Unit),
		BillingStepMinutes: billingStep(request.Body.BillingStepMinutes),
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
		return nil, fmt.Errorf("delete service: %w", apperr.ErrNotFound)
	}

	return api.DeleteService204Response{}, nil
}

func toService(service db.Service) api.Service {
	return api.Service{
		Id:                 service.ID,
		Name:               service.Name,
		Unit:               api.ServiceUnit(service.Unit),
		BillingStepMinutes: int(service.BillingStepMinutes),
	}
}

func billingStep(requested *int) int32 {
	if requested == nil {
		return defaultBillingStepMinutes
	}

	return int32(*requested)
}
