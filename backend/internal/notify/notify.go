package notify

import (
	"context"
	"log/slog"

	"github.com/google/uuid"
)

type Kind string

const (
	KindAppointmentOverdue  Kind = "appointment_overdue"
	KindAppointmentReminder Kind = "appointment_reminder"
)

type Notification struct {
	Kind          Kind
	UserID        uuid.UUID
	AppointmentID uuid.UUID
}

//go:generate go tool moq -rm -out notifymock/notifier_mock.go -pkg notifymock . Notifier:MockNotifier
type Notifier interface {
	Send(ctx context.Context, n Notification) error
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
