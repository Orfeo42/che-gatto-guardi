package calendar_test

import (
	"testing"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/calendar"
)

func TestNoop(t *testing.T) {
	sync := calendar.Noop{}

	t.Run("upsert returns no event id", func(t *testing.T) {
		eventID, err := sync.Upsert(t.Context(), calendar.Event{})

		require.NoError(t, err)
		assert.Empty(t, eventID)
	})

	t.Run("delete succeeds", func(t *testing.T) {
		require.NoError(t, sync.Delete(t.Context(), "event"))
	})
}
