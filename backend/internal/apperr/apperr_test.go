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
	tests := []struct {
		name string
		in   error
		want error
	}{
		{name: "no rows", in: pgx.ErrNoRows, want: apperr.ErrNotFound},
		{name: "wrapped no rows", in: fmt.Errorf("get: %w", pgx.ErrNoRows), want: apperr.ErrNotFound},
		{name: "unique violation", in: &pgconn.PgError{Code: codeUnique}, want: apperr.ErrConflict},
		{name: "foreign key violation", in: &pgconn.PgError{Code: codeForeignKey}, want: apperr.ErrForeignKey},
		{name: "restrict violation", in: &pgconn.PgError{Code: codeRestrict}, want: apperr.ErrForeignKey},
		{name: "check violation", in: &pgconn.PgError{Code: codeCheck}, want: apperr.ErrInvalid},
		{name: "wrapped unique violation", in: fmt.Errorf("insert: %w", &pgconn.PgError{Code: codeUnique}), want: apperr.ErrConflict},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := apperr.FromDB(tt.in)

			require.ErrorIs(t, got, tt.want)
			require.ErrorIs(t, got, tt.in)
		})
	}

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
