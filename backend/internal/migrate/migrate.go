package migrate

import (
	"context"
	"fmt"
	"log/slog"

	"github.com/jackc/pgx/v5"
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
)

func Up(ctx context.Context, pg config.Postgres) error {
	connConfig, err := pgx.ParseConfig(db.ConnString(pg))
	if err != nil {
		return fmt.Errorf("parse postgres connection config: %w", err)
	}
	conn := stdlib.OpenDB(*connConfig)
	defer func() { _ = conn.Close() }()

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
