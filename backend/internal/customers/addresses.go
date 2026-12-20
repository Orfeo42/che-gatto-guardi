package customers

import (
	"context"
	"fmt"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
)

func (h *Handlers) ListCustomerAddresses(ctx context.Context, request api.ListCustomerAddressesRequestObject) (api.ListCustomerAddressesResponseObject, error) {
	if _, err := h.queries.GetCustomer(ctx, request.CustomerId); err != nil {
		return nil, fmt.Errorf("get customer: %w", apperr.FromDB(err))
	}

	rows, err := h.queries.ListCustomerAddresses(ctx, db.ListCustomerAddressesParams{
		CustomerID: request.CustomerId,
		PageOffset: int32(*request.Params.Offset),
		PageLimit:  int32(*request.Params.Limit),
	})
	if err != nil {
		return nil, fmt.Errorf("list customer addresses: %w", apperr.FromDB(err))
	}

	total, err := h.queries.CountCustomerAddresses(ctx, request.CustomerId)
	if err != nil {
		return nil, fmt.Errorf("count customer addresses: %w", apperr.FromDB(err))
	}

	items := make([]api.CustomerAddress, 0, len(rows))
	for _, row := range rows {
		items = append(items, ToAddress(row))
	}

	return api.ListCustomerAddresses200JSONResponse(api.CustomerAddressList{Items: items, Total: int(total)}), nil
}

func (h *Handlers) CreateCustomerAddress(ctx context.Context, request api.CreateCustomerAddressRequestObject) (api.CreateCustomerAddressResponseObject, error) {
	body := request.Body
	created, err := AddAddress(ctx, h.pool, request.CustomerId, api.NewAddress{
		Label:  body.Label,
		Street: body.Street,
		City:   body.City,
		Zip:    body.Zip,
		Notes:  body.Notes,
	}, body.IsDefault != nil && *body.IsDefault)
	if err != nil {
		return nil, err
	}

	return api.CreateCustomerAddress201JSONResponse(ToAddress(created)), nil
}

type Beginner interface {
	Begin(ctx context.Context) (pgx.Tx, error)
}

func AddAddress(ctx context.Context, conn Beginner, customerID uuid.UUID, input api.NewAddress, makeDefault bool) (db.CustomerAddress, error) {
	tx, err := conn.Begin(ctx)
	if err != nil {
		return db.CustomerAddress{}, fmt.Errorf("begin transaction: %w", err)
	}
	defer func() { _ = tx.Rollback(ctx) }()
	queries := db.New(tx)

	if _, err = queries.LockCustomer(ctx, customerID); err != nil {
		return db.CustomerAddress{}, fmt.Errorf("lock customer: %w", apperr.FromDB(err))
	}

	existing, err := queries.CountCustomerAddresses(ctx, customerID)
	if err != nil {
		return db.CustomerAddress{}, fmt.Errorf("count customer addresses: %w", apperr.FromDB(err))
	}

	isDefault := existing == 0 || makeDefault
	if isDefault && existing > 0 {
		if err = queries.ClearDefaultCustomerAddress(ctx, customerID); err != nil {
			return db.CustomerAddress{}, fmt.Errorf("clear default address: %w", apperr.FromDB(err))
		}
	}

	created, err := queries.CreateCustomerAddress(ctx, db.CreateCustomerAddressParams{
		CustomerID: customerID,
		Label:      input.Label,
		Street:     input.Street,
		City:       input.City,
		Zip:        input.Zip,
		Notes:      db.TextFromPtr(input.Notes),
		IsDefault:  isDefault,
	})
	if err != nil {
		return db.CustomerAddress{}, fmt.Errorf("create customer address: %w", apperr.FromDB(err))
	}

	if err = tx.Commit(ctx); err != nil {
		return db.CustomerAddress{}, fmt.Errorf("commit transaction: %w", err)
	}

	return created, nil
}

func (h *Handlers) UpdateCustomerAddress(ctx context.Context, request api.UpdateCustomerAddressRequestObject) (api.UpdateCustomerAddressResponseObject, error) {
	tx, err := h.pool.Begin(ctx)
	if err != nil {
		return nil, fmt.Errorf("begin transaction: %w", err)
	}
	defer func() { _ = tx.Rollback(ctx) }()
	queries := db.New(tx)

	if _, err = queries.LockCustomer(ctx, request.CustomerId); err != nil {
		return nil, fmt.Errorf("lock customer: %w", apperr.FromDB(err))
	}

	current, err := queries.GetCustomerAddress(ctx, db.GetCustomerAddressParams{ID: request.AddressId, CustomerID: request.CustomerId})
	if err != nil {
		return nil, fmt.Errorf("get customer address: %w", apperr.FromDB(err))
	}

	body := request.Body
	isDefault := current.IsDefault
	if body.IsDefault != nil {
		isDefault = *body.IsDefault
	}
	if current.IsDefault && !isDefault {
		return nil, fmt.Errorf("unset default address: %w", apperr.With(apperr.ReasonDefaultAddressRequired, apperr.ErrInvalid))
	}
	if isDefault && !current.IsDefault {
		if err = queries.ClearDefaultCustomerAddress(ctx, request.CustomerId); err != nil {
			return nil, fmt.Errorf("clear default address: %w", apperr.FromDB(err))
		}
	}

	updated, err := queries.UpdateCustomerAddress(ctx, db.UpdateCustomerAddressParams{
		ID:         request.AddressId,
		CustomerID: request.CustomerId,
		Label:      body.Label,
		Street:     body.Street,
		City:       body.City,
		Zip:        body.Zip,
		Notes:      db.TextFromPtr(body.Notes),
		IsDefault:  isDefault,
	})
	if err != nil {
		return nil, fmt.Errorf("update customer address: %w", apperr.FromDB(err))
	}

	if err = tx.Commit(ctx); err != nil {
		return nil, fmt.Errorf("commit transaction: %w", err)
	}

	return api.UpdateCustomerAddress200JSONResponse(ToAddress(updated)), nil
}

func (h *Handlers) DeleteCustomerAddress(ctx context.Context, request api.DeleteCustomerAddressRequestObject) (api.DeleteCustomerAddressResponseObject, error) {
	tx, err := h.pool.Begin(ctx)
	if err != nil {
		return nil, fmt.Errorf("begin transaction: %w", err)
	}
	defer func() { _ = tx.Rollback(ctx) }()
	queries := db.New(tx)

	if _, err = queries.LockCustomer(ctx, request.CustomerId); err != nil {
		return nil, fmt.Errorf("lock customer: %w", apperr.FromDB(err))
	}

	current, err := queries.GetCustomerAddress(ctx, db.GetCustomerAddressParams{ID: request.AddressId, CustomerID: request.CustomerId})
	if err != nil {
		return nil, fmt.Errorf("get customer address: %w", apperr.FromDB(err))
	}

	if current.IsDefault {
		existing, countErr := queries.CountCustomerAddresses(ctx, request.CustomerId)
		if countErr != nil {
			return nil, fmt.Errorf("count customer addresses: %w", apperr.FromDB(countErr))
		}
		if existing > 1 {
			return nil, fmt.Errorf("delete default address: %w", apperr.With(apperr.ReasonDefaultAddressInUse, apperr.ErrConflict))
		}
	}

	if _, err = queries.DeleteCustomerAddress(ctx, db.DeleteCustomerAddressParams{ID: request.AddressId, CustomerID: request.CustomerId}); err != nil {
		return nil, fmt.Errorf("delete customer address: %w", apperr.FromDB(err))
	}

	if err = tx.Commit(ctx); err != nil {
		return nil, fmt.Errorf("commit transaction: %w", err)
	}

	return api.DeleteCustomerAddress204Response{}, nil
}

func ToAddress(address db.CustomerAddress) api.CustomerAddress {
	return api.CustomerAddress{
		City:       address.City,
		CustomerId: address.CustomerID,
		Id:         address.ID,
		IsDefault:  address.IsDefault,
		Label:      address.Label,
		Notes:      db.PtrFromText(address.Notes),
		Street:     address.Street,
		Zip:        address.Zip,
	}
}
