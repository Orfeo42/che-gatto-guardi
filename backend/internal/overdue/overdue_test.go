package overdue_test

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"log/slog"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db/dbmock"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/notify"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/notify/notifymock"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/overdue"
)

const (
	serviceDefaultPrice = 500
	serviceCurrency     = "EUR"

	namePrefix        = "test-overdue"
	emailValue        = "overdue@example.com"
	roleValue         = "sitter"
	pricingValue      = "hourly"
	statusScheduled   = "scheduled"
	statusCancelled   = "cancelled"
	statusDone        = "done"
	concurrentRuns    = 2
	endedAgo          = time.Hour
	startedAgo        = 2 * time.Hour
	endsIn            = time.Hour
	startedBefore     = time.Hour
	kindAttr          = "kind"
	appointmentIDAttr = "appointment_id"
	reminderDelay     = 2 * time.Hour
	beforeDelay       = reminderDelay - time.Minute
	afterDelay        = reminderDelay + time.Minute
	claimOverdueName  = "ClaimOverdueAppointments"
	claimReminderName = "ClaimOverdueReminders"
)

var (
	errSend  = errors.New("send failed")
	errClaim = errors.New("claim failed")
)

type env struct {
	pool      *pgxpool.Pool
	queries   *db.Queries
	userID    uuid.UUID
	serviceID uuid.UUID
}

func newEnv(t *testing.T) env {
	t.Helper()
	if testing.Short() {
		t.Skip("integration test needs Postgres")
	}

	pool, err := pgxpool.New(t.Context(), "")
	require.NoError(t, err)
	t.Cleanup(pool.Close)

	e := env{pool: pool, queries: db.New(pool), userID: uuid.New(), serviceID: uuid.New()}
	e.exec(t, "INSERT INTO users (id, oidc_subject, name, email, role) VALUES (@id, @subject, @name, @email, @role)",
		pgx.NamedArgs{"id": e.userID, "subject": namePrefix + "-" + e.userID.String(), "name": namePrefix, "email": emailValue, "role": roleValue})
	t.Cleanup(func() { e.exec(t, "DELETE FROM users WHERE id = @id", pgx.NamedArgs{"id": e.userID}) })
	e.exec(t, "INSERT INTO services (id, name, pricing, default_price, currency) VALUES (@id, @name, @pricing, @default_price, @currency)",
		pgx.NamedArgs{"id": e.serviceID, "name": namePrefix + "-" + e.serviceID.String(), "pricing": pricingValue, "default_price": serviceDefaultPrice, "currency": serviceCurrency})
	t.Cleanup(func() { e.exec(t, "DELETE FROM services WHERE id = @id", pgx.NamedArgs{"id": e.serviceID}) })

	return e
}

func (e env) exec(t *testing.T, sql string, args pgx.NamedArgs) {
	t.Helper()
	_, err := e.pool.Exec(context.WithoutCancel(t.Context()), sql, args)
	require.NoError(t, err)
}

func (e env) createAppointment(t *testing.T, startOffset, endOffset time.Duration, status string) uuid.UUID {
	t.Helper()
	id := uuid.New()
	now := time.Now()
	e.exec(t, `INSERT INTO appointments (id, start_at, end_at, service_id, user_id, status, done_at, done_by)
		VALUES (@id, @start_at, @end_at, @service_id, @user_id, @status::appointment_status,
		CASE WHEN @status = 'done' THEN now() END, CASE WHEN @status = 'done' THEN @user_id::uuid END)`,
		pgx.NamedArgs{
			"id": id, "start_at": now.Add(startOffset), "end_at": now.Add(endOffset),
			"service_id": e.serviceID, "user_id": e.userID, "status": status,
		})
	t.Cleanup(func() { e.exec(t, "DELETE FROM appointments WHERE id = @id", pgx.NamedArgs{"id": id}) })

	return id
}

func (e env) overdueNotifiedAt(t *testing.T, id uuid.UUID) *time.Time {
	t.Helper()
	var notifiedAt *time.Time
	require.NoError(t, e.pool.QueryRow(t.Context(), "SELECT overdue_notified_at FROM appointments WHERE id = @id",
		pgx.NamedArgs{"id": id}).Scan(&notifiedAt))

	return notifiedAt
}

func (e env) createNotified(t *testing.T, notifiedAgo time.Duration, status string) uuid.UUID {
	t.Helper()
	id := e.createAppointment(t, -notifiedAgo-startedAgo, -notifiedAgo-endedAgo, status)
	e.exec(t, "UPDATE appointments SET overdue_notified_at = @notified_at WHERE id = @id",
		pgx.NamedArgs{"id": id, "notified_at": time.Now().Add(-notifiedAgo)})

	return id
}

func (e env) overdueRemindedAt(t *testing.T, id uuid.UUID) *time.Time {
	t.Helper()
	var remindedAt *time.Time
	require.NoError(t, e.pool.QueryRow(t.Context(), "SELECT overdue_reminded_at FROM appointments WHERE id = @id",
		pgx.NamedArgs{"id": id}).Scan(&remindedAt))

	return remindedAt
}

type logOutput struct {
	buffer bytes.Buffer
}

func (o *logOutput) notifier() notify.Notifier {
	return notify.NewLog(slog.New(slog.NewJSONHandler(&o.buffer, nil)))
}

func (o *logOutput) count(t *testing.T, appointmentID uuid.UUID) int {
	t.Helper()

	return o.countKind(t, notify.KindAppointmentOverdue, appointmentID)
}

func (o *logOutput) countKind(t *testing.T, kind notify.Kind, appointmentID uuid.UUID) int {
	t.Helper()
	count := 0
	for _, line := range bytes.Split(o.buffer.Bytes(), []byte("\n")) {
		if len(line) == 0 {
			continue
		}
		var entry map[string]any
		require.NoError(t, json.Unmarshal(line, &entry))
		if entry[kindAttr] == string(kind) && entry[appointmentIDAttr] == appointmentID.String() {
			count++
		}
	}

	return count
}

func newJob(queries *db.Queries, notifier notify.Notifier, interval time.Duration) *overdue.Job {
	return overdue.NewJob(overdue.JobParams{Queries: queries, Notifier: notifier, Interval: interval, ReminderDelay: reminderDelay})
}

func TestRunOnce(t *testing.T) {
	e := newEnv(t)

	t.Run("notifies an overdue appointment once", func(t *testing.T) {
		id := e.createAppointment(t, -startedAgo, -endedAgo, statusScheduled)
		output := &logOutput{}
		job := newJob(e.queries, output.notifier(), time.Minute)

		require.NoError(t, job.RunOnce(t.Context()))
		require.NoError(t, job.RunOnce(t.Context()))

		assert.Equal(t, 1, output.count(t, id))
		assert.NotNil(t, e.overdueNotifiedAt(t, id))
	})

	t.Run("two concurrent runs send exactly one notification", func(t *testing.T) {
		id := e.createAppointment(t, -startedAgo, -endedAgo, statusScheduled)
		output := &logOutput{}
		job := newJob(e.queries, output.notifier(), time.Minute)
		start := make(chan struct{})
		errs := make(chan error, concurrentRuns)
		var wg sync.WaitGroup
		for range concurrentRuns {
			wg.Go(func() {
				<-start
				errs <- job.RunOnce(context.WithoutCancel(t.Context()))
			})
		}

		close(start)
		wg.Wait()
		close(errs)

		for err := range errs {
			require.NoError(t, err)
		}
		assert.Equal(t, 1, output.count(t, id))
	})

	t.Run("skips appointments that are not overdue", func(t *testing.T) {
		running := e.createAppointment(t, -startedBefore, endsIn, statusScheduled)
		done := e.createAppointment(t, -startedAgo, -endedAgo, statusDone)
		cancelled := e.createAppointment(t, -startedAgo, -endedAgo, statusCancelled)
		output := &logOutput{}
		job := newJob(e.queries, output.notifier(), time.Minute)

		require.NoError(t, job.RunOnce(t.Context()))

		assert.Zero(t, output.count(t, running))
		assert.Zero(t, output.count(t, done))
		assert.Zero(t, output.count(t, cancelled))
		assert.Nil(t, e.overdueNotifiedAt(t, running))
	})

	t.Run("releases the claim when sending fails so the next run retries", func(t *testing.T) {
		id := e.createAppointment(t, -startedAgo, -endedAgo, statusScheduled)
		notifier := &notifymock.MockNotifier{SendFunc: func(_ context.Context, n notify.Notification) error {
			if n.AppointmentID == id {
				return errSend
			}

			return nil
		}}
		failing := newJob(e.queries, notifier, time.Minute)

		require.NoError(t, failing.RunOnce(t.Context()))
		assert.Nil(t, e.overdueNotifiedAt(t, id))

		output := &logOutput{}
		require.NoError(t, newJob(e.queries, output.notifier(), time.Minute).RunOnce(t.Context()))
		assert.Equal(t, 1, output.count(t, id))
	})
}

func TestRunOnceReminder(t *testing.T) {
	e := newEnv(t)
	run := func(t *testing.T, notifier notify.Notifier) {
		t.Helper()
		require.NoError(t, newJob(e.queries, notifier, time.Minute).RunOnce(t.Context()))
	}

	t.Run("reminds exactly once after the delay", func(t *testing.T) {
		id := e.createNotified(t, afterDelay, statusScheduled)
		output := &logOutput{}

		run(t, output.notifier())
		run(t, output.notifier())

		assert.Equal(t, 1, output.countKind(t, notify.KindAppointmentReminder, id))
		assert.Zero(t, output.count(t, id))
		assert.NotNil(t, e.overdueRemindedAt(t, id))
	})

	t.Run("does not remind before the delay", func(t *testing.T) {
		waiting := e.createNotified(t, beforeDelay, statusScheduled)
		fresh := e.createAppointment(t, -afterDelay-startedAgo, -afterDelay, statusScheduled)
		output := &logOutput{}

		run(t, output.notifier())

		assert.Zero(t, output.countKind(t, notify.KindAppointmentReminder, waiting))
		assert.Nil(t, e.overdueRemindedAt(t, waiting))
		assert.Equal(t, 1, output.count(t, fresh))
		assert.Zero(t, output.countKind(t, notify.KindAppointmentReminder, fresh))
	})

	t.Run("does not remind about a closed appointment", func(t *testing.T) {
		done := e.createNotified(t, afterDelay, statusDone)
		cancelled := e.createNotified(t, afterDelay, statusCancelled)
		output := &logOutput{}

		run(t, output.notifier())

		assert.Zero(t, output.countKind(t, notify.KindAppointmentReminder, done))
		assert.Zero(t, output.countKind(t, notify.KindAppointmentReminder, cancelled))
	})

	t.Run("two concurrent runs send exactly one reminder", func(t *testing.T) {
		id := e.createNotified(t, afterDelay, statusScheduled)
		output := &logOutput{}
		job := newJob(e.queries, output.notifier(), time.Minute)
		start := make(chan struct{})
		errs := make(chan error, concurrentRuns)
		var wg sync.WaitGroup
		for range concurrentRuns {
			wg.Go(func() {
				<-start
				errs <- job.RunOnce(context.WithoutCancel(t.Context()))
			})
		}

		close(start)
		wg.Wait()
		close(errs)

		for err := range errs {
			require.NoError(t, err)
		}
		assert.Equal(t, 1, output.countKind(t, notify.KindAppointmentReminder, id))
	})

	t.Run("a failed reminder is released and retried, and the first notification stays sent", func(t *testing.T) {
		id := e.createNotified(t, afterDelay, statusScheduled)
		run(t, &notifymock.MockNotifier{SendFunc: func(context.Context, notify.Notification) error { return errSend }})
		assert.Nil(t, e.overdueRemindedAt(t, id))
		assert.NotNil(t, e.overdueNotifiedAt(t, id))

		output := &logOutput{}
		run(t, output.notifier())

		assert.Equal(t, 1, output.countKind(t, notify.KindAppointmentReminder, id))
	})

	t.Run("failing first notifications do not stop reminders", func(t *testing.T) {
		first := e.createAppointment(t, -startedAgo, -endedAgo, statusScheduled)
		second := e.createNotified(t, afterDelay, statusScheduled)
		run(t, &notifymock.MockNotifier{SendFunc: func(_ context.Context, n notify.Notification) error {
			if n.Kind == notify.KindAppointmentOverdue {
				return errSend
			}

			return nil
		}})

		assert.Nil(t, e.overdueNotifiedAt(t, first))
		assert.NotNil(t, e.overdueRemindedAt(t, second))
	})
}

func TestRunOnceRelease(t *testing.T) {
	e := newEnv(t)
	phases := []struct {
		kind      notify.Kind
		column    string
		create    func(t *testing.T) uuid.UUID
		claimedAt func(t *testing.T, id uuid.UUID) *time.Time
	}{
		{
			kind:   notify.KindAppointmentOverdue,
			column: "overdue_notified_at",
			create: func(t *testing.T) uuid.UUID {
				t.Helper()

				return e.createAppointment(t, -startedAgo, -endedAgo, statusScheduled)
			},
			claimedAt: e.overdueNotifiedAt,
		},
		{
			kind:   notify.KindAppointmentReminder,
			column: "overdue_reminded_at",
			create: func(t *testing.T) uuid.UUID {
				t.Helper()

				return e.createNotified(t, afterDelay, statusScheduled)
			},
			claimedAt: e.overdueRemindedAt,
		},
	}
	for _, phase := range phases {
		t.Run(string(phase.kind)+" is released when the context is cancelled during the send", func(t *testing.T) {
			id := phase.create(t)
			ctx, cancel := context.WithCancel(t.Context())
			defer cancel()
			var claimed *time.Time
			notifier := &notifymock.MockNotifier{SendFunc: func(ctx context.Context, n notify.Notification) error {
				if n.AppointmentID != id || n.Kind != phase.kind {
					return nil
				}
				claimed = phase.claimedAt(t, id)
				cancel()

				return ctx.Err()
			}}

			err := newJob(e.queries, notifier, time.Minute).RunOnce(ctx)

			if phase.kind == notify.KindAppointmentOverdue {
				require.ErrorIs(t, err, context.Canceled)
			} else {
				require.NoError(t, err)
			}
			assert.NotNil(t, claimed)
			assert.Nil(t, phase.claimedAt(t, id))
		})

		t.Run(string(phase.kind)+" release leaves a newer claim alone", func(t *testing.T) {
			id := phase.create(t)
			newer := time.Now().Add(time.Minute).Truncate(time.Second)
			notifier := &notifymock.MockNotifier{SendFunc: func(_ context.Context, n notify.Notification) error {
				if n.AppointmentID != id || n.Kind != phase.kind {
					return nil
				}
				e.exec(t, "UPDATE appointments SET "+phase.column+" = @newer WHERE id = @id", pgx.NamedArgs{"id": id, "newer": newer})

				return errSend
			}}

			require.NoError(t, newJob(e.queries, notifier, time.Minute).RunOnce(t.Context()))

			claimed := phase.claimedAt(t, id)
			require.NotNil(t, claimed)
			assert.True(t, newer.Equal(*claimed))
		})
	}
}

func TestRunOnceClaimFailures(t *testing.T) {
	for _, failing := range []string{claimOverdueName, claimReminderName} {
		t.Run(failing+" does not stop the other phase", func(t *testing.T) {
			dbtx := &dbmock.MockDBTX{QueryFunc: func(_ context.Context, sql string, _ ...any) (pgx.Rows, error) {
				if strings.Contains(sql, failing) {
					return nil, errClaim
				}

				return &dbmock.MockRows{
					NextFunc:  func() bool { return false },
					ErrFunc:   func() error { return nil },
					CloseFunc: func() {},
				}, nil
			}}

			err := newJob(db.New(dbtx), &notifymock.MockNotifier{}, time.Minute).RunOnce(t.Context())

			require.ErrorIs(t, err, errClaim)
			assert.Len(t, dbtx.QueryCalls(), 2)
		})
	}
}

func TestRun(t *testing.T) {
	e := newEnv(t)

	t.Run("notifies on a tick and stops when the context is cancelled", func(t *testing.T) {
		const tick = 10 * time.Millisecond
		id := e.createAppointment(t, -startedAgo, -endedAgo, statusScheduled)
		output := &logOutput{}
		job := newJob(e.queries, output.notifier(), tick)
		ctx, cancel := context.WithCancel(t.Context())
		done := make(chan struct{})
		go func() {
			job.Run(ctx)
			close(done)
		}()

		require.Eventually(t, func() bool { return e.overdueNotifiedAt(t, id) != nil }, 5*time.Second, tick)
		cancel()
		<-done

		assert.Equal(t, 1, output.count(t, id))
	})
}
