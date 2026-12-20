package server_test

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/google/uuid"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/problem"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/server"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/users"
)

const (
	webOrigin   = "http://localhost:8090"
	otherOrigin = "http://evil.example.com"
	userName    = "Ada"
	userEmail   = "ada@example.com"
	userCount   = 5
	defaultPage = 50

	headerOrigin        = "Origin"
	headerRequestMethod = "Access-Control-Request-Method"
	headerAllowOrigin   = "Access-Control-Allow-Origin"
)

type fakeStore struct {
	user      db.User
	gotParams db.ListUsersParams
}

func (f *fakeStore) GetUser(context.Context, uuid.UUID) (db.User, error) {
	return f.user, nil
}

func (f *fakeStore) ListUsers(_ context.Context, arg db.ListUsersParams) ([]db.User, error) {
	f.gotParams = arg

	return []db.User{f.user}, nil
}

func (f *fakeStore) CountUsers(context.Context) (int64, error) {
	return userCount, nil
}

type fixedResolver struct {
	id uuid.UUID
}

func (f fixedResolver) Resolve(*http.Request) (uuid.UUID, error) {
	return f.id, nil
}

func newHandler(t *testing.T, store *fakeStore) http.Handler {
	t.Helper()

	handler, err := server.New(users.NewHandlers(store), fixedResolver{id: store.user.ID}, webOrigin)
	require.NoError(t, err)

	return handler
}

func do(t *testing.T, handler http.Handler, method, target string, headers map[string]string) *httptest.ResponseRecorder {
	t.Helper()

	req := httptest.NewRequestWithContext(t.Context(), method, target, nil)
	for key, value := range headers {
		req.Header.Set(key, value)
	}
	rec := httptest.NewRecorder()
	handler.ServeHTTP(rec, req)

	return rec
}

func TestServer(t *testing.T) {
	store := &fakeStore{user: db.User{ID: uuid.New(), Name: userName, Email: userEmail, Role: db.UserRoleAdmin}}
	handler := newHandler(t, store)

	t.Run("GET /me returns the resolved user", func(t *testing.T) {
		rec := do(t, handler, http.MethodGet, "/api/v1/me", nil)

		require.Equal(t, http.StatusOK, rec.Code)
		var got api.User
		require.NoError(t, json.NewDecoder(rec.Body).Decode(&got))
		assert.Equal(t, store.user.ID, got.Id)
		assert.Equal(t, userName, got.Name)
	})

	t.Run("GET /users applies the spec defaults", func(t *testing.T) {
		rec := do(t, handler, http.MethodGet, "/api/v1/users", nil)

		require.Equal(t, http.StatusOK, rec.Code)
		assert.Equal(t, db.ListUsersParams{PageLimit: defaultPage, PageOffset: 0}, store.gotParams)
	})

	problems := []struct {
		name   string
		method string
		target string
		status int
	}{
		{name: "limit out of range", method: http.MethodGet, target: "/api/v1/users?limit=0", status: http.StatusBadRequest},
		{name: "malformed path id", method: http.MethodGet, target: "/api/v1/customers/not-a-uuid", status: http.StatusBadRequest},
		{name: "unimplemented operation", method: http.MethodGet, target: "/api/v1/customers", status: http.StatusNotImplemented},
		{name: "unknown route", method: http.MethodGet, target: "/api/v1/unknown", status: http.StatusNotFound},
	}
	for _, tt := range problems {
		t.Run(tt.name+" returns problem", func(t *testing.T) {
			rec := do(t, handler, tt.method, tt.target, nil)

			assert.Equal(t, tt.status, rec.Code)
			assert.Equal(t, problem.ContentType, rec.Header().Get("Content-Type"))
		})
	}

	t.Run("preflight from the web origin is allowed", func(t *testing.T) {
		rec := do(t, handler, http.MethodOptions, "/api/v1/users", map[string]string{
			headerOrigin:        webOrigin,
			headerRequestMethod: http.MethodGet,
		})

		assert.Equal(t, webOrigin, rec.Header().Get(headerAllowOrigin))
	})

	t.Run("preflight from another origin is not allowed", func(t *testing.T) {
		rec := do(t, handler, http.MethodOptions, "/api/v1/users", map[string]string{
			headerOrigin:        otherOrigin,
			headerRequestMethod: http.MethodGet,
		})

		assert.Empty(t, rec.Header().Get(headerAllowOrigin))
	})
}
