package overdue_test

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"log/slog"
	"testing"
	"testing/synctest"
	"time"

	"github.com/google/uuid"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/notify"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/notify/notifymock"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/overdue"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/overdue/overduemock"
)

const (
	maxAttempts  = 10
	longestSend  = time.Minute
	retryMessage = "overdue notification failed"
	giveUpMsg    = "overdue notification given up"
)

var (
	errSend  = errors.New("send failed")
	errStore = errors.New("store failed")
)

type logLine struct {
	Level         string `json:"level"`
	Message       string `json:"msg"`
	Kind          string `json:"kind"`
	AppointmentID string `json:"appointment_id"`
	Error         string `json:"error"`
}

func readLogs(t *testing.T, logs *bytes.Buffer) []logLine {
	t.Helper()
	var lines []logLine
	decoder := json.NewDecoder(bytes.NewReader(logs.Bytes()))
	for decoder.More() {
		var line logLine
		require.NoError(t, decoder.Decode(&line))
		lines = append(lines, line)
	}

	return lines
}

func newLogger() (*slog.Logger, *bytes.Buffer) {
	logs := &bytes.Buffer{}

	return slog.New(slog.NewJSONHandler(logs, nil)), logs
}

func newClaim(attempt int32) overdue.Claim {
	return overdue.Claim{
		Notification: notify.Notification{ID: uuid.New(), Kind: notify.KindAppointmentOverdue, UserID: uuid.New(), AppointmentID: uuid.New()},
		Attempt:      attempt,
	}
}

// newMockStore hands out the claims in order and then has nothing due.
func newMockStore(claims ...overdue.Claim) *overduemock.MockStore {
	return &overduemock.MockStore{
		ClaimFunc: func(context.Context) (overdue.Claim, error) {
			if len(claims) == 0 {
				return overdue.Claim{}, overdue.ErrNothingDue
			}
			next := claims[0]
			claims = claims[1:]

			return next, nil
		},
		CompleteFunc: func(context.Context, overdue.Claim) error { return nil },
		RetryFunc:    func(context.Context, overdue.Claim, time.Duration) error { return nil },
		GiveUpFunc:   func(context.Context, overdue.Claim) (bool, error) { return true, nil },
	}
}

func newNotifier(err error) *notifymock.MockNotifier {
	return &notifymock.MockNotifier{SendFunc: func(context.Context, notify.Notification) error { return err }}
}

func newUnitJob(store overdue.Store, notifier notify.Notifier) (*overdue.Job, *bytes.Buffer) {
	logger, logs := newLogger()

	return overdue.NewJob(overdue.JobParams{Store: store, Notifier: notifier, Interval: time.Minute, Logger: logger}), logs
}

func TestJobCompletesSentNotifications(t *testing.T) {
	first, second := newClaim(1), newClaim(1)
	store, notifier := newMockStore(first, second), newNotifier(nil)
	job, logs := newUnitJob(store, notifier)

	require.NoError(t, job.RunOnce(t.Context()))

	require.Len(t, notifier.SendCalls(), 2)
	assert.Equal(t, first.Notification, notifier.SendCalls()[0].N)
	assert.Equal(t, second.Notification, notifier.SendCalls()[1].N)
	require.Len(t, store.CompleteCalls(), 2)
	assert.Equal(t, first, store.CompleteCalls()[0].Claim)
	assert.Empty(t, store.RetryCalls())
	assert.Empty(t, logs.String())
}

func TestJobRetriesWithBackoff(t *testing.T) {
	minutes := []time.Duration{1, 2, 4, 8, 16, 32, 60, 60, 60}
	require.Len(t, minutes, maxAttempts-1)
	for i, want := range minutes {
		claim := newClaim(int32(i) + 1)
		store := newMockStore(claim)
		job, logs := newUnitJob(store, newNotifier(errSend))

		require.NoError(t, job.RunOnce(t.Context()))

		require.Len(t, store.RetryCalls(), 1)
		assert.Equal(t, claim, store.RetryCalls()[0].Claim)
		assert.Equal(t, want*time.Minute, store.RetryCalls()[0].Delay)
		assert.Empty(t, store.GiveUpCalls())
		assert.Empty(t, store.CompleteCalls())
		assert.Equal(t, []logLine{{
			Level: "WARN", Message: retryMessage, Kind: "appointment_overdue", AppointmentID: claim.AppointmentID.String(), Error: errSend.Error(),
		}}, readLogs(t, logs))
	}
}

func TestJobGivesUp(t *testing.T) {
	t.Run("after the last failed attempt, with one error", func(t *testing.T) {
		claim := newClaim(maxAttempts)
		store := newMockStore(claim)
		job, logs := newUnitJob(store, newNotifier(errSend))

		require.NoError(t, job.RunOnce(t.Context()))

		require.Len(t, store.GiveUpCalls(), 1)
		assert.Equal(t, claim, store.GiveUpCalls()[0].Claim)
		assert.Empty(t, store.RetryCalls())
		assert.Equal(t, []logLine{{
			Level: "ERROR", Message: giveUpMsg, Kind: "appointment_overdue", AppointmentID: claim.AppointmentID.String(), Error: errSend.Error(),
		}}, readLogs(t, logs))
	})

	t.Run("without sending again when the last attempt was interrupted", func(t *testing.T) {
		store, notifier := newMockStore(newClaim(maxAttempts+1)), newNotifier(nil)
		job, logs := newUnitJob(store, notifier)

		require.NoError(t, job.RunOnce(t.Context()))

		assert.Empty(t, notifier.SendCalls())
		assert.Len(t, store.GiveUpCalls(), 1)
		lines := readLogs(t, logs)
		require.Len(t, lines, 1)
		assert.Equal(t, giveUpMsg, lines[0].Message)
	})

	t.Run("silently when the appointment changed in the meantime", func(t *testing.T) {
		store := newMockStore(newClaim(maxAttempts))
		store.GiveUpFunc = func(context.Context, overdue.Claim) (bool, error) { return false, nil }
		job, logs := newUnitJob(store, newNotifier(errSend))

		require.NoError(t, job.RunOnce(t.Context()))

		assert.Empty(t, logs.String())
	})
}

func TestJobLogsConfigurationErrorsAsErrors(t *testing.T) {
	job, logs := newUnitJob(newMockStore(newClaim(1)), newNotifier(errors.Join(errSend, notify.ErrConfiguration)))

	require.NoError(t, job.RunOnce(t.Context()))

	lines := readLogs(t, logs)
	require.Len(t, lines, 1)
	assert.Equal(t, "ERROR", lines[0].Level)
	assert.Equal(t, retryMessage, lines[0].Message)
}

func TestJobDuringShutdown(t *testing.T) {
	for _, attempt := range []int32{1, maxAttempts} {
		t.Run("an interrupted send is left to its claim", func(t *testing.T) {
			ctx, cancel := context.WithCancel(t.Context())
			defer cancel()
			store := newMockStore(newClaim(attempt))
			job, _ := newUnitJob(store, &notifymock.MockNotifier{SendFunc: func(sendCtx context.Context, _ notify.Notification) error {
				cancel()

				return sendCtx.Err()
			}})

			require.ErrorIs(t, job.RunOnce(ctx), context.Canceled)

			assert.Empty(t, store.RetryCalls())
			assert.Empty(t, store.GiveUpCalls())
			assert.Empty(t, store.CompleteCalls())
		})
	}

	t.Run("a finished send is still saved", func(t *testing.T) {
		ctx, cancel := context.WithCancel(t.Context())
		defer cancel()
		store := newMockStore(newClaim(1))
		store.CompleteFunc = func(saveCtx context.Context, _ overdue.Claim) error { return saveCtx.Err() }
		job, _ := newUnitJob(store, &notifymock.MockNotifier{SendFunc: func(context.Context, notify.Notification) error {
			cancel()

			return nil
		}})

		require.NoError(t, job.RunOnce(ctx))
		assert.Len(t, store.CompleteCalls(), 1)
	})
}

func TestJobStoreFailures(t *testing.T) {
	t.Run("a result that cannot be saved does not stop the next notification", func(t *testing.T) {
		store, notifier := newMockStore(newClaim(1), newClaim(1)), newNotifier(nil)
		store.CompleteFunc = func(context.Context, overdue.Claim) error { return errStore }
		job, _ := newUnitJob(store, notifier)

		require.ErrorIs(t, job.RunOnce(t.Context()), errStore)
		assert.Len(t, notifier.SendCalls(), 2)
	})

	t.Run("a failed claim ends the run", func(t *testing.T) {
		store, notifier := newMockStore(), newNotifier(nil)
		store.ClaimFunc = func(context.Context) (overdue.Claim, error) { return overdue.Claim{}, errStore }
		job, _ := newUnitJob(store, notifier)

		require.ErrorIs(t, job.RunOnce(t.Context()), errStore)
		assert.Empty(t, notifier.SendCalls())
	})
}

func TestJobStopsASendThatHangs(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		store := newMockStore(newClaim(1))
		job, _ := newUnitJob(store, &notifymock.MockNotifier{SendFunc: func(ctx context.Context, _ notify.Notification) error {
			<-ctx.Done()

			return ctx.Err()
		}})
		start := time.Now()

		require.NoError(t, job.RunOnce(t.Context()))

		assert.Equal(t, longestSend, time.Since(start))
		assert.Len(t, store.RetryCalls(), 1)
	})
}

func TestJobRun(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		store := newMockStore()
		job, _ := newUnitJob(store, newNotifier(nil))
		ctx, cancel := context.WithCancel(t.Context())
		done := make(chan struct{})
		go func() {
			job.Run(ctx)
			close(done)
		}()

		time.Sleep(2*time.Minute + time.Second)
		cancel()
		<-done

		assert.Len(t, store.ClaimCalls(), 2)
	})
}
