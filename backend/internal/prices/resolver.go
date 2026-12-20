package prices

import (
	"context"
	"errors"
	"fmt"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5/pgtype"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
)

var ErrNoPrice = fmt.Errorf("no price for the service on the date: %w", apperr.ErrInvalid)

type Price struct {
	Amount   int64
	Currency string
}

type resolverQueries interface {
	ResolveDogPrice(ctx context.Context, arg db.ResolveDogPriceParams) (db.DogPrice, error)
}

type Resolver struct {
	queries resolverQueries
}

func NewResolver(queries resolverQueries) Resolver {
	return Resolver{queries: queries}
}

func (r Resolver) Resolve(ctx context.Context, dogID, serviceID uuid.UUID, on time.Time) (Price, error) {
	year, month, day := on.Date()
	row, err := r.queries.ResolveDogPrice(ctx, db.ResolveDogPriceParams{
		DogID:     dogID,
		ServiceID: serviceID,
		OnDate:    pgtype.Date{Time: time.Date(year, month, day, 0, 0, 0, 0, time.UTC), Valid: true},
	})
	if err != nil {
		err = apperr.FromDB(err)
		if errors.Is(err, apperr.ErrNotFound) {
			return Price{}, ErrNoPrice
		}

		return Price{}, fmt.Errorf("resolve dog price: %w", err)
	}

	return Price{Amount: row.Amount, Currency: row.Currency}, nil
}
