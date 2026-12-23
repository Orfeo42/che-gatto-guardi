package invoices

import (
	"fmt"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/billing"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
)

const basisPointsScale int64 = 10000

func discountAmount(kind db.NullDiscountKind, value, subtotal int64) (int64, error) {
	if !kind.Valid {
		return 0, nil
	}
	if kind.DiscountKind == db.DiscountKindPercent {
		return billing.RoundHalfUp(subtotal*value, basisPointsScale), nil
	}
	if value > subtotal {
		return 0, fmt.Errorf("global discount exceeds subtotal: %w", apperr.With(apperr.ReasonDiscountExceedsAmount, apperr.ErrInvalid))
	}

	return value, nil
}
