package migrate

import (
	"context"
	"database/sql"
	"errors"
	"fmt"
	"log/slog"
	"slices"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/stdlib"
	"github.com/pressly/goose/v3"
	"github.com/pressly/goose/v3/lock"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/migrations"
)

const (
	lockRetrySeconds   uint64 = 1
	lockMaxRetries     uint64 = 300
	unlockRetrySeconds uint64 = 1
	unlockMaxRetries   uint64 = 60

	sqlStateAdminShutdown    = "57P01"
	sqlStateCrashShutdown    = "57P02"
	sqlStateCannotConnectNow = "57P03"
)

var transientSQLStates = []string{sqlStateAdminShutdown, sqlStateCrashShutdown, sqlStateCannotConnectNow}

type Wait struct {
	Interval       time.Duration
	AttemptTimeout time.Duration
	Limit          time.Duration
}

func Up(ctx context.Context, pg config.Postgres, wait Wait) error {
	connConfig, err := pgx.ParseConfig(db.ConnString(pg))
	if err != nil {
		return fmt.Errorf("parse postgres connection config: %w", err)
	}
	conn := stdlib.OpenDB(*connConfig)
	defer func() { _ = conn.Close() }()

	if err = waitForDatabase(ctx, conn, wait); err != nil {
		return err
	}

	locker, err := lock.NewPostgresSessionLocker(
		lock.WithLockTimeout(lockRetrySeconds, lockMaxRetries),
		lock.WithUnlockTimeout(unlockRetrySeconds, unlockMaxRetries),
	)
	if err != nil {
		return fmt.Errorf("create migration locker: %w", err)
	}

	provider, err := goose.NewProvider(goose.DialectPostgres, conn, migrations.Files, goose.WithSessionLocker(locker))
	if err != nil {
		return fmt.Errorf("create migration provider: %w", err)
	}

	results, err := provider.Up(ctx)
	if err != nil {
		return fmt.Errorf("apply migrations: %w", err)
	}
	for _, result := range results {
		slog.LogAttrs(ctx, slog.LevelInfo, "migration applied", slog.Int64("version", result.Source.Version))
	}

	return nil
}

func waitForDatabase(ctx context.Context, conn *sql.DB, wait Wait) error {
	waitCtx, cancel := context.WithTimeout(ctx, wait.Limit)
	defer cancel()
	var previousErr error
	for {
		attemptCtx, cancelAttempt := context.WithTimeout(waitCtx, wait.AttemptTimeout)
		err := conn.PingContext(attemptCtx)
		cancelAttempt()
		if err == nil {
			return nil
		}

		var pgErr *pgconn.PgError
		if errors.As(err, &pgErr) && !slices.Contains(transientSQLStates, pgErr.Code) {
			return fmt.Errorf("connect to database: %w", err)
		}
		limitCutAttempt := waitCtx.Err() != nil && errors.Is(err, context.DeadlineExceeded)
		if limitCutAttempt && previousErr != nil {
			err = previousErr
		}
		previousErr = err

		select {
		case <-waitCtx.Done():
		case <-time.After(wait.Interval):
		}
		if ctx.Err() != nil {
			return fmt.Errorf("wait for database: %w", ctx.Err())
		}
		if waitCtx.Err() != nil {
			return fmt.Errorf("wait for database: %w", err)
		}
		slog.LogAttrs(ctx, slog.LevelWarn, "waiting for database", slog.Any("error", err))
	}
}
