package db_test

import (
	"context"
	"testing"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
)

const (
	subjectAda   = "subject-ada"
	subjectBruno = "subject-bruno"
	subjectCarla = "subject-carla"
	nameAda      = "Ada"
	nameBruno    = "Bruno"
	nameCarla    = "Carla"
	emailAda     = "ada@example.com"
	emailBruno   = "bruno@example.com"
	emailCarla   = "carla@example.com"
	calendarID   = "calendar-ada"
	pageSize     = 2
	totalUsers   = 3
)

func newTx(t *testing.T) pgx.Tx {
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

	_, err = tx.Exec(ctx, "DELETE FROM users")
	require.NoError(t, err)

	return tx
}

func upsert(t *testing.T, q *db.Queries, subject, name, email string, role db.UserRole) db.User {
	t.Helper()
	user, err := q.UpsertUser(t.Context(), db.UpsertUserParams{
		OidcSubject: subject,
		Name:        name,
		Email:       email,
		Role:        role,
	})
	require.NoError(t, err)
	return user
}

func TestUpsertUser(t *testing.T) {
	t.Run("inserts a new user", func(t *testing.T) {
		q := db.New(newTx(t))

		user := upsert(t, q, subjectAda, nameAda, emailAda, db.UserRoleSitter)

		assert.NotEqual(t, [16]byte{}, [16]byte(user.ID))
		assert.Equal(t, subjectAda, user.OidcSubject)
		assert.Equal(t, nameAda, user.Name)
		assert.Equal(t, emailAda, user.Email)
		assert.Equal(t, db.UserRoleSitter, user.Role)
		assert.False(t, user.CalendarID.Valid)
		assert.True(t, user.CreatedAt.Valid)
	})

	t.Run("second upsert updates name and email and keeps id, role and calendar", func(t *testing.T) {
		tx := newTx(t)
		q := db.New(tx)
		first := upsert(t, q, subjectAda, nameAda, emailAda, db.UserRoleSitter)
		_, err := tx.Exec(t.Context(),
			"UPDATE users SET calendar_id = @calendar_id WHERE id = @id",
			pgx.NamedArgs{"calendar_id": calendarID, "id": first.ID})
		require.NoError(t, err)

		second := upsert(t, q, subjectAda, nameBruno, emailBruno, db.UserRoleAdmin)

		assert.Equal(t, first.ID, second.ID)
		assert.Equal(t, nameBruno, second.Name)
		assert.Equal(t, emailBruno, second.Email)
		assert.Equal(t, db.UserRoleSitter, second.Role)
		assert.Equal(t, calendarID, second.CalendarID.String)
		assert.True(t, second.CalendarID.Valid)
	})
}

func TestGetUser(t *testing.T) {
	q := db.New(newTx(t))
	created := upsert(t, q, subjectAda, nameAda, emailAda, db.UserRoleCustomer)

	got, err := q.GetUser(t.Context(), created.ID)

	require.NoError(t, err)
	assert.Equal(t, created, got)
}

func TestListUsers(t *testing.T) {
	q := db.New(newTx(t))
	upsert(t, q, subjectCarla, nameCarla, emailCarla, db.UserRoleCustomer)
	upsert(t, q, subjectAda, nameAda, emailAda, db.UserRoleSitter)
	upsert(t, q, subjectBruno, nameBruno, emailBruno, db.UserRoleAdmin)

	firstPage, err := q.ListUsers(t.Context(), db.ListUsersParams{PageLimit: pageSize, PageOffset: 0})
	require.NoError(t, err)
	secondPage, err := q.ListUsers(t.Context(), db.ListUsersParams{PageLimit: pageSize, PageOffset: pageSize})
	require.NoError(t, err)

	require.Len(t, firstPage, pageSize)
	assert.Equal(t, nameAda, firstPage[0].Name)
	assert.Equal(t, nameBruno, firstPage[1].Name)
	require.Len(t, secondPage, 1)
	assert.Equal(t, nameCarla, secondPage[0].Name)
}

func TestCountUsers(t *testing.T) {
	q := db.New(newTx(t))
	upsert(t, q, subjectAda, nameAda, emailAda, db.UserRoleSitter)
	upsert(t, q, subjectBruno, nameBruno, emailBruno, db.UserRoleAdmin)
	upsert(t, q, subjectCarla, nameCarla, emailCarla, db.UserRoleCustomer)

	count, err := q.CountUsers(t.Context())

	require.NoError(t, err)
	assert.Equal(t, int64(totalUsers), count)
}
