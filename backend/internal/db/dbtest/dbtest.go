package dbtest

import (
	"context"
	"strings"
	"testing"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
)

const scratchDatabasePrefix = "scratch_test_"

func NewScratchDatabase(t *testing.T) config.Postgres {
	t.Helper()
	if testing.Short() {
		t.Skip("integration test needs Postgres")
	}

	ctx := context.Background()
	admin, err := pgxpool.New(ctx, "")
	require.NoError(t, err)
	t.Cleanup(admin.Close)

	name := scratchDatabasePrefix + strings.ReplaceAll(uuid.NewString(), "-", "")
	_, err = admin.Exec(ctx, "CREATE DATABASE "+name)
	require.NoError(t, err)
	t.Cleanup(func() {
		_, dropErr := admin.Exec(ctx, "DROP DATABASE IF EXISTS "+name+" WITH (FORCE)")
		require.NoError(t, dropErr)
	})

	conn := admin.Config().ConnConfig

	return config.Postgres{Host: conn.Host, Port: conn.Port, User: conn.User, Password: conn.Password, Database: name}
}

func NewTx(t *testing.T) pgx.Tx {
	t.Helper()
	if testing.Short() {
		t.Skip("integration test needs Postgres")
	}

	ctx := context.Background()
	pool, err := pgxpool.New(ctx, "")
	require.NoError(t, err)
	t.Cleanup(pool.Close)

	tx, err := pool.Begin(ctx)
	require.NoError(t, err)
	t.Cleanup(func() { require.NoError(t, tx.Rollback(ctx)) })

	return tx
}
