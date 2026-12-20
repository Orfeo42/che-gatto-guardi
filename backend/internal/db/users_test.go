package db_test

import (
	"context"
	"testing"

	"github.com/google/uuid"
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
	insertedRows = 3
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

	return tx
}

func uniqueSubject(prefix string) string {
	return prefix + "-" + uuid.NewString()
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
		subject := uniqueSubject(subjectAda)

		user := upsert(t, q, subject, nameAda, emailAda, db.UserRoleSitter)

		assert.NotEqual(t, [16]byte{}, [16]byte(user.ID))
		assert.Equal(t, subject, user.OidcSubject)
		assert.Equal(t, nameAda, user.Name)
		assert.Equal(t, emailAda, user.Email)
		assert.Equal(t, db.UserRoleSitter, user.Role)
		assert.False(t, user.CalendarID.Valid)
		assert.True(t, user.CreatedAt.Valid)
	})

	t.Run("second upsert updates name and email and keeps id, role and calendar", func(t *testing.T) {
		tx := newTx(t)
		q := db.New(tx)
		subject := uniqueSubject(subjectAda)
		first := upsert(t, q, subject, nameAda, emailAda, db.UserRoleSitter)
		_, err := tx.Exec(t.Context(),
			"UPDATE users SET calendar_id = @calendar_id WHERE id = @id",
			pgx.NamedArgs{"calendar_id": calendarID, "id": first.ID})
		require.NoError(t, err)

		second := upsert(t, q, subject, nameBruno, emailBruno, db.UserRoleAdmin)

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
	created := upsert(t, q, uniqueSubject(subjectAda), nameAda, emailAda, db.UserRoleCustomer)

	got, err := q.GetUser(t.Context(), created.ID)

	require.NoError(t, err)
	assert.Equal(t, created, got)
}

func TestListUsers(t *testing.T) {
	q := db.New(newTx(t))
	before, err := q.CountUsers(t.Context())
	require.NoError(t, err)
	carla := upsert(t, q, uniqueSubject(subjectCarla), nameCarla, emailCarla, db.UserRoleCustomer)
	ada := upsert(t, q, uniqueSubject(subjectAda), nameAda, emailAda, db.UserRoleSitter)
	bruno := upsert(t, q, uniqueSubject(subjectBruno), nameBruno, emailBruno, db.UserRoleAdmin)

	all, err := q.ListUsers(t.Context(), db.ListUsersParams{PageLimit: int32(before) + insertedRows, PageOffset: 0})
	require.NoError(t, err)
	firstPage, err := q.ListUsers(t.Context(), db.ListUsersParams{PageLimit: pageSize, PageOffset: 0})
	require.NoError(t, err)
	secondPage, err := q.ListUsers(t.Context(), db.ListUsersParams{PageLimit: pageSize, PageOffset: pageSize})
	require.NoError(t, err)

	inserted := map[uuid.UUID]bool{ada.ID: true, bruno.ID: true, carla.ID: true}
	var order []string
	for _, user := range all {
		if inserted[user.ID] {
			order = append(order, user.Name)
		}
	}
	assert.Equal(t, []string{nameAda, nameBruno, nameCarla}, order)
	assert.Equal(t, all[:pageSize], firstPage)
	assert.Equal(t, all[pageSize:min(pageSize+pageSize, len(all))], secondPage)
}

func TestCountUsers(t *testing.T) {
	q := db.New(newTx(t))
	before, err := q.CountUsers(t.Context())
	require.NoError(t, err)
	upsert(t, q, uniqueSubject(subjectAda), nameAda, emailAda, db.UserRoleSitter)
	upsert(t, q, uniqueSubject(subjectBruno), nameBruno, emailBruno, db.UserRoleAdmin)
	upsert(t, q, uniqueSubject(subjectCarla), nameCarla, emailCarla, db.UserRoleCustomer)

	after, err := q.CountUsers(t.Context())

	require.NoError(t, err)
	assert.Equal(t, before+insertedRows, after)
}
