package prices_test

import (
	"context"
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgtype"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/prices"
)

const (
	oldAmount  = 1000
	newAmount  = 1500
	currency   = "EUR"
	changeYear = 2026
	hourOfDay  = 23
	minuteOfHr = 59
)

type fakeQueries struct {
	rows []db.DogPrice
}

func (f fakeQueries) ResolveDogPrice(_ context.Context, arg db.ResolveDogPriceParams) (db.DogPrice, error) {
	var best *db.DogPrice
	for i := range f.rows {
		row := f.rows[i]
		if row.DogID != arg.DogID || row.ServiceID != arg.ServiceID || row.ValidFrom.Time.After(arg.OnDate.Time) {
			continue
		}
		if best == nil || row.ValidFrom.Time.After(best.ValidFrom.Time) {
			best = &row
		}
	}
	if best == nil {
		return db.DogPrice{}, pgx.ErrNoRows
	}

	return *best, nil
}

func day(month time.Month, dayOfMonth int) time.Time {
	return time.Date(changeYear, month, dayOfMonth, 0, 0, 0, 0, time.UTC)
}

func priceRow(dogID, serviceID uuid.UUID, amount int64, validFrom time.Time) db.DogPrice {
	return db.DogPrice{DogID: dogID, ServiceID: serviceID, Amount: amount, Currency: currency, ValidFrom: pgtype.Date{Time: validFrom, Valid: true}}
}

func TestResolve(t *testing.T) {
	dogID, serviceID := uuid.New(), uuid.New()
	resolver := prices.NewResolver(fakeQueries{rows: []db.DogPrice{
		priceRow(dogID, serviceID, oldAmount, day(time.January, 1)),
		priceRow(dogID, serviceID, newAmount, day(time.March, 1)),
	}})

	t.Run("day before the change uses the old price", func(t *testing.T) {
		got, err := resolver.Resolve(t.Context(), dogID, serviceID, day(time.February, 28))

		require.NoError(t, err)
		assert.Equal(t, prices.Price{Amount: oldAmount, Currency: currency}, got)
	})

	t.Run("the change day uses the new price", func(t *testing.T) {
		got, err := resolver.Resolve(t.Context(), dogID, serviceID, day(time.March, 1))

		require.NoError(t, err)
		assert.Equal(t, prices.Price{Amount: newAmount, Currency: currency}, got)
	})

	t.Run("time of day is ignored", func(t *testing.T) {
		late := time.Date(changeYear, time.February, 28, hourOfDay, minuteOfHr, 0, 0, time.UTC)

		got, err := resolver.Resolve(t.Context(), dogID, serviceID, late)

		require.NoError(t, err)
		assert.Equal(t, int64(oldAmount), got.Amount)
	})

	t.Run("before the first price returns ErrNoPrice", func(t *testing.T) {
		got, err := resolver.Resolve(t.Context(), dogID, serviceID, day(time.December, 31).AddDate(-1, 0, 0))

		require.ErrorIs(t, err, prices.ErrNoPrice)
		require.ErrorIs(t, err, apperr.ErrInvalid)
		assert.Equal(t, prices.Price{}, got)
	})

	t.Run("other service returns ErrNoPrice", func(t *testing.T) {
		_, err := resolver.Resolve(t.Context(), dogID, uuid.New(), day(time.March, 1))

		require.ErrorIs(t, err, prices.ErrNoPrice)
	})
}
