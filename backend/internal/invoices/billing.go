package invoices

import (
	"fmt"
	"time"

	"github.com/jackc/pgx/v5/pgtype"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
)

const (
	hundredths       int64 = 100
	minutesPerHour   int64 = 60
	basisPointsScale int64 = 10000
	minUnits         int64 = 1
	dayLength              = 24 * time.Hour
)

func roundHalfUp(numerator, denominator int64) int64 {
	quotient := numerator / denominator
	remainder := numerator % denominator
	if remainder >= denominator-remainder {
		quotient++
	}

	return quotient
}

func calendarDays(from, to time.Time) int64 {
	fromDate := time.Date(from.Year(), from.Month(), from.Day(), 0, 0, 0, 0, time.UTC)
	toDate := time.Date(to.Year(), to.Month(), to.Day(), 0, 0, 0, 0, time.UTC)

	return int64(toDate.Sub(fromDate) / dayLength)
}

func billedLine(pricing db.ServicePricing, start, end time.Time, stepMinutes int32, unitPrice int64, location *time.Location) (int64, int64) {
	switch pricing {
	case db.ServicePricingDaily:
		days := max(calendarDays(start.In(location), end.In(location)), minUnits)

		return days * hundredths, days * unitPrice
	case db.ServicePricingHourly:
		step := time.Duration(stepMinutes) * time.Minute
		steps := max(roundHalfUp(int64(end.Sub(start)), int64(step)), minUnits)
		billedMinutes := steps * int64(stepMinutes)

		return roundHalfUp(billedMinutes*hundredths, minutesPerHour), roundHalfUp(billedMinutes*unitPrice, minutesPerHour)
	case db.ServicePricingUnit:
		return hundredths, unitPrice
	}

	return hundredths, unitPrice
}

func discountAmount(kind db.NullDiscountKind, value, subtotal int64) (int64, error) {
	if !kind.Valid {
		return 0, nil
	}
	if kind.DiscountKind == db.DiscountKindPercent {
		return roundHalfUp(subtotal*value, basisPointsScale), nil
	}
	if value > subtotal {
		return 0, fmt.Errorf("global discount exceeds subtotal: %w", apperr.With(apperr.ReasonDiscountExceedsAmount, apperr.ErrInvalid))
	}

	return value, nil
}

func localDate(instant time.Time, location *time.Location) pgtype.Date {
	local := instant.In(location)

	return pgtype.Date{Time: time.Date(local.Year(), local.Month(), local.Day(), 0, 0, 0, 0, time.UTC), Valid: true}
}
