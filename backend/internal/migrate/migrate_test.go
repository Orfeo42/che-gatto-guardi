package migrate_test

import (
	"context"
	"sync"
	"testing"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/jackc/pgx/v5/stdlib"
	"github.com/pressly/goose/v3"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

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
)

func TestUp(t *testing.T) {
	t.Run("applies every migration once", func(t *testing.T) {
		pg := dbtest.NewScratchDatabase(t)
		ctx := context.Background()
		files, err := migrations.Files.ReadDir(".")
		require.NoError(t, err)

		require.NoError(t, migrate.Up(ctx, pg))

		pool, err := pgxpool.New(ctx, db.ConnString(pg))
		require.NoError(t, err)
		defer pool.Close()
		var version, applied, appliedAgain int
		require.NoError(t, pool.QueryRow(ctx, selectVersion).Scan(&version))
		require.NoError(t, pool.QueryRow(ctx, countVersions).Scan(&applied))
		assert.Equal(t, len(files), version)

		require.NoError(t, migrate.Up(ctx, pg))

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
		runs.Go(func() { firstErr = migrate.Up(ctx, pg) })
		runs.Go(func() { secondErr = migrate.Up(ctx, pg) })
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
		runs.Go(func() { firstErr = migrate.Up(ctx, pg) })
		runs.Go(func() { secondErr = migrate.Up(ctx, pg) })
		runs.Wait()

		require.NoError(t, firstErr)
		require.NoError(t, secondErr)
		var applied int
		require.NoError(t, conn.QueryRowContext(ctx, countVersions).Scan(&applied))
		assert.Equal(t, len(files)+baselineVersions, applied)
	})

	t.Run("unreachable database returns error", func(t *testing.T) {
		pg := dbtest.NewScratchDatabase(t)
		pg.Database += "_missing"

		require.Error(t, migrate.Up(context.Background(), pg))
	})
}
