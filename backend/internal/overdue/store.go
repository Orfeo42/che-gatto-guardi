package overdue

import (
	"context"
	"errors"
	"fmt"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/notify"
)

// claimLease is how long a claimed notification stays reserved. When the process dies during the send,
// the notification is free again after it.
const claimLease = 2 * time.Minute

var (
	ErrNothingDue = errors.New("no notification is due")

	errNoLongerDue = errors.New("notification is no longer due")
)

// Claim is one attempt to send a notification. Its result is saved only if the notification still exists
// and was not claimed again: moving or reopening the appointment deletes it.
type Claim struct {
	notify.Notification
	Attempt int32
}

//go:generate go tool moq -rm -out overduemock/store_mock.go -pkg overduemock . Store:MockStore
type Store interface {
	// Claim reserves the next due notification, or returns ErrNothingDue.
	Claim(ctx context.Context) (Claim, error)
	Complete(ctx context.Context, claim Claim) error
	Retry(ctx context.Context, claim Claim, delay time.Duration) error
	// GiveUp reports whether the claim was still valid.
	GiveUp(ctx context.Context, claim Claim) (bool, error)
}

type Database interface {
	db.DBTX
	Begin(ctx context.Context) (pgx.Tx, error)
}

type DatabaseStore struct {
	database      Database
	queries       *db.Queries
	reminderDelay time.Duration
}

var _ Store = (*DatabaseStore)(nil)

func NewStore(database Database, reminderDelay time.Duration) *DatabaseStore {
	return &DatabaseStore{database: database, queries: db.New(database), reminderDelay: reminderDelay}
}

func (s *DatabaseStore) Claim(ctx context.Context) (Claim, error) {
	for {
		claim, err := s.claimNext(ctx)
		if !errors.Is(err, errNoLongerDue) {
			return claim, err
		}
	}
}

func (s *DatabaseStore) claimNext(ctx context.Context) (Claim, error) {
	tx, err := s.database.Begin(ctx)
	if err != nil {
		return Claim{}, fmt.Errorf("begin transaction: %w", err)
	}
	defer func() { _ = tx.Rollback(ctx) }()
	queries := db.New(tx)

	due, err := s.lockDue(ctx, queries)
	if err != nil {
		return Claim{}, err
	}
	claimed, err := queries.ClaimNotification(ctx, db.ClaimNotificationParams{
		AppointmentID: due.AppointmentID,
		Kind:          due.Kind,
		LeaseSeconds:  claimLease.Seconds(),
		UserID:        due.UserID,
	})
	if err != nil {
		return Claim{}, fmt.Errorf("claim notification: %w", err)
	}
	if err = tx.Commit(ctx); err != nil {
		return Claim{}, fmt.Errorf("commit transaction: %w", err)
	}

	return Claim{
		Notification: notify.Notification{ID: claimed.ID, Kind: notify.Kind(due.Kind), UserID: due.UserID, AppointmentID: due.AppointmentID},
		Attempt:      claimed.Attempts,
	}, nil
}

// lockDue reads twice: the appointment can change between the start of the first read and its lock,
// while the second one, with the lock held, sees the final state.
func (s *DatabaseStore) lockDue(ctx context.Context, queries *db.Queries) (db.LockDueNotificationRow, error) {
	params := db.LockDueNotificationParams{ReminderDelaySeconds: s.reminderDelay.Seconds()}
	found, err := queries.LockDueNotification(ctx, params)
	if errors.Is(err, pgx.ErrNoRows) {
		return db.LockDueNotificationRow{}, ErrNothingDue
	}
	if err != nil {
		return db.LockDueNotificationRow{}, fmt.Errorf("lock due notification: %w", err)
	}

	params.AppointmentID = uuid.NullUUID{UUID: found.AppointmentID, Valid: true}
	due, err := queries.LockDueNotification(ctx, params)
	if errors.Is(err, pgx.ErrNoRows) {
		return db.LockDueNotificationRow{}, errNoLongerDue
	}
	if err != nil {
		return db.LockDueNotificationRow{}, fmt.Errorf("read locked notification: %w", err)
	}

	return due, nil
}

func (s *DatabaseStore) Complete(ctx context.Context, claim Claim) error {
	if err := s.queries.CompleteNotification(ctx, db.CompleteNotificationParams{ID: claim.ID, Attempt: claim.Attempt}); err != nil {
		return fmt.Errorf("complete notification: %w", err)
	}

	return nil
}

func (s *DatabaseStore) Retry(ctx context.Context, claim Claim, delay time.Duration) error {
	err := s.queries.RetryNotification(ctx, db.RetryNotificationParams{ID: claim.ID, Attempt: claim.Attempt, DelaySeconds: delay.Seconds()})
	if err != nil {
		return fmt.Errorf("retry notification: %w", err)
	}

	return nil
}

func (s *DatabaseStore) GiveUp(ctx context.Context, claim Claim) (bool, error) {
	closed, err := s.queries.GiveUpNotification(ctx, db.GiveUpNotificationParams{ID: claim.ID, Attempt: claim.Attempt})
	if err != nil {
		return false, fmt.Errorf("give up notification: %w", err)
	}

	return closed > 0, nil
}
