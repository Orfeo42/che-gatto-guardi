package main

import (
	"context"
	"encoding/json"
	"net"
	"net/http"
	"strconv"
	"testing"
	"time"

	"github.com/jackc/pgx/v5/pgconn"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
)

const (
	pollAttempts   = 50
	pollInterval   = 100 * time.Millisecond
	runStopTimeout = 5 * time.Second
	healthPortEnv  = "HEALTH_PORT"
	apiPortEnv     = "API_PORT"
	dummyHost      = "localhost"
	dummyPort      = "5432"
	dummyS3Port    = "3900"
	dummyValue     = "dummy"
	localUserName  = "Local Admin"
	localUserEmail = "admin@example.com"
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

func TestDispatch(t *testing.T) {
	t.Run("no arguments serves", func(t *testing.T) {
		setDummyEnv(t)
		t.Setenv(healthPortEnv, "abc")

		err := dispatch(context.Background(), nil)

		require.ErrorIs(t, err, config.ErrInvalidHealthPort)
	})

	t.Run("unknown command returns error", func(t *testing.T) {
		err := dispatch(context.Background(), []string{"unknown"})

		require.ErrorIs(t, err, errUnknownCommand)
	})

	t.Run("extra argument returns error", func(t *testing.T) {
		err := dispatch(context.Background(), []string{commandMigrate, "now"})

		require.ErrorIs(t, err, errUnknownCommand)
	})

	t.Run("migrate does not require the storage settings", func(t *testing.T) {
		setDummyEnv(t)
		t.Setenv("S3_HOST", "")
		t.Setenv("POSTGRES_PORT", strconv.Itoa(freePort(t)))

		err := dispatch(context.Background(), []string{commandMigrate})

		require.Error(t, err)
		var valueErr *config.ValueError
		assert.NotErrorAs(t, err, &valueErr)
	})

	t.Run("migrate with invalid database settings returns value error", func(t *testing.T) {
		setDummyEnv(t)
		t.Setenv("POSTGRES_HOST", "")

		err := dispatch(context.Background(), []string{commandMigrate})

		require.ErrorIs(t, err, config.ErrMissingValue)
	})

	t.Run("seed does not require the storage settings", func(t *testing.T) {
		setDummyEnv(t)
		t.Setenv("S3_HOST", "")
		t.Setenv("POSTGRES_PORT", strconv.Itoa(freePort(t)))

		err := dispatch(context.Background(), []string{commandSeed})

		require.Error(t, err)
		var valueErr *config.ValueError
		assert.NotErrorAs(t, err, &valueErr)
	})

	t.Run("seed without local user returns value error", func(t *testing.T) {
		setDummyEnv(t)
		t.Setenv("LOCAL_USER_NAME", "")

		err := dispatch(context.Background(), []string{commandSeed})

		require.ErrorIs(t, err, config.ErrMissingValue)
	})
}
