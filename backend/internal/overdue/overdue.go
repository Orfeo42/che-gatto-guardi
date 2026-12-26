package overdue

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"time"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/notify"
)

const (
	maxAttempts   = 10
	firstRetry    = time.Minute
	longestRetry  = time.Hour
	backoffFactor = 2

	sendTimeout = time.Minute
	saveTimeout = 10 * time.Second
)

// A claim must not expire during its own send: this does not compile unless claimLease is longer.
const _ = uint64(claimLease - sendTimeout - saveTimeout - 1)

var errInterrupted = errors.New("the last attempt was interrupted")

type Job struct {
	store    Store
	notifier notify.Notifier
	interval time.Duration
	logger   *slog.Logger
}

type JobParams struct {
	Store    Store
	Notifier notify.Notifier
	Interval time.Duration
	Logger   *slog.Logger
}

func NewJob(params JobParams) *Job {
	return &Job{store: params.Store, notifier: params.Notifier, interval: params.Interval, logger: params.Logger}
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
				j.logger.WarnContext(ctx, "overdue check failed", slog.Any("error", err))
			}
		}
	}
}

// RunOnce claims and sends one notification at a time until none is due.
func (j *Job) RunOnce(ctx context.Context) error {
	var failures []error
	for {
		claim, err := j.store.Claim(ctx)
		if errors.Is(err, ErrNothingDue) {
			return errors.Join(failures...)
		}
		if err != nil {
			return errors.Join(append(failures, fmt.Errorf("claim overdue notification: %w", err))...)
		}
		if err = j.process(ctx, claim); err != nil {
			failures = append(failures, err)
		}
	}
}

func (j *Job) process(ctx context.Context, claim Claim) error {
	if claim.Attempt > maxAttempts {
		return j.giveUp(ctx, claim, errInterrupted)
	}

	sendErr := j.send(ctx, claim)
	if sendErr == nil {
		return j.complete(ctx, claim)
	}
	if ctx.Err() != nil {
		// The API is stopping: the claim expires and the next process tries again.
		return fmt.Errorf("send overdue notification: %w", sendErr)
	}
	if claim.Attempt == maxAttempts {
		return j.giveUp(ctx, claim, sendErr)
	}

	return j.retry(ctx, claim, sendErr)
}

func (j *Job) send(ctx context.Context, claim Claim) error {
	sendCtx, cancel := context.WithTimeout(ctx, sendTimeout)
	defer cancel()

	return j.notifier.Send(sendCtx, claim.Notification)
}

func (j *Job) complete(ctx context.Context, claim Claim) error {
	saveCtx, cancel := context.WithTimeout(context.WithoutCancel(ctx), saveTimeout)
	defer cancel()

	return j.store.Complete(saveCtx, claim)
}

func (j *Job) retry(ctx context.Context, claim Claim, sendErr error) error {
	delay := retryDelay(claim.Attempt)
	j.logger.LogAttrs(ctx, notify.FailureLevel(sendErr), "overdue notification failed",
		append(logAttrs(claim, sendErr), slog.Duration("retry_in", delay))...)

	return j.store.Retry(ctx, claim, delay)
}

func (j *Job) giveUp(ctx context.Context, claim Claim, cause error) error {
	valid, err := j.store.GiveUp(ctx, claim)
	if err != nil {
		return err
	}
	if valid {
		j.logger.LogAttrs(ctx, slog.LevelError, "overdue notification given up", logAttrs(claim, cause)...)
	}

	return nil
}

func logAttrs(claim Claim, err error) []slog.Attr {
	return []slog.Attr{
		slog.String("kind", string(claim.Kind)),
		slog.String("appointment_id", claim.AppointmentID.String()),
		slog.Int("attempt", int(claim.Attempt)),
		slog.Any("error", err),
	}
}

// retryDelay doubles after every failed attempt, up to longestRetry.
func retryDelay(failedAttempts int32) time.Duration {
	delay := firstRetry
	for range failedAttempts - 1 {
		delay = min(delay*backoffFactor, longestRetry)
	}

	return delay
}
