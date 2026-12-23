package db_test

import (
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5/pgtype"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
)

const (
	convertValue = "value"
	convertUnix  = 1766224800
	convertZone  = "Europe/Rome"
)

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

func TestTimestamptzFromPtr(t *testing.T) {
	moment := time.Unix(convertUnix, 0).UTC()

	assert.Equal(t, pgtype.Timestamptz{Time: moment, Valid: true}, db.TimestamptzFromPtr(&moment))
	assert.Equal(t, pgtype.Timestamptz{}, db.TimestamptzFromPtr(nil))
}

func TestNullUUIDFromPtr(t *testing.T) {
	id := uuid.New()

	assert.Equal(t, uuid.NullUUID{UUID: id, Valid: true}, db.NullUUIDFromPtr(&id))
	assert.Equal(t, uuid.NullUUID{}, db.NullUUIDFromPtr(nil))
}

func TestLocalDate(t *testing.T) {
	location, err := time.LoadLocation(convertZone)
	require.NoError(t, err)

	t.Run("uses the local calendar date", func(t *testing.T) {
		instant := time.Date(2026, time.March, 10, 0, 30, 0, 0, location)

		got := db.LocalDate(instant.UTC(), location)

		assert.Equal(t, pgtype.Date{Time: time.Date(2026, time.March, 10, 0, 0, 0, 0, time.UTC), Valid: true}, got)
	})
}
