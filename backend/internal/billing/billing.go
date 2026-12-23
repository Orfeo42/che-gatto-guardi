package billing

import (
	"time"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
)

const (
	Hundredths     int64 = 100
	minutesPerHour int64 = 60
	minUnits       int64 = 1
	dayLength            = 24 * time.Hour
)

type Line struct {
	QtyHundredths int64
	Gross         int64
}

func RoundHalfUp(numerator, denominator int64) int64 {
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

func BilledLine(pricing db.ServicePricing, start, end time.Time, stepMinutes int32, unitPrice int64, location *time.Location) Line {
	switch pricing {
	case db.ServicePricingDaily:
		days := max(calendarDays(start.In(location), end.In(location)), minUnits)

		return Line{QtyHundredths: days * Hundredths, Gross: days * unitPrice}
	case db.ServicePricingHourly:
		step := time.Duration(stepMinutes) * time.Minute
		steps := max(RoundHalfUp(int64(end.Sub(start)), int64(step)), minUnits)
		billedMinutes := steps * int64(stepMinutes)

		return Line{
			QtyHundredths: RoundHalfUp(billedMinutes*Hundredths, minutesPerHour),
			Gross:         RoundHalfUp(billedMinutes*unitPrice, minutesPerHour),
		}
	case db.ServicePricingUnit:
		return Line{QtyHundredths: Hundredths, Gross: unitPrice}
	}

	return Line{QtyHundredths: Hundredths, Gross: unitPrice}
}
