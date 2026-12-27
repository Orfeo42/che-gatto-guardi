package dogs

import (
	"context"
	"fmt"
	"log/slog"
	"net/url"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/storage"
)

type Handlers struct {
	pool    *pgxpool.Pool
	queries *db.Queries
	store   storage.Storage
}

func NewHandlers(pool *pgxpool.Pool, store storage.Storage) *Handlers {
	return &Handlers{pool: pool, queries: db.New(pool), store: store}
}

func (h *Handlers) ListCustomerDogs(ctx context.Context, request api.ListCustomerDogsRequestObject) (api.ListCustomerDogsResponseObject, error) {
	if _, err := h.queries.GetCustomer(ctx, request.CustomerId); err != nil {
		return nil, fmt.Errorf("get customer: %w", apperr.FromDB(err))
	}

	rows, err := h.queries.ListCustomerDogs(ctx, db.ListCustomerDogsParams{
		CustomerID: request.CustomerId,
		PageOffset: int32(*request.Params.Offset),
		PageLimit:  int32(*request.Params.Limit),
	})
	if err != nil {
		return nil, fmt.Errorf("list customer dogs: %w", apperr.FromDB(err))
	}

	total, err := h.queries.CountCustomerDogs(ctx, request.CustomerId)
	if err != nil {
		return nil, fmt.Errorf("count customer dogs: %w", apperr.FromDB(err))
	}

	items := make([]api.Dog, 0, len(rows))
	for _, row := range rows {
		items = append(items, toDog(row))
	}

	return api.ListCustomerDogs200JSONResponse(api.DogList{Items: items, Total: int(total)}), nil
}

func (h *Handlers) ListDogs(ctx context.Context, request api.ListDogsRequestObject) (api.ListDogsResponseObject, error) {
	rows, err := h.queries.ListDogs(ctx, db.ListDogsParams{
		Q:          db.TextFromPtr(request.Params.Q),
		PageOffset: int32(*request.Params.Offset),
		PageLimit:  int32(*request.Params.Limit),
	})
	if err != nil {
		return nil, fmt.Errorf("list dogs: %w", apperr.FromDB(err))
	}

	total, err := h.queries.CountDogs(ctx, db.TextFromPtr(request.Params.Q))
	if err != nil {
		return nil, fmt.Errorf("count dogs: %w", apperr.FromDB(err))
	}

	items := make([]api.DogSearchResult, 0, len(rows))
	for _, row := range rows {
		items = append(items, api.DogSearchResult{Dog: toDog(row.Dog), CustomerName: row.CustomerName})
	}

	return api.ListDogs200JSONResponse(api.DogSearchList{Items: items, Total: int(total)}), nil
}

func (h *Handlers) CreateCustomerDog(ctx context.Context, request api.CreateCustomerDogRequestObject) (api.CreateCustomerDogResponseObject, error) {
	tx, err := h.pool.Begin(ctx)
	if err != nil {
		return nil, fmt.Errorf("begin transaction: %w", err)
	}
	defer func() { _ = tx.Rollback(ctx) }()
	queries := db.New(tx)

	if _, err = queries.LockCustomer(ctx, request.CustomerId); err != nil {
		return nil, fmt.Errorf("lock customer: %w", apperr.FromDB(err))
	}

	body := request.Body
	created, err := queries.CreateDog(ctx, db.CreateDogParams{
		CustomerID: request.CustomerId,
		Name:       body.Name,
		Breed:      db.TextFromPtr(body.Breed),
		Notes:      db.TextFromPtr(body.Notes),
	})
	if err != nil {
		return nil, fmt.Errorf("create dog: %w", apperr.FromDB(err))
	}

	if err = tx.Commit(ctx); err != nil {
		return nil, fmt.Errorf("commit transaction: %w", err)
	}

	return api.CreateCustomerDog201JSONResponse(toDog(created)), nil
}

func (h *Handlers) GetDog(ctx context.Context, request api.GetDogRequestObject) (api.GetDogResponseObject, error) {
	row, err := h.queries.GetDog(ctx, request.DogId)
	if err != nil {
		return nil, fmt.Errorf("get dog: %w", apperr.FromDB(err))
	}

	return api.GetDog200JSONResponse(toDog(row)), nil
}

func (h *Handlers) UpdateDog(ctx context.Context, request api.UpdateDogRequestObject) (api.UpdateDogResponseObject, error) {
	body := request.Body
	updated, err := h.queries.UpdateDog(ctx, db.UpdateDogParams{
		ID:    request.DogId,
		Name:  body.Name,
		Breed: db.TextFromPtr(body.Breed),
		Notes: db.TextFromPtr(body.Notes),
	})
	if err != nil {
		return nil, fmt.Errorf("update dog: %w", apperr.FromDB(err))
	}

	return api.UpdateDog200JSONResponse(toDog(updated)), nil
}

func (h *Handlers) DeleteDog(ctx context.Context, request api.DeleteDogRequestObject) (api.DeleteDogResponseObject, error) {
	photoKey, err := h.queries.DeleteDog(ctx, request.DogId)
	if err != nil {
		return nil, fmt.Errorf("delete dog: %w", apperr.FromDB(err))
	}

	h.deleteObject(ctx, photoKey.String, photoKey.Valid)

	return api.DeleteDog204Response{}, nil
}

func toDog(dog db.Dog) api.Dog {
	var photoURL *string
	if dog.PhotoKey.Valid {
		relative := api.BasePath + "/dogs/" + dog.ID.String() + "/photo?v=" + url.QueryEscape(photoVersion(dog.PhotoKey.String))
		photoURL = &relative
	}

	return api.Dog{
		Id:         dog.ID,
		CustomerId: dog.CustomerID,
		Name:       dog.Name,
		Breed:      db.PtrFromText(dog.Breed),
		Notes:      db.PtrFromText(dog.Notes),
		PhotoUrl:   photoURL,
	}
}

func (h *Handlers) deleteObject(ctx context.Context, key string, present bool) {
	if !present {
		return
	}
	if err := h.store.Delete(context.WithoutCancel(ctx), key); err != nil {
		slog.WarnContext(ctx, "delete dog photo object failed", slog.String("key", key), slog.Any("error", err))
	}
}
