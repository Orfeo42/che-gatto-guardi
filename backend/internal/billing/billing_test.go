package billing

import (
	"testing"
	"time"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
)

const (
	zoneName       = "Europe/Rome"
	layoutDateTime = "2006-01-02 15:04"

	stepFifteen int32 = 15
	stepTwenty  int32 = 20

	hourlyPrice  int64 = 1000
	perUnitPrice int64 = 5000
	dailyPrice   int64 = 4000

	twoDaysGross int64 = 8000

	hundredthsOne           int64 = 100
	hundredthsTwo           int64 = 200
	hundredthsQuarter       int64 = 25
	hundredthsOneAndQuarter int64 = 125
	hundredthsOneThird      int64 = 133

	hourlyGrossStepTwenty int64 = 1333
	hourlyGrossQuarter    int64 = 250
	hourlyGrossOneQuarter int64 = 1250
)

func parseLocal(t *testing.T, location *time.Location, value string) time.Time {
	t.Helper()
	parsed, err := time.ParseInLocation(layoutDateTime, value, location)
	require.NoError(t, err)

	return parsed
}

func TestRoundHalfUp(t *testing.T) {
	t.Run("rounds down below one half", func(t *testing.T) {
		assert.Equal(t, int64(2), RoundHalfUp(5, 3))
	})

	t.Run("rounds up on a tie", func(t *testing.T) {
		assert.Equal(t, int64(3), RoundHalfUp(5, 2))
	})

	t.Run("rounds up above one half", func(t *testing.T) {
		assert.Equal(t, int64(3), RoundHalfUp(8, 3))
	})

	t.Run("keeps an exact division", func(t *testing.T) {
		assert.Equal(t, int64(4), RoundHalfUp(8, 2))
	})

	t.Run("rounds zero to zero", func(t *testing.T) {
		assert.Equal(t, int64(0), RoundHalfUp(0, 7))
	})
}

func TestBilledLine(t *testing.T) {
	location, err := time.LoadLocation(zoneName)
	require.NoError(t, err)

	t.Run("unit pricing bills one unit", func(t *testing.T) {
		start := parseLocal(t, location, "2026-03-10 09:00")

		line := BilledLine(db.ServicePricingUnit, start, start.Add(time.Hour), stepFifteen, perUnitPrice, location)

		assert.Equal(t, hundredthsOne, line.QtyHundredths)
		assert.Equal(t, perUnitPrice, line.Gross)
	})

	t.Run("daily counts calendar days", func(t *testing.T) {
		start := parseLocal(t, location, "2026-03-09 18:00")
		end := parseLocal(t, location, "2026-03-11 10:00")

		line := BilledLine(db.ServicePricingDaily, start, end, stepFifteen, dailyPrice, location)

		assert.Equal(t, hundredthsTwo, line.QtyHundredths)
		assert.Equal(t, twoDaysGross, line.Gross)
	})

	t.Run("daily on the same day bills one day", func(t *testing.T) {
		start := parseLocal(t, location, "2026-03-10 09:00")

		line := BilledLine(db.ServicePricingDaily, start, start.Add(time.Hour), stepFifteen, dailyPrice, location)

		assert.Equal(t, hundredthsOne, line.QtyHundredths)
		assert.Equal(t, dailyPrice, line.Gross)
	})

	t.Run("hourly rounds down below half a step", func(t *testing.T) {
		start := parseLocal(t, location, "2026-03-10 09:00")

		line := BilledLine(db.ServicePricingHourly, start, start.Add(time.Hour+7*time.Minute), stepFifteen, hourlyPrice, location)

		assert.Equal(t, hundredthsOne, line.QtyHundredths)
		assert.Equal(t, hourlyPrice, line.Gross)
	})

	t.Run("hourly rounds up from half a step", func(t *testing.T) {
		start := parseLocal(t, location, "2026-03-10 09:00")

		line := BilledLine(db.ServicePricingHourly, start, start.Add(time.Hour+8*time.Minute), stepFifteen, hourlyPrice, location)

		assert.Equal(t, hundredthsOneAndQuarter, line.QtyHundredths)
		assert.Equal(t, hourlyGrossOneQuarter, line.Gross)
	})

	t.Run("hourly rounds a tie up", func(t *testing.T) {
		start := parseLocal(t, location, "2026-03-10 09:00")

		line := BilledLine(db.ServicePricingHourly, start, start.Add(time.Hour+7*time.Minute+30*time.Second), stepFifteen, hourlyPrice, location)

		assert.Equal(t, hundredthsOneAndQuarter, line.QtyHundredths)
	})

	t.Run("hourly never bills below one step", func(t *testing.T) {
		start := parseLocal(t, location, "2026-03-10 09:00")

		line := BilledLine(db.ServicePricingHourly, start, start.Add(5*time.Minute), stepFifteen, hourlyPrice, location)

		assert.Equal(t, hundredthsQuarter, line.QtyHundredths)
		assert.Equal(t, hourlyGrossQuarter, line.Gross)
	})

	t.Run("hourly with a step that does not divide 60 bills exactly", func(t *testing.T) {
		start := parseLocal(t, location, "2026-03-10 09:00")

		line := BilledLine(db.ServicePricingHourly, start, start.Add(time.Hour+20*time.Minute), stepTwenty, hourlyPrice, location)

		assert.Equal(t, hundredthsOneThird, line.QtyHundredths)
		assert.Equal(t, hourlyGrossStepTwenty, line.Gross)
	})
}
