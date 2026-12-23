package overdue_test

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"log/slog"
	"sync"
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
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
)

var errSend = errors.New("send failed")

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

type logOutput struct {
	buffer bytes.Buffer
}

func (o *logOutput) notifier() notify.Notifier {
	return notify.NewLog(slog.New(slog.NewJSONHandler(&o.buffer, nil)))
}

func (o *logOutput) count(t *testing.T, appointmentID uuid.UUID) int {
	t.Helper()
	count := 0
	for _, line := range bytes.Split(o.buffer.Bytes(), []byte("\n")) {
		if len(line) == 0 {
			continue
		}
		var entry map[string]any
		require.NoError(t, json.Unmarshal(line, &entry))
		if entry[kindAttr] == string(notify.KindAppointmentOverdue) && entry[appointmentIDAttr] == appointmentID.String() {
			count++
		}
	}

	return count
}

func TestRunOnce(t *testing.T) {
	e := newEnv(t)

	t.Run("notifies an overdue appointment once", func(t *testing.T) {
		id := e.createAppointment(t, -startedAgo, -endedAgo, statusScheduled)
		output := &logOutput{}
		job := overdue.NewJob(e.queries, output.notifier(), time.Minute)

		require.NoError(t, job.RunOnce(t.Context()))
		require.NoError(t, job.RunOnce(t.Context()))

		assert.Equal(t, 1, output.count(t, id))
		assert.NotNil(t, e.overdueNotifiedAt(t, id))
	})

	t.Run("two concurrent runs send exactly one notification", func(t *testing.T) {
		id := e.createAppointment(t, -startedAgo, -endedAgo, statusScheduled)
		output := &logOutput{}
		job := overdue.NewJob(e.queries, output.notifier(), time.Minute)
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
		job := overdue.NewJob(e.queries, output.notifier(), time.Minute)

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
		failing := overdue.NewJob(e.queries, notifier, time.Minute)

		require.NoError(t, failing.RunOnce(t.Context()))
		assert.Nil(t, e.overdueNotifiedAt(t, id))

		output := &logOutput{}
		require.NoError(t, overdue.NewJob(e.queries, output.notifier(), time.Minute).RunOnce(t.Context()))
		assert.Equal(t, 1, output.count(t, id))
	})
}

func TestRun(t *testing.T) {
	e := newEnv(t)

	t.Run("notifies on a tick and stops when the context is cancelled", func(t *testing.T) {
		const tick = 10 * time.Millisecond
		id := e.createAppointment(t, -startedAgo, -endedAgo, statusScheduled)
		output := &logOutput{}
		job := overdue.NewJob(e.queries, output.notifier(), tick)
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
