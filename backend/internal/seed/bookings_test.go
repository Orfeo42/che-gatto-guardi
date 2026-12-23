package seed

import (
	"testing"
	"time"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
)

const (
	planTimezone = "Europe/Rome"
	planYear     = 2026
	planMonth    = time.March
	planMidDay   = 18
	planFirstDay = 1
	planNoon     = 12

	wantPlannedDone     = 20
	wantPlannedUpcoming = 6
	wantPlannedOverdue  = 1
	upcomingWindowDays  = 7
)

func startsByStatus(planned []booking, status db.AppointmentStatus) []time.Time {
	var starts []time.Time
	for _, item := range planned {
		if item.status == status {
			starts = append(starts, item.start)
		}
	}

	return starts
}

func TestBookings(t *testing.T) {
	location, err := time.LoadLocation(planTimezone)
	require.NoError(t, err)
	midMonth := time.Date(planYear, planMonth, planMidDay, planNoon, 0, 0, 0, location)
	midnight := time.Date(planYear, planMonth, planMidDay, 0, 0, 0, 0, location)

	t.Run("done and no-show visits are before today", func(t *testing.T) {
		planned := bookings(midMonth, location)

		done := startsByStatus(planned, db.AppointmentStatusDone)
		require.Len(t, done, wantPlannedDone)
		assert.Less(t, done[len(done)-1], midnight)
		noShow := startsByStatus(planned, db.AppointmentStatusNoShow)
		require.NotEmpty(t, noShow)
		assert.Less(t, noShow[len(noShow)-1], midnight)
	})

	t.Run("scheduled visits are the overdue one and the next seven days", func(t *testing.T) {
		scheduled := startsByStatus(bookings(midMonth, location), db.AppointmentStatusScheduled)

		require.Len(t, scheduled, wantPlannedOverdue+wantPlannedUpcoming)
		overdue, upcoming := scheduled[0], scheduled[wantPlannedOverdue:]
		assert.Less(t, overdue, midnight)
		assert.Greater(t, overdue, midnight.AddDate(0, 0, -overdueDaysAgo))
		assert.Greater(t, upcoming[0], midnight.AddDate(0, 0, tomorrow))
		assert.Less(t, upcoming[len(upcoming)-1], midnight.AddDate(0, 0, upcomingWindowDays+tomorrow))
	})

	t.Run("on the first of the month the done visits are in the previous month", func(t *testing.T) {
		firstOfMonth := time.Date(planYear, planMonth, planFirstDay, planNoon, 0, 0, 0, location)
		monthStart := time.Date(planYear, planMonth, planFirstDay, 0, 0, 0, 0, location)

		done := startsByStatus(bookings(firstOfMonth, location), db.AppointmentStatusDone)

		require.Len(t, done, wantPlannedDone)
		assert.Greater(t, done[0], monthStart.AddDate(0, -1, 0))
		assert.Less(t, done[len(done)-1], monthStart)
	})
}
