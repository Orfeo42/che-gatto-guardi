package migrate_test

import (
	"bytes"
	"context"
	"io"
	"log/slog"
	"net"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgproto3"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/jackc/pgx/v5/stdlib"
	"github.com/pressly/goose/v3"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db/dbtest"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/migrate"
	"github.com/Orfeo42/che-gatto-guardi/backend/migrations"
)

const (
	selectVersion = "SELECT max(version_id) FROM goose_db_version WHERE is_applied"
	countVersions = "SELECT count(*) FROM goose_db_version"

	baselineVersions = 1
	firstVersion     = 1

	loopbackHost = "127.0.0.1"
	cancelDelay  = 200 * time.Millisecond
	promptReturn = 5 * time.Second
	minAttempts  = 3

	codeInvalidPassword = "28P01"
	codeInvalidCatalog  = "3D000"
	codeCannotConnect   = "57P03"
	codeAdminShutdown   = "57P01"
	codeCrashShutdown   = "57P02"

	severityFatal    = "FATAL"
	sslRefused       = "N"
	unresolvableHost = "nonexistent.invalid"
	postgresPort     = 5432
	retryLogLine     = `level=WARN msg="waiting for database" error=`
)

var (
	briefWait = migrate.Wait{
		Interval:       50 * time.Millisecond,
		AttemptTimeout: 100 * time.Millisecond,
		Limit:          600 * time.Millisecond,
	}
	spacedWait = migrate.Wait{
		Interval:       400 * time.Millisecond,
		AttemptTimeout: 100 * time.Millisecond,
		Limit:          time.Second,
	}
	longAttemptWait = migrate.Wait{Interval: 10 * time.Millisecond, AttemptTimeout: time.Minute, Limit: 600 * time.Millisecond}
	patientWait     = migrate.Wait{Interval: time.Minute, AttemptTimeout: time.Minute, Limit: time.Minute}
)

func unreachableDatabase(t *testing.T) config.Postgres {
	t.Helper()

	listener, err := net.Listen("tcp", loopbackHost+":0")
	require.NoError(t, err)
	address, ok := listener.Addr().(*net.TCPAddr)
	require.True(t, ok)
	require.NoError(t, listener.Close())

	return config.Postgres{Host: loopbackHost, Port: uint16(address.Port)}
}

func refusingDatabase(t *testing.T, code string) (config.Postgres, func() int) {
	t.Helper()

	listener, err := net.Listen("tcp", loopbackHost+":0")
	require.NoError(t, err)
	address, ok := listener.Addr().(*net.TCPAddr)
	require.True(t, ok)
	var serving sync.WaitGroup
	var accepted int
	serving.Go(func() {
		for {
			conn, acceptErr := listener.Accept()
			if acceptErr != nil {
				return
			}
			accepted++
			backend := pgproto3.NewBackend(conn, conn)
			message, receiveErr := backend.ReceiveStartupMessage()
			if _, isSSL := message.(*pgproto3.SSLRequest); isSSL {
				_, writeErr := conn.Write([]byte(sslRefused))
				assert.NoError(t, writeErr)
				_, receiveErr = backend.ReceiveStartupMessage()
			}
			assert.NoError(t, receiveErr)
			backend.Send(&pgproto3.ErrorResponse{Severity: severityFatal, Code: code})
			assert.NoError(t, backend.Flush())
			assert.NoError(t, conn.Close())
		}
	})
	stop := func() int {
		require.NoError(t, listener.Close())
		serving.Wait()

		return accepted
	}

	return config.Postgres{Host: loopbackHost, Port: uint16(address.Port)}, stop
}

func TestUp(t *testing.T) {
	t.Run("applies every migration once", func(t *testing.T) {
		pg := dbtest.NewScratchDatabase(t)
		ctx := context.Background()
		files, err := migrations.Files.ReadDir(".")
		require.NoError(t, err)

		require.NoError(t, migrate.Up(ctx, pg, patientWait))

		pool, err := pgxpool.New(ctx, db.ConnString(pg))
		require.NoError(t, err)
		defer pool.Close()
		var version, applied, appliedAgain int
		require.NoError(t, pool.QueryRow(ctx, selectVersion).Scan(&version))
		require.NoError(t, pool.QueryRow(ctx, countVersions).Scan(&applied))
		assert.Equal(t, len(files), version)

		require.NoError(t, migrate.Up(ctx, pg, patientWait))

		require.NoError(t, pool.QueryRow(ctx, countVersions).Scan(&appliedAgain))
		assert.Equal(t, applied, appliedAgain)
	})

	t.Run("concurrent runs both succeed and apply every migration once", func(t *testing.T) {
		pg := dbtest.NewScratchDatabase(t)
		ctx := context.Background()
		files, err := migrations.Files.ReadDir(".")
		require.NoError(t, err)

		var runs sync.WaitGroup
		var firstErr, secondErr error
		runs.Go(func() { firstErr = migrate.Up(ctx, pg, patientWait) })
		runs.Go(func() { secondErr = migrate.Up(ctx, pg, patientWait) })
		runs.Wait()

		require.NoError(t, firstErr)
		require.NoError(t, secondErr)
		pool, err := pgxpool.New(ctx, db.ConnString(pg))
		require.NoError(t, err)
		defer pool.Close()
		var version, applied int
		require.NoError(t, pool.QueryRow(ctx, selectVersion).Scan(&version))
		require.NoError(t, pool.QueryRow(ctx, countVersions).Scan(&applied))
		assert.Equal(t, len(files), version)
		assert.Equal(t, len(files)+baselineVersions, applied)
	})

	t.Run("concurrent runs on a partly migrated database both succeed", func(t *testing.T) {
		pg := dbtest.NewScratchDatabase(t)
		ctx := context.Background()
		files, err := migrations.Files.ReadDir(".")
		require.NoError(t, err)
		connConfig, err := pgx.ParseConfig(db.ConnString(pg))
		require.NoError(t, err)
		conn := stdlib.OpenDB(*connConfig)
		defer func() { assert.NoError(t, conn.Close()) }()
		provider, err := goose.NewProvider(goose.DialectPostgres, conn, migrations.Files)
		require.NoError(t, err)
		_, err = provider.UpTo(ctx, firstVersion)
		require.NoError(t, err)

		var runs sync.WaitGroup
		var firstErr, secondErr error
		runs.Go(func() { firstErr = migrate.Up(ctx, pg, patientWait) })
		runs.Go(func() { secondErr = migrate.Up(ctx, pg, patientWait) })
		runs.Wait()

		require.NoError(t, firstErr)
		require.NoError(t, secondErr)
		var applied int
		require.NoError(t, conn.QueryRowContext(ctx, countVersions).Scan(&applied))
		assert.Equal(t, len(files)+baselineVersions, applied)
	})

	t.Run("missing database fails without retrying", func(t *testing.T) {
		pg := dbtest.NewScratchDatabase(t)
		pg.Database += "_missing"
		started := time.Now()

		err := migrate.Up(context.Background(), pg, patientWait)

		var pgErr *pgconn.PgError
		require.ErrorAs(t, err, &pgErr)
		assert.Equal(t, codeInvalidCatalog, pgErr.Code)
		assert.Less(t, time.Since(started), promptReturn)
	})

	t.Run("wrong password fails without retrying", func(t *testing.T) {
		pg := dbtest.NewScratchDatabase(t)
		pg.Password += "_wrong"
		started := time.Now()

		err := migrate.Up(context.Background(), pg, patientWait)

		var pgErr *pgconn.PgError
		require.ErrorAs(t, err, &pgErr)
		assert.Equal(t, codeInvalidPassword, pgErr.Code)
		assert.Less(t, time.Since(started), promptReturn)
	})

	t.Run("silent server has every attempt cut until the limit", func(t *testing.T) {
		listener, err := net.Listen("tcp", loopbackHost+":0")
		require.NoError(t, err)
		address, ok := listener.Addr().(*net.TCPAddr)
		require.True(t, ok)
		var accepting sync.WaitGroup
		var accepted []net.Conn
		accepting.Go(func() {
			for {
				conn, acceptErr := listener.Accept()
				if acceptErr != nil {
					return
				}
				accepted = append(accepted, conn)
			}
		})
		pg := config.Postgres{Host: loopbackHost, Port: uint16(address.Port)}
		started := time.Now()

		err = migrate.Up(context.Background(), pg, briefWait)

		elapsed := time.Since(started)
		require.ErrorIs(t, err, context.DeadlineExceeded)
		assert.GreaterOrEqual(t, elapsed, briefWait.Limit)
		assert.Less(t, elapsed, briefWait.Limit+promptReturn)
		require.NoError(t, listener.Close())
		accepting.Wait()
		assert.GreaterOrEqual(t, len(accepted), minAttempts)
		for _, conn := range accepted {
			assert.NoError(t, conn.Close())
		}
	})

	t.Run("reachable database is migrated without waiting", func(t *testing.T) {
		pg := dbtest.NewScratchDatabase(t)
		started := time.Now()

		require.NoError(t, migrate.Up(context.Background(), pg, patientWait))

		assert.Less(t, time.Since(started), patientWait.Interval)
	})

	t.Run("unreachable address fails with the connection error after the limit", func(t *testing.T) {
		pg := unreachableDatabase(t)
		started := time.Now()

		err := migrate.Up(context.Background(), pg, briefWait)

		elapsed := time.Since(started)
		var connectErr *pgconn.ConnectError
		require.ErrorAs(t, err, &connectErr)
		assert.GreaterOrEqual(t, elapsed, briefWait.Limit)
		assert.Less(t, elapsed, briefWait.Limit+promptReturn)
	})

	t.Run("server that is starting up is retried until the limit", func(t *testing.T) {
		var logs bytes.Buffer
		previous := slog.Default()
		slog.SetDefault(slog.New(slog.NewTextHandler(&logs, nil)))
		t.Cleanup(func() { slog.SetDefault(previous) })
		pg, stop := refusingDatabase(t, codeCannotConnect)
		started := time.Now()

		err := migrate.Up(context.Background(), pg, spacedWait)

		elapsed := time.Since(started)
		var pgErr *pgconn.PgError
		require.ErrorAs(t, err, &pgErr)
		assert.Equal(t, codeCannotConnect, pgErr.Code)
		assert.GreaterOrEqual(t, elapsed, spacedWait.Limit)
		assert.Less(t, elapsed, spacedWait.Limit+promptReturn)
		accepted := stop()
		assert.GreaterOrEqual(t, accepted, minAttempts)
		assert.Equal(t, accepted-1, strings.Count(logs.String(), retryLogLine))
	})

	t.Run("server that an administrator is shutting down is retried until the limit", func(t *testing.T) {
		pg, stop := refusingDatabase(t, codeAdminShutdown)

		err := migrate.Up(context.Background(), pg, spacedWait)

		var pgErr *pgconn.PgError
		require.ErrorAs(t, err, &pgErr)
		assert.Equal(t, codeAdminShutdown, pgErr.Code)
		assert.GreaterOrEqual(t, stop(), minAttempts)
	})

	t.Run("server that is shutting down after a crash is retried until the limit", func(t *testing.T) {
		pg, stop := refusingDatabase(t, codeCrashShutdown)

		err := migrate.Up(context.Background(), pg, spacedWait)

		var pgErr *pgconn.PgError
		require.ErrorAs(t, err, &pgErr)
		assert.Equal(t, codeCrashShutdown, pgErr.Code)
		assert.GreaterOrEqual(t, stop(), minAttempts)
	})

	t.Run("connection closed during the handshake is retried until the limit", func(t *testing.T) {
		listener, err := net.Listen("tcp", loopbackHost+":0")
		require.NoError(t, err)
		address, ok := listener.Addr().(*net.TCPAddr)
		require.True(t, ok)
		var serving sync.WaitGroup
		var accepted int
		serving.Go(func() {
			for {
				conn, acceptErr := listener.Accept()
				if acceptErr != nil {
					return
				}
				accepted++
				_, receiveErr := pgproto3.NewBackend(conn, conn).ReceiveStartupMessage()
				assert.NoError(t, receiveErr)
				assert.NoError(t, conn.Close())
			}
		})
		pg := config.Postgres{Host: loopbackHost, Port: uint16(address.Port)}
		started := time.Now()

		err = migrate.Up(context.Background(), pg, spacedWait)

		elapsed := time.Since(started)
		require.ErrorIs(t, err, io.ErrUnexpectedEOF)
		assert.GreaterOrEqual(t, elapsed, spacedWait.Limit)
		assert.Less(t, elapsed, spacedWait.Limit+promptReturn)
		require.NoError(t, listener.Close())
		serving.Wait()
		assert.GreaterOrEqual(t, accepted, minAttempts)
	})

	t.Run("limit reached during an attempt returns the earlier failure", func(t *testing.T) {
		listener, err := net.Listen("tcp", loopbackHost+":0")
		require.NoError(t, err)
		address, ok := listener.Addr().(*net.TCPAddr)
		require.True(t, ok)
		var serving sync.WaitGroup
		serving.Go(func() {
			first, acceptErr := listener.Accept()
			if acceptErr != nil {
				return
			}
			_, receiveErr := pgproto3.NewBackend(first, first).ReceiveStartupMessage()
			assert.NoError(t, receiveErr)
			assert.NoError(t, first.Close())
			silent, acceptErr := listener.Accept()
			if acceptErr != nil {
				return
			}
			_, copyErr := io.Copy(io.Discard, silent)
			assert.NoError(t, copyErr)
			assert.NoError(t, silent.Close())
		})
		pg := config.Postgres{Host: loopbackHost, Port: uint16(address.Port)}

		err = migrate.Up(context.Background(), pg, longAttemptWait)

		require.ErrorIs(t, err, io.ErrUnexpectedEOF)
		require.NoError(t, listener.Close())
		serving.Wait()
	})

	t.Run("unresolvable host is retried until the limit", func(t *testing.T) {
		pg := config.Postgres{Host: unresolvableHost, Port: postgresPort}
		started := time.Now()

		err := migrate.Up(context.Background(), pg, briefWait)

		elapsed := time.Since(started)
		var dnsErr *net.DNSError
		require.ErrorAs(t, err, &dnsErr)
		assert.GreaterOrEqual(t, elapsed, briefWait.Limit)
		assert.Less(t, elapsed, briefWait.Limit+promptReturn)
	})

	t.Run("cancelled context stops the wait", func(t *testing.T) {
		pg := unreachableDatabase(t)
		ctx, cancel := context.WithCancel(context.Background())
		defer cancel()
		timer := time.AfterFunc(cancelDelay, cancel)
		defer timer.Stop()
		started := time.Now()

		err := migrate.Up(ctx, pg, patientWait)

		require.ErrorIs(t, err, context.Canceled)
		assert.Less(t, time.Since(started), cancelDelay+promptReturn)
	})
}
