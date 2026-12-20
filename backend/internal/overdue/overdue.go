package overdue

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"time"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/notify"
)

const batchSize = 100

type Job struct {
	queries  *db.Queries
	notifier notify.Notifier
	interval time.Duration
}

func NewJob(queries *db.Queries, notifier notify.Notifier, interval time.Duration) *Job {
	return &Job{queries: queries, notifier: notifier, interval: interval}
}

func (j *Job) Run(ctx context.Context) {
	ticker := time.NewTicker(j.interval)
	defer ticker.Stop()

	for {
		select {
		case <-ctx.Done():
			return
		case <-ticker.C:
			if err := j.RunOnce(ctx); err != nil {
				slog.WarnContext(ctx, "overdue check failed", slog.Any("error", err))
			}
		}
	}
}

func (j *Job) RunOnce(ctx context.Context) error {
	claimed, err := j.queries.ClaimOverdueAppointments(ctx, batchSize)
	if err != nil {
		return fmt.Errorf("claim overdue appointments: %w", err)
	}

	var releaseErrs []error
	for _, row := range claimed {
		sendErr := j.notifier.Send(ctx, notify.Notification{
			Kind:          notify.KindAppointmentOverdue,
			UserID:        row.UserID,
			AppointmentID: row.ID,
		})
		if sendErr == nil {
			continue
		}

		slog.WarnContext(ctx, "overdue notification failed",
			slog.String("appointment_id", row.ID.String()), slog.Any("error", sendErr))
		release := db.ReleaseOverdueClaimParams{ID: row.ID, ClaimedAt: row.OverdueNotifiedAt}
		if _, err = j.queries.ReleaseOverdueClaim(context.WithoutCancel(ctx), release); err != nil {
			releaseErrs = append(releaseErrs, fmt.Errorf("release overdue claim: %w", err))
		}
	}

	return errors.Join(releaseErrs...)
}
