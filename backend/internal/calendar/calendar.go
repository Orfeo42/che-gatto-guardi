package calendar

import (
	"context"
	"time"

	"github.com/google/uuid"
)

type Event struct {
	AppointmentID uuid.UUID
	EventID       string
	StartAt       time.Time
	EndAt         time.Time
	Title         string
	Location      string
}

//go:generate go tool moq -rm -out calendarmock/sync_mock.go -pkg calendarmock . Sync:MockSync
type Sync interface {
	Upsert(ctx context.Context, appointment Event) (string, error)
	Delete(ctx context.Context, eventID string) error
}

type Noop struct{}

var _ Sync = Noop{}

func (Noop) Upsert(context.Context, Event) (string, error) {
	return "", nil
}

func (Noop) Delete(context.Context, string) error {
	return nil
}
