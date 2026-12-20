package db_test

import (
	"testing"

	"github.com/jackc/pgx/v5/pgtype"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
)

const convertValue = "value"

func TestTextFromPtr(t *testing.T) {
	value := convertValue

	assert.Equal(t, pgtype.Text{String: convertValue, Valid: true}, db.TextFromPtr(&value))
	assert.Equal(t, pgtype.Text{}, db.TextFromPtr(nil))
}

func TestPtrFromText(t *testing.T) {
	got := db.PtrFromText(pgtype.Text{String: convertValue, Valid: true})

	require.NotNil(t, got)
	assert.Equal(t, convertValue, *got)
	assert.Nil(t, db.PtrFromText(pgtype.Text{}))
}
