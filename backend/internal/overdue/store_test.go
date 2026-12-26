package overdue_test

import (
	"bytes"
	"context"
	"encoding/json"
	"io"
	"log/slog"
	"net/http"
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

	namePrefix       = "test-overdue"
	emailValue       = "overdue@example.com"
	roleValue        = "sitter"
	pricingValue     = "hourly"
	statusScheduled  = "scheduled"
	statusCancelled  = "cancelled"
	statusDone       = "done"
	endedAgo         = time.Hour
	startedAgo       = 2 * time.Hour
	reminderDelay    = 2 * time.Hour
	leaseTime        = 2 * time.Minute
	longestWait      = time.Hour
	alwaysFailing    = 100
	concurrentRuns   = 2
	manyAppointments = 20
	lockWait         = 5 * time.Second

	pc    = "pc"
	phone = "phone"
)

type env struct {
	pool      *pgxpool.Pool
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

	e := env{pool: pool, serviceID: uuid.New()}
	e.userID = e.createUser(t)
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

func (e env) createUser(t *testing.T) uuid.UUID {
	t.Helper()
	id := uuid.New()
	e.exec(t, "INSERT INTO users (id, oidc_subject, name, email, role) VALUES (@id, @subject, @name, @email, @role)",
		pgx.NamedArgs{"id": id, "subject": namePrefix + "-" + id.String(), "name": namePrefix, "email": emailValue, "role": roleValue})
	t.Cleanup(func() { e.exec(t, "DELETE FROM users WHERE id = @id", pgx.NamedArgs{"id": id}) })

	return id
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

func (e env) createOverdue(t *testing.T) uuid.UUID {
	t.Helper()

	return e.createAppointment(t, -startedAgo, -endedAgo, statusScheduled)
}

func (e env) register(t *testing.T, token string) {
	t.Helper()
	e.registerFor(t, e.userID, token)
}

func (e env) registerFor(t *testing.T, userID uuid.UUID, token string) {
	t.Helper()
	_, err := db.New(e.pool).RegisterDevice(t.Context(), db.RegisterDeviceParams{
		UserID: userID, Token: token, Platform: db.DevicePlatformWeb, Locale: db.DeviceLocaleIt,
	})
	require.NoError(t, err)
	t.Cleanup(func() { e.exec(t, "DELETE FROM devices WHERE token = @token", pgx.NamedArgs{"token": token}) })
}

// pass makes every saved time older, as if that much time had passed.
func (e env) pass(t *testing.T, elapsed time.Duration) {
	t.Helper()
	e.exec(t, `UPDATE appointment_notifications SET next_attempt_at = next_attempt_at - @elapsed::interval,
		delivered_at = delivered_at - @elapsed::interval, closed_at = closed_at - @elapsed::interval`, pgx.NamedArgs{"elapsed": elapsed})
}

func (e env) reset(t *testing.T, appointmentID uuid.UUID) {
	t.Helper()
	require.NoError(t, db.New(e.pool).ResetNotifications(t.Context(), appointmentID))
}

type state struct {
	Attempts  int32
	Wait      time.Duration
	Delivered bool
	Closed    bool
}

func (e env) state(t *testing.T, appointmentID uuid.UUID, kind notify.Kind) state {
	t.Helper()
	var found state
	require.NoError(t, e.pool.QueryRow(t.Context(), `SELECT attempts, next_attempt_at - now(), delivered_at IS NOT NULL, closed_at IS NOT NULL
		FROM appointment_notifications WHERE appointment_id = @id AND kind = @kind`,
		pgx.NamedArgs{"id": appointmentID, "kind": kind}).Scan(&found.Attempts, &found.Wait, &found.Delivered, &found.Closed))

	return found
}

func (e env) store() *overdue.DatabaseStore {
	return overdue.NewStore(e.pool, reminderDelay)
}

func (e env) run(t *testing.T, notifier notify.Notifier) []logLine {
	t.Helper()
	logger, logs := newLogger()
	job := overdue.NewJob(overdue.JobParams{Store: e.store(), Notifier: notifier, Interval: time.Minute, Logger: logger})
	require.NoError(t, job.RunOnce(context.WithoutCancel(t.Context())))

	return readLogs(t, logs)
}

type sent struct {
	kind notify.Kind
	id   uuid.UUID
}

// recorder answers with fail, when set, and remembers what was sent in order.
type recorder struct {
	fail func(n notify.Notification) error

	mu   sync.Mutex
	sent []sent
}

func (r *recorder) Send(_ context.Context, n notify.Notification) error {
	r.mu.Lock()
	r.sent = append(r.sent, sent{kind: n.Kind, id: n.AppointmentID})
	r.mu.Unlock()
	if r.fail == nil {
		return nil
	}

	return r.fail(n)
}

func (r *recorder) count(kind notify.Kind, id uuid.UUID) int {
	count := 0
	for _, entry := range r.sent {
		if entry == (sent{kind: kind, id: id}) {
			count++
		}
	}

	return count
}

func failAlways(notify.Notification) error { return errSend }

func TestRunNotifies(t *testing.T) {
	e := newEnv(t)

	t.Run("an overdue appointment once, then reminds once after the delay", func(t *testing.T) {
		id := e.createOverdue(t)
		notifier := &recorder{}

		e.run(t, notifier)
		e.run(t, notifier)
		assert.Equal(t, []sent{{notify.KindAppointmentOverdue, id}}, notifier.sent)

		e.pass(t, reminderDelay-time.Minute)
		e.run(t, notifier)
		assert.Len(t, notifier.sent, 1)

		e.pass(t, time.Minute)
		e.run(t, notifier)
		e.pass(t, reminderDelay)
		e.run(t, notifier)
		assert.Equal(t, []sent{{notify.KindAppointmentOverdue, id}, {notify.KindAppointmentReminder, id}}, notifier.sent)
	})

	t.Run("only scheduled appointments that have ended", func(t *testing.T) {
		e.createAppointment(t, -time.Hour, time.Hour, statusScheduled)
		e.createAppointment(t, -startedAgo, -endedAgo, statusDone)
		e.createAppointment(t, -startedAgo, -endedAgo, statusCancelled)
		notifier := &recorder{}

		e.run(t, notifier)

		assert.Empty(t, notifier.sent)
	})

	t.Run("no reminder for an appointment closed after the first notification", func(t *testing.T) {
		id := e.createOverdue(t)
		notifier := &recorder{}
		e.run(t, notifier)
		e.exec(t, "UPDATE appointments SET status = 'cancelled' WHERE id = @id", pgx.NamedArgs{"id": id})

		e.pass(t, reminderDelay)
		e.run(t, notifier)

		assert.Zero(t, notifier.count(notify.KindAppointmentReminder, id))
	})
}

func TestRunRetries(t *testing.T) {
	e := newEnv(t)

	t.Run("not before the wait is over", func(t *testing.T) {
		id := e.createOverdue(t)
		notifier := &recorder{fail: failAlways}

		e.run(t, notifier)
		e.pass(t, 59*time.Second)
		e.run(t, notifier)
		assert.Len(t, notifier.sent, 1)

		e.pass(t, time.Second)
		e.run(t, notifier)
		assert.Len(t, notifier.sent, 2)
		saved := e.state(t, id, notify.KindAppointmentOverdue)
		assert.EqualValues(t, 2, saved.Attempts)
		assert.InDelta(t, 2*time.Minute, saved.Wait, float64(10*time.Second))
	})

	t.Run("up to the limit, with one error and no reminder", func(t *testing.T) {
		id := e.createOverdue(t)
		notifier := &recorder{fail: failAlways}
		givenUp := 0
		for range 2 * maxAttempts {
			for _, line := range e.run(t, notifier) {
				if line.Message == giveUpMsg {
					givenUp++
				}
			}
			e.pass(t, longestWait)
		}
		e.pass(t, reminderDelay)
		e.run(t, notifier)

		assert.Equal(t, maxAttempts, notifier.count(notify.KindAppointmentOverdue, id))
		assert.Zero(t, notifier.count(notify.KindAppointmentReminder, id))
		assert.Equal(t, 1, givenUp)
		saved := e.state(t, id, notify.KindAppointmentOverdue)
		assert.True(t, saved.Closed)
		assert.False(t, saved.Delivered)
	})

	t.Run("a failed reminder has its own attempts", func(t *testing.T) {
		id := e.createOverdue(t)
		e.run(t, &recorder{})
		e.pass(t, reminderDelay)
		notifier := &recorder{fail: failAlways}
		for range 2 * maxAttempts {
			e.run(t, notifier)
			e.pass(t, longestWait)
		}

		assert.Equal(t, maxAttempts, notifier.count(notify.KindAppointmentReminder, id))
		assert.Zero(t, notifier.count(notify.KindAppointmentOverdue, id))
	})
}

func TestFailingAppointmentsDoNotBlockNewerOnes(t *testing.T) {
	kinds := map[notify.Kind]func(t *testing.T, e env){
		notify.KindAppointmentOverdue: func(*testing.T, env) {},
		notify.KindAppointmentReminder: func(t *testing.T, e env) {
			t.Helper()
			e.run(t, &recorder{})
			e.pass(t, reminderDelay)
		},
	}
	for kind, prepare := range kinds {
		t.Run(string(kind), func(t *testing.T) {
			e := newEnv(t)
			failing := map[uuid.UUID]bool{}
			for range alwaysFailing {
				failing[e.createAppointment(t, -4*time.Hour, -3*time.Hour, statusScheduled)] = true
			}
			prepare(t, e)
			fail := func(n notify.Notification) error {
				if failing[n.AppointmentID] {
					return errSend
				}

				return nil
			}
			newer := e.createOverdue(t)
			first := &recorder{fail: fail}

			e.run(t, first)

			assert.Len(t, first.sent, alwaysFailing+1)
			assert.Equal(t, 1, first.count(notify.KindAppointmentOverdue, newer))

			e.pass(t, longestWait)
			newest := e.createOverdue(t)
			second := &recorder{fail: fail}

			e.run(t, second)

			assert.Len(t, second.sent, alwaysFailing+1)
			assert.Equal(t, sent{notify.KindAppointmentOverdue, newest}, second.sent[0])
		})
	}
}

func TestKilledDuringASend(t *testing.T) {
	e := newEnv(t)
	first := e.createAppointment(t, -4*time.Hour, -3*time.Hour, statusScheduled)
	second := e.createOverdue(t)
	crashing := &notifymock.MockNotifier{SendFunc: func(context.Context, notify.Notification) error { panic("killed") }}
	assert.Panics(t, func() { e.run(t, crashing) })
	notifier := &recorder{}

	e.run(t, notifier)
	assert.Equal(t, []sent{{notify.KindAppointmentOverdue, second}}, notifier.sent, "only the claimed one waits")

	e.pass(t, leaseTime)
	e.run(t, notifier)
	assert.Equal(t, []sent{{notify.KindAppointmentOverdue, second}, {notify.KindAppointmentOverdue, first}}, notifier.sent)
}

func TestConcurrentRuns(t *testing.T) {
	e := newEnv(t)

	t.Run("send every notification once", func(t *testing.T) {
		var ids []uuid.UUID
		for range manyAppointments {
			ids = append(ids, e.createOverdue(t))
		}
		notifier := &recorder{}
		start := make(chan struct{})
		var wg sync.WaitGroup
		for range concurrentRuns {
			wg.Go(func() {
				<-start
				e.run(t, notifier)
			})
		}
		close(start)
		wg.Wait()

		assert.Len(t, notifier.sent, manyAppointments)
		for _, id := range ids {
			assert.Equal(t, 1, notifier.count(notify.KindAppointmentOverdue, id))
		}
	})

	t.Run("a run skips what another one is sending", func(t *testing.T) {
		id := e.createOverdue(t)
		other := &recorder{}
		notifier := &recorder{fail: func(notify.Notification) error {
			e.run(t, other)

			return nil
		}}

		e.run(t, notifier)

		assert.Equal(t, 1, notifier.count(notify.KindAppointmentOverdue, id))
		assert.Empty(t, other.sent)
	})
}

func TestChangesDuringASend(t *testing.T) {
	results := []struct {
		name    string
		attempt int32
		err     error
	}{
		{name: "successful", attempt: 1},
		{name: "failed", attempt: 1, err: errSend},
		{name: "last failed", attempt: maxAttempts, err: errSend},
	}
	for _, result := range results {
		save := func(t *testing.T, store *overdue.DatabaseStore, claim overdue.Claim) {
			t.Helper()
			switch {
			case result.err == nil:
				require.NoError(t, store.Complete(t.Context(), claim))
			case result.attempt == maxAttempts:
				valid, err := store.GiveUp(t.Context(), claim)
				require.NoError(t, err)
				assert.False(t, valid)
			default:
				require.NoError(t, store.Retry(t.Context(), claim, longestWait))
			}
		}

		t.Run("a "+result.name+" send does not touch the claim after a move", func(t *testing.T) {
			e := newEnv(t)
			id := e.createOverdue(t)
			stale, err := e.store().Claim(t.Context())
			require.NoError(t, err)
			e.reset(t, id)
			current, err := e.store().Claim(t.Context())
			require.NoError(t, err)
			require.Equal(t, stale.Attempt, current.Attempt)

			save(t, e.store(), stale)

			saved := e.state(t, id, notify.KindAppointmentOverdue)
			assert.False(t, saved.Closed)
			assert.LessOrEqual(t, saved.Wait, leaseTime)
		})

		t.Run("a "+result.name+" send does not touch a newer claim", func(t *testing.T) {
			e := newEnv(t)
			id := e.createOverdue(t)
			stale, err := e.store().Claim(t.Context())
			require.NoError(t, err)
			e.pass(t, leaseTime)
			current, err := e.store().Claim(t.Context())
			require.NoError(t, err)
			require.Equal(t, stale.ID, current.ID)

			save(t, e.store(), stale)

			saved := e.state(t, id, notify.KindAppointmentOverdue)
			assert.False(t, saved.Closed)
			assert.LessOrEqual(t, saved.Wait, leaseTime)
		})
	}

	t.Run("a failed send is not retried when the appointment was closed", func(t *testing.T) {
		e := newEnv(t)
		id := e.createOverdue(t)
		notifier := &recorder{fail: func(notify.Notification) error {
			e.exec(t, "UPDATE appointments SET status = 'cancelled' WHERE id = @id", pgx.NamedArgs{"id": id})

			return errSend
		}}

		e.run(t, notifier)
		e.pass(t, longestWait)
		e.run(t, notifier)

		assert.Len(t, notifier.sent, 1)
	})
}

func TestClaimSkipsALockedAppointment(t *testing.T) {
	e := newEnv(t)
	locked := e.createAppointment(t, -4*time.Hour, -3*time.Hour, statusScheduled)
	free := e.createOverdue(t)
	tx, err := e.pool.Begin(t.Context())
	require.NoError(t, err)
	defer func() { require.NoError(t, tx.Rollback(context.WithoutCancel(t.Context()))) }()
	_, err = tx.Exec(t.Context(), "SELECT id FROM appointments WHERE id = @id FOR UPDATE", pgx.NamedArgs{"id": locked})
	require.NoError(t, err)
	ctx, cancel := context.WithTimeout(t.Context(), lockWait)
	defer cancel()
	notifier := &recorder{}
	logger, _ := newLogger()
	job := overdue.NewJob(overdue.JobParams{Store: e.store(), Notifier: notifier, Interval: time.Minute, Logger: logger})

	require.NoError(t, job.RunOnce(ctx), "the claim waited for the lock")

	assert.Equal(t, []sent{{notify.KindAppointmentOverdue, free}}, notifier.sent)
}

func TestClaimSkipsADeviceDeletedMeanwhile(t *testing.T) {
	e := newEnv(t)
	e.register(t, pc)
	id := e.createOverdue(t)
	tx, err := e.pool.Begin(t.Context())
	require.NoError(t, err)
	defer func() { _ = tx.Rollback(context.WithoutCancel(t.Context())) }()
	_, err = tx.Exec(t.Context(), "DELETE FROM devices WHERE token = @token", pgx.NamedArgs{"token": pc})
	require.NoError(t, err)
	ctx, cancel := context.WithTimeout(t.Context(), lockWait)
	defer cancel()
	var claim overdue.Claim
	var claimErr error
	var wg sync.WaitGroup
	wg.Go(func() { claim, claimErr = e.store().Claim(ctx) })

	e.waitBlockedBy(t, tx.Conn().PgConn().PID())
	require.NoError(t, tx.Commit(t.Context()))
	wg.Wait()

	require.NoError(t, claimErr)
	assert.Equal(t, id, claim.AppointmentID)
}

// waitBlockedBy returns once another connection waits for a lock of the given one.
func (e env) waitBlockedBy(t *testing.T, pid uint32) {
	t.Helper()
	require.Eventually(t, func() bool {
		var blocked bool
		err := e.pool.QueryRow(t.Context(), "SELECT EXISTS (SELECT FROM pg_stat_activity WHERE @pid = ANY(pg_blocking_pids(pid)))",
			pgx.NamedArgs{"pid": int32(pid)}).Scan(&blocked)

		return err == nil && blocked
	}, lockWait, 10*time.Millisecond)
}

// staleDatabase returns first as the answer to the first read of each transaction, as if the row had changed just after it.
type staleDatabase struct {
	*pgxpool.Pool
	first *db.LockDueNotificationRow
}

type staleTx struct {
	pgx.Tx
	database *staleDatabase
}

func (d *staleDatabase) Begin(ctx context.Context) (pgx.Tx, error) {
	tx, err := d.Pool.Begin(ctx)

	return staleTx{Tx: tx, database: d}, err
}

func (tx staleTx) QueryRow(ctx context.Context, sql string, args ...any) pgx.Row {
	stale := tx.database.first
	if stale == nil {
		return tx.Tx.QueryRow(ctx, sql, args...)
	}
	tx.database.first = nil

	return &dbmock.MockRow{ScanFunc: func(dest ...any) error {
		appointmentID, _ := dest[0].(*uuid.UUID)
		userID, _ := dest[1].(*uuid.UUID)
		kind, _ := dest[2].(*db.NotificationKind)
		*appointmentID, *userID, *kind = stale.AppointmentID, stale.UserID, stale.Kind

		return nil
	}}
}

func TestClaimReadsAgainAfterTheLock(t *testing.T) {
	stale := func(e env, id uuid.UUID) *overdue.DatabaseStore {
		row := &db.LockDueNotificationRow{AppointmentID: id, UserID: uuid.New(), Kind: db.NotificationKindAppointmentReminder}

		return overdue.NewStore(&staleDatabase{Pool: e.pool, first: row}, reminderDelay)
	}

	t.Run("and uses the kind and user found then", func(t *testing.T) {
		e := newEnv(t)
		id := e.createOverdue(t)

		claim, err := stale(e, id).Claim(t.Context())

		require.NoError(t, err)
		assert.Equal(t, id, claim.AppointmentID)
		assert.Equal(t, notify.KindAppointmentOverdue, claim.Kind)
		assert.Equal(t, e.userID, claim.UserID)
	})

	t.Run("and goes on when that one is no longer due", func(t *testing.T) {
		e := newEnv(t)
		moved := e.createAppointment(t, time.Hour, 2*time.Hour, statusScheduled)
		id := e.createOverdue(t)

		claim, err := stale(e, moved).Claim(t.Context())

		require.NoError(t, err)
		assert.Equal(t, id, claim.AppointmentID)
	})
}

// fakeFCM accepts every message, except for the devices with another status.
type fakeFCM struct {
	mu       sync.Mutex
	statuses map[string]int
	received []string
}

func (f *fakeFCM) RoundTrip(request *http.Request) (*http.Response, error) {
	var body struct {
		Message struct {
			FID string `json:"fid"`
		} `json:"message"`
	}
	if err := json.NewDecoder(request.Body).Decode(&body); err != nil {
		return nil, err
	}

	f.mu.Lock()
	defer f.mu.Unlock()
	f.received = append(f.received, body.Message.FID)
	status, ok := f.statuses[body.Message.FID]
	if !ok {
		status = http.StatusOK
	}
	answer := `{}`
	if status == http.StatusNotFound {
		answer = `{"error":{"status":"NOT_FOUND","details":[{"@type":"type.googleapis.com/google.firebase.fcm.v1.FcmError","errorCode":"UNREGISTERED"}]}}`
	}

	return &http.Response{StatusCode: status, Body: io.NopCloser(bytes.NewBufferString(answer))}, nil
}

// take returns the devices reached since the last call.
func (f *fakeFCM) take() []string {
	received := f.received
	f.received = nil

	return received
}

func (e env) firebase(fcm *fakeFCM) *notify.Firebase {
	return notify.NewFirebase(notify.FirebaseParams{
		Store:    db.New(e.pool),
		Client:   &http.Client{Transport: fcm},
		Tokens:   &notifymock.MockAccessTokens{AccessTokenFunc: func(context.Context) (string, error) { return "token", nil }},
		BaseURL:  "https://fcm.example.com",
		Location: time.UTC,
		Timeout:  time.Second,
		Logger:   slog.New(slog.DiscardHandler),
	})
}

func TestDeliveryPerDevice(t *testing.T) {
	setup := func(t *testing.T, statuses map[string]int, devices ...string) (env, uuid.UUID, *fakeFCM, func()) {
		t.Helper()
		e := newEnv(t)
		for _, device := range devices {
			e.register(t, device)
		}
		fcm := &fakeFCM{statuses: statuses}
		notifier := e.firebase(fcm)

		return e, e.createOverdue(t), fcm, func() { e.run(t, notifier) }
	}
	phoneFails := func() map[string]int { return map[string]int{phone: http.StatusServiceUnavailable} }

	t.Run("a retry reaches only the missing device", func(t *testing.T) {
		e, id, fcm, run := setup(t, phoneFails(), pc, phone)
		run()
		assert.ElementsMatch(t, []string{pc, phone}, fcm.take())

		e.pass(t, time.Minute)
		run()
		assert.Equal(t, []string{phone}, fcm.take())

		delete(fcm.statuses, phone)
		e.pass(t, longestWait)
		run()
		assert.Equal(t, []string{phone}, fcm.take())
		assert.True(t, e.state(t, id, notify.KindAppointmentOverdue).Closed)

		e.pass(t, longestWait/2)
		run()
		assert.Empty(t, fcm.take())
	})

	t.Run("a device that accepted before a crash is not reached again", func(t *testing.T) {
		e, _, fcm, run := setup(t, nil, pc, phone)
		claim, err := e.store().Claim(t.Context())
		require.NoError(t, err)
		require.Error(t, e.firebase(&fakeFCM{statuses: phoneFails()}).Send(t.Context(), claim.Notification))
		e.pass(t, leaseTime)

		run()

		assert.Equal(t, []string{phone}, fcm.take())
	})

	t.Run("the reminder counts from the first delivery and ends the retries of the first notification", func(t *testing.T) {
		e, id, fcm, run := setup(t, phoneFails(), pc, phone)
		run()
		fcm.take()

		e.pass(t, reminderDelay)
		run()

		assert.ElementsMatch(t, []string{pc, phone}, fcm.take())
		assert.EqualValues(t, 1, e.state(t, id, notify.KindAppointmentOverdue).Attempts)
		assert.EqualValues(t, 1, e.state(t, id, notify.KindAppointmentReminder).Attempts)

		e.pass(t, longestWait)
		run()
		assert.Equal(t, []string{phone}, fcm.take())
		assert.EqualValues(t, 1, e.state(t, id, notify.KindAppointmentOverdue).Attempts)
	})

	t.Run("a late delivery to another device does not move the reminder", func(t *testing.T) {
		e, id, fcm, run := setup(t, phoneFails(), pc, phone)
		run()
		delete(fcm.statuses, phone)
		e.pass(t, longestWait)
		run()
		require.True(t, e.state(t, id, notify.KindAppointmentOverdue).Closed)
		fcm.take()

		e.pass(t, reminderDelay-longestWait)
		run()

		assert.ElementsMatch(t, []string{pc, phone}, fcm.take())
	})

	t.Run("without devices the first notification is handled and only the reminder arrives", func(t *testing.T) {
		e, _, fcm, run := setup(t, nil)
		run()
		e.register(t, pc)
		e.pass(t, longestWait)
		run()
		assert.Empty(t, fcm.take())

		e.pass(t, longestWait)
		run()
		assert.Equal(t, []string{pc}, fcm.take())
	})

	t.Run("a device registered after the first attempt gets only the reminder", func(t *testing.T) {
		e, _, fcm, run := setup(t, phoneFails(), phone)
		run()
		fcm.take()
		e.register(t, pc)
		delete(fcm.statuses, phone)
		e.pass(t, longestWait)
		run()
		assert.Equal(t, []string{phone}, fcm.take())

		e.pass(t, reminderDelay)
		run()
		assert.ElementsMatch(t, []string{pc, phone}, fcm.take())
	})

	t.Run("a device that no longer exists is not retried", func(t *testing.T) {
		e, id, fcm, run := setup(t, map[string]int{phone: http.StatusNotFound}, pc, phone)
		run()
		assert.ElementsMatch(t, []string{pc, phone}, fcm.take())
		assert.True(t, e.state(t, id, notify.KindAppointmentOverdue).Closed)

		e.pass(t, reminderDelay)
		run()
		assert.Equal(t, []string{pc}, fcm.take())
	})

	t.Run("a device that moved to another user is not retried", func(t *testing.T) {
		e, id, fcm, run := setup(t, phoneFails(), phone)
		run()
		fcm.take()
		e.registerFor(t, e.createUser(t), phone)
		e.pass(t, longestWait)

		run()

		assert.Empty(t, fcm.take())
		assert.True(t, e.state(t, id, notify.KindAppointmentOverdue).Closed)
	})

	t.Run("after a reset every device is reached again", func(t *testing.T) {
		e, id, fcm, run := setup(t, nil, pc, phone)
		run()
		fcm.take()
		e.reset(t, id)

		run()

		assert.ElementsMatch(t, []string{pc, phone}, fcm.take())
	})
}
