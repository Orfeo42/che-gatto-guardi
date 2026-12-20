package users_test

import (
	"context"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db/dbtest"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/identity"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/identity/identitymock"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/users"
)

const (
	userName   = "Ada"
	userEmail  = "ada@example.com"
	calendarID = "calendar-ada"
	limit      = 2
	offset     = 1
	seededRows = 3
	requestURL = "/anything"
)

func idContext(t *testing.T, id uuid.UUID) context.Context {
	t.Helper()

	var ctx context.Context
	capture := http.HandlerFunc(func(_ http.ResponseWriter, r *http.Request) {
		ctx = r.Context()
	})
	resolver := &identitymock.MockResolver{
		ResolveFunc: func(*http.Request) (uuid.UUID, error) { return id, nil },
	}
	req := httptest.NewRequestWithContext(t.Context(), http.MethodGet, requestURL, nil)
	identity.Middleware(resolver)(capture).ServeHTTP(httptest.NewRecorder(), req)

	return ctx
}

func createUser(t *testing.T, queries *db.Queries) db.User {
	t.Helper()
	user, err := queries.UpsertUser(t.Context(), db.UpsertUserParams{
		OidcSubject: "subject-" + uuid.NewString(),
		Name:        userName,
		Email:       userEmail,
		Role:        db.UserRoleAdmin,
	})
	require.NoError(t, err)

	return user
}

func canceledContext(ctx context.Context, t *testing.T) context.Context {
	t.Helper()
	canceled, cancel := context.WithCancel(ctx)
	cancel()

	return canceled
}

func TestGetMe(t *testing.T) {
	t.Run("returns the mapped user with calendar id", func(t *testing.T) {
		tx := dbtest.NewTx(t)
		queries := db.New(tx)
		user := createUser(t, queries)
		_, err := tx.Exec(t.Context(), "UPDATE users SET calendar_id = @calendar_id WHERE id = @id", pgx.NamedArgs{"calendar_id": calendarID, "id": user.ID})
		require.NoError(t, err)

		resp, err := users.NewHandlers(queries).GetMe(idContext(t, user.ID), api.GetMeRequestObject{})

		require.NoError(t, err)
		got, ok := resp.(api.GetMe200JSONResponse)
		require.True(t, ok)
		assert.Equal(t, user.ID, got.Id)
		assert.Equal(t, userName, got.Name)
		assert.Equal(t, api.UserRole(db.UserRoleAdmin), got.Role)
		require.NotNil(t, got.CalendarId)
		assert.Equal(t, calendarID, *got.CalendarId)
	})

	t.Run("calendar id is null when not set", func(t *testing.T) {
		queries := db.New(dbtest.NewTx(t))
		user := createUser(t, queries)

		resp, err := users.NewHandlers(queries).GetMe(idContext(t, user.ID), api.GetMeRequestObject{})

		require.NoError(t, err)
		got, ok := resp.(api.GetMe200JSONResponse)
		require.True(t, ok)
		assert.Nil(t, got.CalendarId)
	})

	t.Run("missing identity returns error", func(t *testing.T) {
		_, err := users.NewHandlers(nil).GetMe(t.Context(), api.GetMeRequestObject{})

		require.ErrorIs(t, err, users.ErrNoIdentity)
	})

	t.Run("store error is returned", func(t *testing.T) {
		queries := db.New(dbtest.NewTx(t))
		user := createUser(t, queries)

		_, err := users.NewHandlers(queries).GetMe(canceledContext(idContext(t, user.ID), t), api.GetMeRequestObject{})

		require.ErrorIs(t, err, context.Canceled)
	})
}

func TestListUsers(t *testing.T) {
	limitValue, offsetValue := limit, offset
	request := api.ListUsersRequestObject{Params: api.ListUsersParams{Limit: &limitValue, Offset: &offsetValue}}

	t.Run("lists with validated paging and total", func(t *testing.T) {
		queries := db.New(dbtest.NewTx(t))
		for range seededRows {
			createUser(t, queries)
		}
		want, err := queries.ListUsers(t.Context(), db.ListUsersParams{PageLimit: limit, PageOffset: offset})
		require.NoError(t, err)
		wantTotal, err := queries.CountUsers(t.Context())
		require.NoError(t, err)

		resp, err := users.NewHandlers(queries).ListUsers(t.Context(), request)

		require.NoError(t, err)
		got, ok := resp.(api.ListUsers200JSONResponse)
		require.True(t, ok)
		assert.Equal(t, int(wantTotal), got.Total)
		require.Len(t, got.Items, limit)
		assert.Equal(t, want[0].ID, got.Items[0].Id)
		assert.Equal(t, want[1].ID, got.Items[1].Id)
	})

	t.Run("store error is returned", func(t *testing.T) {
		queries := db.New(dbtest.NewTx(t))

		_, err := users.NewHandlers(queries).ListUsers(canceledContext(t.Context(), t), request)

		require.ErrorIs(t, err, context.Canceled)
	})
}
