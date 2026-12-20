package main

import (
	"context"
	"net"
	"net/http"
	"strconv"
	"testing"
	"time"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
)

const (
	pollAttempts   = 50
	pollInterval   = 100 * time.Millisecond
	runStopTimeout = 5 * time.Second
	healthPortEnv  = "HEALTH_PORT"
)

func freePort(t *testing.T) int {
	t.Helper()

	ln, err := net.Listen("tcp", "127.0.0.1:0")
	require.NoError(t, err)
	addr, ok := ln.Addr().(*net.TCPAddr)
	require.True(t, ok)
	require.NoError(t, ln.Close())

	return addr.Port
}

func TestRun(t *testing.T) {
	t.Run("serves healthz and stops on cancel", func(t *testing.T) {
		port := strconv.Itoa(freePort(t))
		t.Setenv(healthPortEnv, port)

		ctx, cancel := context.WithCancel(context.Background())
		defer cancel()

		done := make(chan error, 1)
		go func() {
			done <- run(ctx)
		}()

		url := "http://127.0.0.1:" + port + "/healthz"
		status := 0
		for range pollAttempts {
			req, err := http.NewRequestWithContext(ctx, http.MethodGet, url, nil)
			require.NoError(t, err)
			resp, err := http.DefaultClient.Do(req)
			if err == nil {
				status = resp.StatusCode
				require.NoError(t, resp.Body.Close())

				break
			}
			time.Sleep(pollInterval)
		}
		assert.Equal(t, http.StatusOK, status)

		cancel()
		select {
		case err := <-done:
			require.NoError(t, err)
		case <-time.After(runStopTimeout):
			require.FailNow(t, "run did not return after cancel")
		}
	})

	t.Run("invalid port returns value error", func(t *testing.T) {
		t.Setenv(healthPortEnv, "abc")

		err := run(context.Background())

		var valueErr *config.ValueError
		require.ErrorAs(t, err, &valueErr)
		require.ErrorIs(t, err, config.ErrInvalidHealthPort)
	})

	t.Run("port in use returns error", func(t *testing.T) {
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
