package customers

import (
	"context"
	"fmt"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
)

type Handlers struct {
	pool    *pgxpool.Pool
	queries *db.Queries
}

func NewHandlers(pool *pgxpool.Pool) *Handlers {
	return &Handlers{pool: pool, queries: db.New(pool)}
}

func (h *Handlers) ListCustomers(ctx context.Context, request api.ListCustomersRequestObject) (api.ListCustomersResponseObject, error) {
	rows, err := h.queries.ListCustomers(ctx, db.ListCustomersParams{
		Q:          db.TextFromPtr(request.Params.Q),
		PageOffset: int32(*request.Params.Offset),
		PageLimit:  int32(*request.Params.Limit),
	})
	if err != nil {
		return nil, fmt.Errorf("list customers: %w", apperr.FromDB(err))
	}

	total, err := h.queries.CountCustomers(ctx, db.TextFromPtr(request.Params.Q))
	if err != nil {
		return nil, fmt.Errorf("count customers: %w", apperr.FromDB(err))
	}

	items := make([]api.Customer, 0, len(rows))
	for _, row := range rows {
		items = append(items, toCustomer(row))
	}

	return api.ListCustomers200JSONResponse(api.CustomerList{Items: items, Total: int(total)}), nil
}

func (h *Handlers) CreateCustomer(ctx context.Context, request api.CreateCustomerRequestObject) (api.CreateCustomerResponseObject, error) {
	body := request.Body
	created, err := h.queries.CreateCustomer(ctx, db.CreateCustomerParams{
		Name:  body.Name,
		Phone: db.TextFromPtr(body.Phone),
		Email: db.TextFromPtr(body.Email),
		Notes: db.TextFromPtr(body.Notes),
	})
	if err != nil {
		return nil, fmt.Errorf("create customer: %w", apperr.FromDB(err))
	}

	return api.CreateCustomer201JSONResponse(toCustomer(created)), nil
}

func (h *Handlers) GetCustomer(ctx context.Context, request api.GetCustomerRequestObject) (api.GetCustomerResponseObject, error) {
	customer, err := h.queries.GetCustomer(ctx, request.CustomerId)
	if err != nil {
		return nil, fmt.Errorf("get customer: %w", apperr.FromDB(err))
	}

	return api.GetCustomer200JSONResponse(toCustomer(customer)), nil
}

func (h *Handlers) UpdateCustomer(ctx context.Context, request api.UpdateCustomerRequestObject) (api.UpdateCustomerResponseObject, error) {
	body := request.Body
	updated, err := h.queries.UpdateCustomer(ctx, db.UpdateCustomerParams{
		ID:    request.CustomerId,
		Name:  body.Name,
		Phone: db.TextFromPtr(body.Phone),
		Email: db.TextFromPtr(body.Email),
		Notes: db.TextFromPtr(body.Notes),
	})
	if err != nil {
		return nil, fmt.Errorf("update customer: %w", apperr.FromDB(err))
	}

	return api.UpdateCustomer200JSONResponse(toCustomer(updated)), nil
}

func (h *Handlers) DeleteCustomer(ctx context.Context, request api.DeleteCustomerRequestObject) (api.DeleteCustomerResponseObject, error) {
	deleted, err := h.queries.DeleteCustomer(ctx, request.CustomerId)
	if err != nil {
		return nil, fmt.Errorf("delete customer: %w", apperr.FromDB(err))
	}
	if deleted == 0 {
		return nil, fmt.Errorf("delete customer: %w", apperr.With(apperr.ReasonNotFound, apperr.ErrNotFound))
	}

	return api.DeleteCustomer204Response{}, nil
}

func toCustomer(customer db.Customer) api.Customer {
	return api.Customer{
		Email: db.PtrFromText(customer.Email),
		Id:    customer.ID,
		Name:  customer.Name,
		Notes: db.PtrFromText(customer.Notes),
		Phone: db.PtrFromText(customer.Phone),
	}
}
