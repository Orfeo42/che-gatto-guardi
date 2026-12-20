package users_test

import (
	"context"
	"errors"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5/pgtype"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/identity"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/users"
)

const (
	userName   = "Ada"
	userEmail  = "ada@example.com"
	userSub    = "subject-ada"
	calendarID = "calendar-ada"
	limit      = 2
	offset     = 1
	total      = 7
	requestURL = "/anything"
)

var errStore = errors.New("store failed")

type fakeStore struct {
	user      db.User
	rows      []db.User
	count     int64
	gotID     uuid.UUID
	gotParams db.ListUsersParams
	err       error
}

func (f *fakeStore) GetUser(_ context.Context, id uuid.UUID) (db.User, error) {
	f.gotID = id

	return f.user, f.err
}

func (f *fakeStore) ListUsers(_ context.Context, arg db.ListUsersParams) ([]db.User, error) {
	f.gotParams = arg

	return f.rows, f.err
}

func (f *fakeStore) CountUsers(context.Context) (int64, error) {
	return f.count, f.err
}

type fixedResolver struct {
	id uuid.UUID
}

func (f fixedResolver) Resolve(*http.Request) (uuid.UUID, error) {
	return f.id, nil
}

func idContext(t *testing.T, id uuid.UUID) context.Context {
	t.Helper()

	var ctx context.Context
	capture := http.HandlerFunc(func(_ http.ResponseWriter, r *http.Request) {
		ctx = r.Context()
	})
	req := httptest.NewRequestWithContext(t.Context(), http.MethodGet, requestURL, nil)
	identity.Middleware(fixedResolver{id: id})(capture).ServeHTTP(httptest.NewRecorder(), req)

	return ctx
}

func TestGetMe(t *testing.T) {
	t.Run("returns the mapped user with calendar id", func(t *testing.T) {
		id := uuid.New()
		store := &fakeStore{user: db.User{
			ID:          id,
			OidcSubject: userSub,
			Name:        userName,
			Email:       userEmail,
			Role:        db.UserRoleAdmin,
			CalendarID:  pgtype.Text{String: calendarID, Valid: true},
		}}

		resp, err := users.NewHandlers(store).GetMe(idContext(t, id), api.GetMeRequestObject{})

		require.NoError(t, err)
		got, ok := resp.(api.GetMe200JSONResponse)
		require.True(t, ok)
		assert.Equal(t, id, store.gotID)
		assert.Equal(t, userName, got.Name)
		assert.Equal(t, api.UserRole(db.UserRoleAdmin), got.Role)
		require.NotNil(t, got.CalendarId)
		assert.Equal(t, calendarID, *got.CalendarId)
	})

	t.Run("calendar id is null when not set", func(t *testing.T) {
		id := uuid.New()
		store := &fakeStore{user: db.User{ID: id}}

		resp, err := users.NewHandlers(store).GetMe(idContext(t, id), api.GetMeRequestObject{})

		require.NoError(t, err)
		got, ok := resp.(api.GetMe200JSONResponse)
		require.True(t, ok)
		assert.Nil(t, got.CalendarId)
	})

	t.Run("missing identity returns error", func(t *testing.T) {
		_, err := users.NewHandlers(&fakeStore{}).GetMe(t.Context(), api.GetMeRequestObject{})

		require.ErrorIs(t, err, users.ErrNoIdentity)
	})

	t.Run("store error is returned", func(t *testing.T) {
		id := uuid.New()

		_, err := users.NewHandlers(&fakeStore{err: errStore}).GetMe(idContext(t, id), api.GetMeRequestObject{})

		require.ErrorIs(t, err, errStore)
	})
}

func TestListUsers(t *testing.T) {
	limitValue, offsetValue := limit, offset
	request := api.ListUsersRequestObject{Params: api.ListUsersParams{Limit: &limitValue, Offset: &offsetValue}}

	t.Run("lists with validated paging and total", func(t *testing.T) {
		store := &fakeStore{rows: []db.User{{Name: userName}}, count: total}

		resp, err := users.NewHandlers(store).ListUsers(t.Context(), request)

		require.NoError(t, err)
		got, ok := resp.(api.ListUsers200JSONResponse)
		require.True(t, ok)
		assert.Equal(t, db.ListUsersParams{PageLimit: limit, PageOffset: offset}, store.gotParams)
		assert.Equal(t, total, got.Total)
		require.Len(t, got.Items, 1)
		assert.Equal(t, userName, got.Items[0].Name)
	})

	t.Run("store error is returned", func(t *testing.T) {
		_, err := users.NewHandlers(&fakeStore{err: errStore}).ListUsers(t.Context(), request)

		require.ErrorIs(t, err, errStore)
	})
}
