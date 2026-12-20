package dbtest

import (
	"context"
	"testing"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/stretchr/testify/require"
)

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
