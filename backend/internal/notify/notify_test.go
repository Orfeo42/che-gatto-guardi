package notify_test

import (
	"bytes"
	"encoding/json"
	"errors"
	"log/slog"
	"testing"

	"github.com/google/uuid"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/notify"
)

func TestLogSend(t *testing.T) {
	t.Run("logs one info line with the kind and ids", func(t *testing.T) {
		var buffer bytes.Buffer
		logger := notify.NewLog(slog.New(slog.NewJSONHandler(&buffer, nil)))
		userID := uuid.New()
		appointmentID := uuid.New()

		err := logger.Send(t.Context(), notify.Notification{Kind: notify.KindAppointmentOverdue, UserID: userID, AppointmentID: appointmentID})

		require.NoError(t, err)
		var entry map[string]any
		require.NoError(t, json.Unmarshal(buffer.Bytes(), &entry))
		assert.Equal(t, "INFO", entry["level"])
		assert.Equal(t, string(notify.KindAppointmentOverdue), entry["kind"])
		assert.Equal(t, userID.String(), entry["user_id"])
		assert.Equal(t, appointmentID.String(), entry["appointment_id"])
	})
}

func TestFailureLevel(t *testing.T) {
	assert.Equal(t, slog.LevelWarn, notify.FailureLevel(errStore))
	assert.Equal(t, slog.LevelError, notify.FailureLevel(notify.ErrConfiguration))
	assert.Equal(t, slog.LevelError, notify.FailureLevel(errors.Join(errStore, notify.ErrConfiguration)))
}
