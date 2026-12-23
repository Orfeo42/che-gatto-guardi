package overdue

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5/pgtype"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/notify"
)

const batchSize = 100

type Job struct {
	queries       *db.Queries
	notifier      notify.Notifier
	interval      time.Duration
	reminderDelay time.Duration
}

type JobParams struct {
	Queries       *db.Queries
	Notifier      notify.Notifier
	Interval      time.Duration
	ReminderDelay time.Duration
}

type claim struct {
	appointmentID uuid.UUID
	userID        uuid.UUID
	claimedAt     pgtype.Timestamptz
}

type releaseFunc func(ctx context.Context, c claim) error

func NewJob(params JobParams) *Job {
	return &Job{
		queries:       params.Queries,
		notifier:      params.Notifier,
		interval:      params.Interval,
		reminderDelay: params.ReminderDelay,
	}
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
	return errors.Join(j.notifyOverdue(ctx), j.remindOverdue(ctx))
}

func (j *Job) notifyOverdue(ctx context.Context) error {
	rows, err := j.queries.ClaimOverdueAppointments(ctx, batchSize)
	if err != nil {
		return fmt.Errorf("claim overdue appointments: %w", err)
	}

	claims := make([]claim, 0, len(rows))
	for _, row := range rows {
		claims = append(claims, claim{appointmentID: row.ID, userID: row.UserID, claimedAt: row.OverdueNotifiedAt})
	}

	return j.send(ctx, notify.KindAppointmentOverdue, claims, j.releaseOverdue)
}

func (j *Job) remindOverdue(ctx context.Context) error {
	rows, err := j.queries.ClaimOverdueReminders(ctx, db.ClaimOverdueRemindersParams{
		DelaySeconds: j.reminderDelay.Seconds(),
		BatchSize:    batchSize,
	})
	if err != nil {
		return fmt.Errorf("claim overdue reminders: %w", err)
	}

	claims := make([]claim, 0, len(rows))
	for _, row := range rows {
		claims = append(claims, claim{appointmentID: row.ID, userID: row.UserID, claimedAt: row.OverdueRemindedAt})
	}

	return j.send(ctx, notify.KindAppointmentReminder, claims, j.releaseReminder)
}

func (j *Job) send(ctx context.Context, kind notify.Kind, claims []claim, release releaseFunc) error {
	var releaseErrs []error
	for _, c := range claims {
		sendErr := j.notifier.Send(ctx, notify.Notification{Kind: kind, UserID: c.userID, AppointmentID: c.appointmentID})
		if sendErr == nil {
			continue
		}

		slog.WarnContext(ctx, "overdue notification failed",
			slog.String("kind", string(kind)), slog.String("appointment_id", c.appointmentID.String()), slog.Any("error", sendErr))
		if err := release(context.WithoutCancel(ctx), c); err != nil {
			releaseErrs = append(releaseErrs, err)
		}
	}

	return errors.Join(releaseErrs...)
}

func (j *Job) releaseOverdue(ctx context.Context, c claim) error {
	_, err := j.queries.ReleaseOverdueClaim(ctx, db.ReleaseOverdueClaimParams{ID: c.appointmentID, ClaimedAt: c.claimedAt})
	if err != nil {
		return fmt.Errorf("release overdue claim: %w", err)
	}

	return nil
}

func (j *Job) releaseReminder(ctx context.Context, c claim) error {
	_, err := j.queries.ReleaseReminderClaim(ctx, db.ReleaseReminderClaimParams{ID: c.appointmentID, ClaimedAt: c.claimedAt})
	if err != nil {
		return fmt.Errorf("release reminder claim: %w", err)
	}

	return nil
}
