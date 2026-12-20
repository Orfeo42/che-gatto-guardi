package invoices

import (
	"testing"
	"time"

	"github.com/jackc/pgx/v5/pgtype"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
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
		assert.Equal(t, int64(2), roundHalfUp(5, 3))
	})

	t.Run("rounds up on a tie", func(t *testing.T) {
		assert.Equal(t, int64(3), roundHalfUp(5, 2))
	})

	t.Run("rounds up above one half", func(t *testing.T) {
		assert.Equal(t, int64(3), roundHalfUp(8, 3))
	})

	t.Run("keeps an exact division", func(t *testing.T) {
		assert.Equal(t, int64(4), roundHalfUp(8, 2))
	})

	t.Run("rounds zero to zero", func(t *testing.T) {
		assert.Equal(t, int64(0), roundHalfUp(0, 7))
	})
}

func TestBilledLine(t *testing.T) {
	location, err := time.LoadLocation(zoneName)
	require.NoError(t, err)

	t.Run("unit pricing bills one unit", func(t *testing.T) {
		start := parseLocal(t, location, "2026-03-10 09:00")

		quantity, gross := billedLine(db.ServicePricingUnit, start, start.Add(time.Hour), stepFifteen, perUnitPrice, location)

		assert.Equal(t, hundredthsOne, quantity)
		assert.Equal(t, perUnitPrice, gross)
	})

	t.Run("daily counts calendar days", func(t *testing.T) {
		start := parseLocal(t, location, "2026-03-09 18:00")
		end := parseLocal(t, location, "2026-03-11 10:00")

		quantity, gross := billedLine(db.ServicePricingDaily, start, end, stepFifteen, dailyPrice, location)

		assert.Equal(t, hundredthsTwo, quantity)
		assert.Equal(t, twoDaysGross, gross)
	})

	t.Run("daily on the same day bills one day", func(t *testing.T) {
		start := parseLocal(t, location, "2026-03-10 09:00")

		quantity, gross := billedLine(db.ServicePricingDaily, start, start.Add(time.Hour), stepFifteen, dailyPrice, location)

		assert.Equal(t, hundredthsOne, quantity)
		assert.Equal(t, dailyPrice, gross)
	})

	t.Run("hourly rounds down below half a step", func(t *testing.T) {
		start := parseLocal(t, location, "2026-03-10 09:00")

		quantity, gross := billedLine(db.ServicePricingHourly, start, start.Add(time.Hour+7*time.Minute), stepFifteen, hourlyPrice, location)

		assert.Equal(t, hundredthsOne, quantity)
		assert.Equal(t, hourlyPrice, gross)
	})

	t.Run("hourly rounds up from half a step", func(t *testing.T) {
		start := parseLocal(t, location, "2026-03-10 09:00")

		quantity, gross := billedLine(db.ServicePricingHourly, start, start.Add(time.Hour+8*time.Minute), stepFifteen, hourlyPrice, location)

		assert.Equal(t, hundredthsOneAndQuarter, quantity)
		assert.Equal(t, hourlyGrossOneQuarter, gross)
	})

	t.Run("hourly rounds a tie up", func(t *testing.T) {
		start := parseLocal(t, location, "2026-03-10 09:00")

		quantity, _ := billedLine(db.ServicePricingHourly, start, start.Add(time.Hour+7*time.Minute+30*time.Second), stepFifteen, hourlyPrice, location)

		assert.Equal(t, hundredthsOneAndQuarter, quantity)
	})

	t.Run("hourly never bills below one step", func(t *testing.T) {
		start := parseLocal(t, location, "2026-03-10 09:00")

		quantity, gross := billedLine(db.ServicePricingHourly, start, start.Add(5*time.Minute), stepFifteen, hourlyPrice, location)

		assert.Equal(t, hundredthsQuarter, quantity)
		assert.Equal(t, hourlyGrossQuarter, gross)
	})

	t.Run("hourly with a step that does not divide 60 bills exactly", func(t *testing.T) {
		start := parseLocal(t, location, "2026-03-10 09:00")

		quantity, gross := billedLine(db.ServicePricingHourly, start, start.Add(time.Hour+20*time.Minute), stepTwenty, hourlyPrice, location)

		assert.Equal(t, hundredthsOneThird, quantity)
		assert.Equal(t, hourlyGrossStepTwenty, gross)
	})
}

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

func TestLocalDate(t *testing.T) {
	location, err := time.LoadLocation(zoneName)
	require.NoError(t, err)

	t.Run("uses the local calendar date", func(t *testing.T) {
		instant := parseLocal(t, location, "2026-03-10 00:30")

		assert.Equal(t, pgtype.Date{Time: time.Date(2026, time.March, 10, 0, 0, 0, 0, time.UTC), Valid: true}, localDate(instant, location))
	})
}
