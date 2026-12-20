package prices

import (
	"context"
	"errors"
	"fmt"

	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgtype"
	"github.com/jackc/pgx/v5/pgxpool"
	openapi_types "github.com/oapi-codegen/runtime/types"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
)

const (
	dogForeignKey     = "dog_prices_dog_id_fkey"
	serviceForeignKey = "dog_prices_service_id_fkey"
)

type Handlers struct {
	queries  *db.Queries
	currency string
}

func NewHandlers(pool *pgxpool.Pool, currency string) *Handlers {
	return &Handlers{queries: db.New(pool), currency: currency}
}

func (h *Handlers) ListDogPrices(ctx context.Context, request api.ListDogPricesRequestObject) (api.ListDogPricesResponseObject, error) {
	if _, err := h.queries.GetDogID(ctx, request.DogId); err != nil {
		return nil, fmt.Errorf("get dog: %w", apperr.FromDB(err))
	}

	rows, err := h.queries.ListDogPrices(ctx, db.ListDogPricesParams{
		DogID:      request.DogId,
		PageOffset: int32(*request.Params.Offset),
		PageLimit:  int32(*request.Params.Limit),
	})
	if err != nil {
		return nil, fmt.Errorf("list dog prices: %w", apperr.FromDB(err))
	}

	total, err := h.queries.CountDogPrices(ctx, request.DogId)
	if err != nil {
		return nil, fmt.Errorf("count dog prices: %w", apperr.FromDB(err))
	}

	items := make([]api.DogPrice, 0, len(rows))
	for _, row := range rows {
		items = append(items, toDogPrice(row))
	}

	return api.ListDogPrices200JSONResponse(api.DogPriceList{Items: items, Total: int(total)}), nil
}

func (h *Handlers) CreateDogPrice(ctx context.Context, request api.CreateDogPriceRequestObject) (api.CreateDogPriceResponseObject, error) {
	body := request.Body
	if body.Price.Currency != h.currency {
		return nil, fmt.Errorf("create dog price: %w", apperr.With(apperr.ReasonCurrencyMismatch, apperr.ErrInvalid))
	}

	created, err := h.queries.CreateDogPrice(ctx, db.CreateDogPriceParams{
		DogID:     request.DogId,
		ServiceID: body.ServiceId,
		Amount:    body.Price.AmountMinor,
		Currency:  body.Price.Currency,
		ValidFrom: pgtype.Date{Time: body.ValidFrom.Time, Valid: true},
	})
	if err != nil {
		var pgErr *pgconn.PgError
		if errors.As(err, &pgErr) && (pgErr.ConstraintName == dogForeignKey || pgErr.ConstraintName == serviceForeignKey) {
			return nil, fmt.Errorf("create dog price: %w", apperr.With(apperr.ReasonNotFound, errors.Join(apperr.ErrNotFound, err)))
		}

		return nil, fmt.Errorf("create dog price: %w", apperr.FromDB(err))
	}

	return api.CreateDogPrice201JSONResponse(toDogPrice(created)), nil
}

func (h *Handlers) DeleteDogPrice(ctx context.Context, request api.DeleteDogPriceRequestObject) (api.DeleteDogPriceResponseObject, error) {
	deleted, err := h.queries.DeleteDogPrice(ctx, db.DeleteDogPriceParams{ID: request.PriceId, DogID: request.DogId})
	if err != nil {
		return nil, fmt.Errorf("delete dog price: %w", apperr.FromDB(err))
	}
	if deleted == 0 {
		return nil, fmt.Errorf("delete dog price: %w", apperr.With(apperr.ReasonNotFound, apperr.ErrNotFound))
	}

	return api.DeleteDogPrice204Response{}, nil
}

func toDogPrice(price db.DogPrice) api.DogPrice {
	return api.DogPrice{
		DogId:     price.DogID,
		Id:        price.ID,
		Price:     api.Money{AmountMinor: price.Amount, Currency: price.Currency},
		ServiceId: price.ServiceID,
		ValidFrom: openapi_types.Date{Time: price.ValidFrom.Time},
	}
}
