package main

import (
	"context"
	"encoding/json"
	"net"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"testing"
	"time"

	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config/configtest"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db/dbtest"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/migrate"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/notify"
)

const (
	pollAttempts   = 50
	pollInterval   = 100 * time.Millisecond
	runStopTimeout = 5 * time.Second
	commandTimeout = time.Second
	healthPortEnv  = "HEALTH_PORT"
	apiPortEnv     = "API_PORT"
	dummyHost      = "localhost"
	dummyPort      = "5432"
	dummyS3Port    = "3900"
	dummyValue     = "dummy"
	localUserName  = "Local Admin"
	localUserEmail = "admin@example.com"

	binaryName     = "api"
	failureCode    = 1
	invalidPort    = "abc"
	insertCustomer = "INSERT INTO customers (name) VALUES ('Existing customer')"
)

func setDummyEnv(t *testing.T) {
	t.Helper()

	t.Setenv("POSTGRES_HOST", dummyHost)
	t.Setenv("POSTGRES_PORT", dummyPort)
	t.Setenv("POSTGRES_USER", dummyValue)
	t.Setenv("POSTGRES_PASSWORD", dummyValue)
	t.Setenv("POSTGRES_DB", dummyValue)
	t.Setenv("S3_HOST", dummyHost)
	t.Setenv("S3_PORT", dummyS3Port)
	t.Setenv("S3_REGION", dummyValue)
	t.Setenv("S3_ACCESS_KEY_ID", dummyValue)
	t.Setenv("S3_SECRET_ACCESS_KEY", dummyValue)
	t.Setenv("S3_BUCKET", dummyValue)
	t.Setenv("LOCAL_USER_NAME", localUserName)
	t.Setenv("LOCAL_USER_EMAIL", localUserEmail)
	configtest.ClearFirebaseEnv(t)
}

func setPostgresEnvFromLibpq(t *testing.T) {
	t.Helper()

	pg, err := pgconn.ParseConfig("")
	require.NoError(t, err)

	t.Setenv("POSTGRES_HOST", pg.Host)
	t.Setenv("POSTGRES_PORT", strconv.Itoa(int(pg.Port)))
	t.Setenv("POSTGRES_USER", pg.User)
	t.Setenv("POSTGRES_PASSWORD", pg.Password)
	t.Setenv("POSTGRES_DB", pg.Database)
	t.Setenv("S3_HOST", dummyHost)
	t.Setenv("S3_PORT", dummyS3Port)
	t.Setenv("S3_REGION", dummyValue)
	t.Setenv("S3_ACCESS_KEY_ID", dummyValue)
	t.Setenv("S3_SECRET_ACCESS_KEY", dummyValue)
	t.Setenv("S3_BUCKET", dummyValue)
	t.Setenv("LOCAL_USER_NAME", localUserName)
	t.Setenv("LOCAL_USER_EMAIL", localUserEmail)
	configtest.ClearFirebaseEnv(t)
}

func freePort(t *testing.T) int {
	t.Helper()

	ln, err := net.Listen("tcp", "127.0.0.1:0")
	require.NoError(t, err)
	addr, ok := ln.Addr().(*net.TCPAddr)
	require.True(t, ok)
	require.NoError(t, ln.Close())

	return addr.Port
}

func pollStatus(ctx context.Context, t *testing.T, url string) int {
	t.Helper()

	for range pollAttempts {
		req, err := http.NewRequestWithContext(ctx, http.MethodGet, url, nil)
		require.NoError(t, err)
		resp, err := http.DefaultClient.Do(req)
		if err == nil {
			require.NoError(t, resp.Body.Close())

			return resp.StatusCode
		}
		time.Sleep(pollInterval)
	}

	return 0
}

func TestRun(t *testing.T) {
	t.Run("serves healthz and stops on cancel", func(t *testing.T) {
		if testing.Short() {
			t.Skip("integration test needs Postgres")
		}
		setPostgresEnvFromLibpq(t)
		healthPort := strconv.Itoa(freePort(t))
		apiPort := strconv.Itoa(freePort(t))
		t.Setenv(healthPortEnv, healthPort)
		t.Setenv(apiPortEnv, apiPort)

		ctx, cancel := context.WithCancel(context.Background())
		defer cancel()

		done := make(chan error, 1)
		go func() {
			done <- run(ctx)
		}()

		assert.Equal(t, http.StatusOK, pollStatus(ctx, t, "http://127.0.0.1:"+healthPort+"/healthz"))

		meURL := "http://127.0.0.1:" + apiPort + "/api/v1/me"
		req, err := http.NewRequestWithContext(ctx, http.MethodGet, meURL, nil)
		require.NoError(t, err)
		resp, err := http.DefaultClient.Do(req)
		require.NoError(t, err)
		defer func() { assert.NoError(t, resp.Body.Close()) }()
		require.Equal(t, http.StatusOK, resp.StatusCode)
		var me api.User
		require.NoError(t, json.NewDecoder(resp.Body).Decode(&me))
		assert.Equal(t, localUserName, me.Name)
		assert.Equal(t, localUserEmail, me.Email)
		assert.Equal(t, api.UserRole("admin"), me.Role)

		cancel()
		select {
		case err := <-done:
			require.NoError(t, err)
		case <-time.After(runStopTimeout):
			require.FailNow(t, "run did not return after cancel")
		}
	})

	t.Run("invalid port returns value error", func(t *testing.T) {
		setDummyEnv(t)
		t.Setenv(healthPortEnv, "abc")

		err := run(context.Background())

		var valueErr *config.ValueError
		require.ErrorAs(t, err, &valueErr)
		require.ErrorIs(t, err, config.ErrInvalidHealthPort)
	})

	t.Run("port in use returns error", func(t *testing.T) {
		setDummyEnv(t)
		ln, err := net.Listen("tcp", ":0")
		require.NoError(t, err)
		defer func() { assert.NoError(t, ln.Close()) }()
		addr, ok := ln.Addr().(*net.TCPAddr)
		require.True(t, ok)
		t.Setenv(healthPortEnv, strconv.Itoa(addr.Port))

		err = run(context.Background())

		require.Error(t, err)
		var valueErr *config.ValueError
		assert.NotErrorAs(t, err, &valueErr)
	})
}

func TestNewNotifier(t *testing.T) {
	newConfig := func(t *testing.T) config.Config {
		t.Helper()
		cfg := config.Load()
		require.NoError(t, cfg.Validate())

		return cfg
	}

	t.Run("logs when firebase is not configured", func(t *testing.T) {
		setDummyEnv(t)

		assert.IsType(t, &notify.Log{}, newNotifier(newConfig(t), nil))
	})

	t.Run("sends through firebase when it is configured", func(t *testing.T) {
		setDummyEnv(t)
		account := configtest.NewServiceAccount(t, "https://token.example.com")
		key, err := json.Marshal(struct {
			config.ServiceAccount
			Type string `json:"type"`
		}{ServiceAccount: account, Type: "service_account"})
		require.NoError(t, err)
		t.Setenv("FIREBASE_SERVICE_ACCOUNT", string(key))
		t.Setenv("FIREBASE_PROJECT_ID", configtest.ProjectID)
		t.Setenv("FIREBASE_API_KEY", dummyValue)
		t.Setenv("FIREBASE_SENDER_ID", "123")
		t.Setenv("FIREBASE_WEB_APP_ID", dummyValue)
		t.Setenv("FIREBASE_WEB_VAPID_KEY", dummyValue)
		t.Setenv("FIREBASE_ANDROID_APP_ID", dummyValue)

		assert.IsType(t, &notify.Firebase{}, newNotifier(newConfig(t), nil))
	})
}

func TestDispatch(t *testing.T) {
	t.Run("no arguments serves", func(t *testing.T) {
		setDummyEnv(t)
		t.Setenv(healthPortEnv, "abc")

		_, err := dispatch(context.Background(), nil)

		require.ErrorIs(t, err, config.ErrInvalidHealthPort)
	})

	t.Run("unknown command returns error", func(t *testing.T) {
		_, err := dispatch(context.Background(), []string{"unknown"})

		var commandErr *unknownCommandError
		require.ErrorAs(t, err, &commandErr)
		assert.Equal(t, []string{"unknown"}, commandErr.arguments)
		assert.Equal(t, []string{commandMigrate, commandSeed}, commandErr.validCommands)
	})

	t.Run("extra argument returns error", func(t *testing.T) {
		_, err := dispatch(context.Background(), []string{commandMigrate, "now"})

		var commandErr *unknownCommandError
		require.ErrorAs(t, err, &commandErr)
		assert.Equal(t, []string{commandMigrate, "now"}, commandErr.arguments)
	})

	t.Run("migrate does not require the storage settings", func(t *testing.T) {
		setDummyEnv(t)
		t.Setenv("S3_HOST", "")
		t.Setenv("POSTGRES_PORT", strconv.Itoa(freePort(t)))

		ctx, cancel := context.WithTimeout(context.Background(), commandTimeout)
		defer cancel()

		_, err := dispatch(ctx, []string{commandMigrate})

		require.ErrorIs(t, err, context.DeadlineExceeded)
		var valueErr *config.ValueError
		assert.NotErrorAs(t, err, &valueErr)
	})

	t.Run("migrate with invalid database settings returns value error", func(t *testing.T) {
		setDummyEnv(t)
		t.Setenv("POSTGRES_HOST", "")

		_, err := dispatch(context.Background(), []string{commandMigrate})

		require.ErrorIs(t, err, config.ErrMissingValue)
	})

	t.Run("seed does not require the storage settings", func(t *testing.T) {
		setDummyEnv(t)
		t.Setenv("S3_HOST", "")
		t.Setenv("POSTGRES_PORT", strconv.Itoa(freePort(t)))

		_, err := dispatch(context.Background(), []string{commandSeed})

		require.Error(t, err)
		var valueErr *config.ValueError
		assert.NotErrorAs(t, err, &valueErr)
	})

	t.Run("seed without local user returns value error", func(t *testing.T) {
		setDummyEnv(t)
		t.Setenv("LOCAL_USER_NAME", "")

		_, err := dispatch(context.Background(), []string{commandSeed})

		require.ErrorIs(t, err, config.ErrMissingValue)
	})
}

type failureLine struct {
	Level         string   `json:"level"`
	Msg           string   `json:"msg"`
	Error         string   `json:"error"`
	Variable      string   `json:"variable"`
	Value         string   `json:"value"`
	Reason        string   `json:"reason"`
	Arguments     []string `json:"arguments"`
	ValidCommands []string `json:"valid_commands"`
}

func runFailing(t *testing.T, binary string, env []string, args ...string) failureLine {
	t.Helper()

	command := exec.CommandContext(context.Background(), binary, args...)
	command.Env = env
	output, err := command.Output()

	var exitErr *exec.ExitError
	require.ErrorAs(t, err, &exitErr)
	assert.Equal(t, failureCode, exitErr.ExitCode())
	var line failureLine
	require.NoError(t, json.Unmarshal(output, &line))
	assert.Equal(t, "ERROR", line.Level)

	return line
}

func TestMainFunction(t *testing.T) {
	if testing.Short() {
		t.Skip("integration test builds the binary and needs Postgres")
	}
	binary := filepath.Join(t.TempDir(), binaryName)
	output, err := exec.CommandContext(context.Background(), "go", "build", "-o", binary, ".").CombinedOutput()
	require.NoError(t, err, string(output))

	t.Run("unknown command reports the arguments and the valid commands", func(t *testing.T) {
		line := runFailing(t, binary, []string{}, "sed", "now")

		assert.Equal(t, "unknown command", line.Msg)
		assert.Equal(t, []string{"sed", "now"}, line.Arguments)
		assert.Equal(t, []string{commandMigrate, commandSeed}, line.ValidCommands)
	})

	t.Run("empty argument is an unknown command", func(t *testing.T) {
		line := runFailing(t, binary, []string{}, "")

		assert.Equal(t, "unknown command", line.Msg)
		assert.Equal(t, []string{""}, line.Arguments)
	})

	t.Run("extra argument is an unknown command", func(t *testing.T) {
		line := runFailing(t, binary, []string{}, commandSeed, "extra")

		assert.Equal(t, "unknown command", line.Msg)
		assert.Equal(t, []string{commandSeed, "extra"}, line.Arguments)
	})

	t.Run("migrate with an invalid port reports the variable and value", func(t *testing.T) {
		env := []string{"POSTGRES_HOST=" + dummyHost, "POSTGRES_PORT=" + invalidPort}

		line := runFailing(t, binary, env, commandMigrate)

		assert.Equal(t, "migrate failed", line.Msg)
		assert.Equal(t, "POSTGRES_PORT", line.Variable)
		assert.Equal(t, invalidPort, line.Value)
	})

	t.Run("a wrong service account key reports the reason and not the key", func(t *testing.T) {
		setDummyEnv(t)
		for _, name := range []string{"PROJECT_ID", "API_KEY", "WEB_APP_ID", "WEB_VAPID_KEY", "ANDROID_APP_ID"} {
			t.Setenv("FIREBASE_"+name, dummyValue)
		}
		t.Setenv("FIREBASE_SENDER_ID", "123")
		t.Setenv("FIREBASE_SERVICE_ACCOUNT", "not a key")

		line := runFailing(t, binary, os.Environ())

		assert.Equal(t, "api stopped with error", line.Msg)
		assert.Equal(t, "FIREBASE_SERVICE_ACCOUNT", line.Variable)
		assert.Equal(t, config.ErrInvalidServiceAccount.Error(), line.Reason)
		assert.Empty(t, line.Value)
	})

	t.Run("seed on a database with customers reports the refusal", func(t *testing.T) {
		pg := dbtest.NewScratchDatabase(t)
		ctx := context.Background()
		require.NoError(t, migrate.Up(ctx, pg, migrate.Wait{
			Interval:       migrateWaitInterval,
			AttemptTimeout: migrateAttemptTimeout,
			Limit:          migrateWaitLimit,
		}))
		pool, err := pgxpool.New(ctx, db.ConnString(pg))
		require.NoError(t, err)
		defer pool.Close()
		_, err = pool.Exec(ctx, insertCustomer)
		require.NoError(t, err)
		env := []string{
			"POSTGRES_HOST=" + pg.Host,
			"POSTGRES_PORT=" + strconv.Itoa(int(pg.Port)),
			"POSTGRES_USER=" + pg.User,
			"POSTGRES_PASSWORD=" + pg.Password,
			"POSTGRES_DB=" + pg.Database,
			"LOCAL_USER_NAME=" + localUserName,
			"LOCAL_USER_EMAIL=" + localUserEmail,
		}

		line := runFailing(t, binary, env, commandSeed)

		assert.Equal(t, "seed failed", line.Msg)
		assert.Equal(t, "seed database: database already holds data", line.Error)
	})
}
