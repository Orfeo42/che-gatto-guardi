package invoices

import (
	"testing"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
)

func TestDiscountAmount(t *testing.T) {
	const (
		subtotal       int64 = 50
		onePercent     int64 = 100
		fullPercent    int64 = 10000
		tooLargeAmount int64 = 51
		amountValue    int64 = 20
	)

	t.Run("no discount", func(t *testing.T) {
		discount, err := discountAmount(db.NullDiscountKind{}, 0, subtotal)

		require.NoError(t, err)
		assert.Equal(t, int64(0), discount)
	})

	t.Run("percent rounds half up", func(t *testing.T) {
		kind := db.NullDiscountKind{DiscountKind: db.DiscountKindPercent, Valid: true}

		discount, err := discountAmount(kind, onePercent, subtotal)

		require.NoError(t, err)
		assert.Equal(t, int64(1), discount)
	})

	t.Run("one hundred percent equals the subtotal", func(t *testing.T) {
		kind := db.NullDiscountKind{DiscountKind: db.DiscountKindPercent, Valid: true}

		discount, err := discountAmount(kind, fullPercent, subtotal)

		require.NoError(t, err)
		assert.Equal(t, subtotal, discount)
	})

	t.Run("amount within the subtotal", func(t *testing.T) {
		kind := db.NullDiscountKind{DiscountKind: db.DiscountKindAmount, Valid: true}

		discount, err := discountAmount(kind, amountValue, subtotal)

		require.NoError(t, err)
		assert.Equal(t, amountValue, discount)
	})

	t.Run("amount above the subtotal", func(t *testing.T) {
		kind := db.NullDiscountKind{DiscountKind: db.DiscountKindAmount, Valid: true}

		_, err := discountAmount(kind, tooLargeAmount, subtotal)

		require.ErrorIs(t, err, apperr.ErrInvalid)
		require.Equal(t, apperr.ReasonDiscountExceedsAmount, apperr.ReasonOf(err))
	})
}
