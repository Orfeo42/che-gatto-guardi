package notify

import (
	"context"
	"errors"
	"log/slog"

	"github.com/google/uuid"
)

type Kind string

const (
	KindAppointmentOverdue  Kind = "appointment_overdue"
	KindAppointmentReminder Kind = "appointment_reminder"
)

// ErrConfiguration marks the failures that last until somebody fixes the settings, such as a revoked service account key.
var ErrConfiguration = errors.New("notifications are not configured correctly")

type Notification struct {
	ID            uuid.UUID
	Kind          Kind
	UserID        uuid.UUID
	AppointmentID uuid.UUID
}

//go:generate go tool moq -rm -out notifymock/notifier_mock.go -pkg notifymock . Notifier:MockNotifier
type Notifier interface {
	// Send returns nil when no device is left to reach. After an error it can be called again with the same
	// notification: it only sends to the devices that have not accepted it yet.
	Send(ctx context.Context, n Notification) error
}

// FailureLevel is the level to log a failed send with.
func FailureLevel(err error) slog.Level {
	if errors.Is(err, ErrConfiguration) {
		return slog.LevelError
	}

	return slog.LevelWarn
}

type Log struct {
	logger *slog.Logger
}

var _ Notifier = (*Log)(nil)

func NewLog(logger *slog.Logger) *Log {
	return &Log{logger: logger}
}

func (l *Log) Send(ctx context.Context, n Notification) error {
	l.logger.InfoContext(ctx, "notification sent",
		slog.String("kind", string(n.Kind)),
		slog.String("user_id", n.UserID.String()),
		slog.String("appointment_id", n.AppointmentID.String()),
	)

	return nil
}
