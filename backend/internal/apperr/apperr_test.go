package apperr_test

import (
	"errors"
	"fmt"
	"testing"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
)

const (
	codeUnique     = "23505"
	codeForeignKey = "23503"
	codeRestrict   = "23001"
	codeCheck      = "23514"
	codeOther      = "22001"
)

var errPlain = errors.New("plain failure")

func TestFromDB(t *testing.T) {
	t.Run("no rows", func(t *testing.T) {
		in := pgx.ErrNoRows

		got := apperr.FromDB(in)

		require.ErrorIs(t, got, apperr.ErrNotFound)
		require.ErrorIs(t, got, in)
	})

	t.Run("wrapped no rows", func(t *testing.T) {
		in := fmt.Errorf("get: %w", pgx.ErrNoRows)

		got := apperr.FromDB(in)

		require.ErrorIs(t, got, apperr.ErrNotFound)
		require.ErrorIs(t, got, in)
	})

	t.Run("unique violation", func(t *testing.T) {
		in := &pgconn.PgError{Code: codeUnique}

		got := apperr.FromDB(in)

		require.ErrorIs(t, got, apperr.ErrConflict)
		require.ErrorIs(t, got, in)
	})

	t.Run("foreign key violation", func(t *testing.T) {
		in := &pgconn.PgError{Code: codeForeignKey}

		got := apperr.FromDB(in)

		require.ErrorIs(t, got, apperr.ErrForeignKey)
		require.ErrorIs(t, got, in)
	})

	t.Run("restrict violation", func(t *testing.T) {
		in := &pgconn.PgError{Code: codeRestrict}

		got := apperr.FromDB(in)

		require.ErrorIs(t, got, apperr.ErrForeignKey)
		require.ErrorIs(t, got, in)
	})

	t.Run("check violation", func(t *testing.T) {
		in := &pgconn.PgError{Code: codeCheck}

		got := apperr.FromDB(in)

		require.ErrorIs(t, got, apperr.ErrInvalid)
		require.ErrorIs(t, got, in)
	})

	t.Run("wrapped unique violation", func(t *testing.T) {
		in := fmt.Errorf("insert: %w", &pgconn.PgError{Code: codeUnique})

		got := apperr.FromDB(in)

		require.ErrorIs(t, got, apperr.ErrConflict)
		require.ErrorIs(t, got, in)
	})

	t.Run("nil stays nil", func(t *testing.T) {
		assert.NoError(t, apperr.FromDB(nil))
	})

	t.Run("other postgres error is unchanged", func(t *testing.T) {
		in := &pgconn.PgError{Code: codeOther}

		assert.Same(t, in, apperr.FromDB(in))
	})

	t.Run("plain error is unchanged", func(t *testing.T) {
		assert.Equal(t, errPlain, apperr.FromDB(errPlain))
	})

	t.Run("already classified error is unchanged", func(t *testing.T) {
		in := fmt.Errorf("check: %w", apperr.ErrInvalid)

		assert.Equal(t, in, apperr.FromDB(in))
	})
}
