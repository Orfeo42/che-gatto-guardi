package identity_test

import (
	"context"
	"errors"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/google/uuid"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db/dbtest"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/identity"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/identity/identitymock"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/problem"
)

const (
	localName  = "Local Admin"
	localEmail = "admin@example.com"
	localSub   = "local"
	requestURL = "/anything"
)

var errResolve = errors.New("resolve failed")

func TestMiddleware(t *testing.T) {
	t.Run("stores the resolved id in the context", func(t *testing.T) {
		want := uuid.New()
		var got uuid.UUID
		var found bool
		next := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			got, found = identity.UserID(r.Context())
			w.WriteHeader(http.StatusNoContent)
		})
		rec := httptest.NewRecorder()
		req := httptest.NewRequestWithContext(t.Context(), http.MethodGet, requestURL, nil)

		identity.Middleware(&identitymock.MockResolver{
			ResolveFunc: func(*http.Request) (uuid.UUID, error) { return want, nil },
		})(next).ServeHTTP(rec, req)

		assert.Equal(t, http.StatusNoContent, rec.Code)
		assert.True(t, found)
		assert.Equal(t, want, got)
	})

	t.Run("resolver error returns 401 problem", func(t *testing.T) {
		called := false
		next := http.HandlerFunc(func(http.ResponseWriter, *http.Request) {
			called = true
		})
		rec := httptest.NewRecorder()
		req := httptest.NewRequestWithContext(t.Context(), http.MethodGet, requestURL, nil)

		identity.Middleware(&identitymock.MockResolver{
			ResolveFunc: func(*http.Request) (uuid.UUID, error) { return uuid.Nil, errResolve },
		})(next).ServeHTTP(rec, req)

		assert.Equal(t, http.StatusUnauthorized, rec.Code)
		assert.Equal(t, problem.ContentType, rec.Header().Get("Content-Type"))
		assert.False(t, called)
	})
}

func TestUserID(t *testing.T) {
	_, found := identity.UserID(t.Context())

	assert.False(t, found)
}

func TestNewLocal(t *testing.T) {
	t.Run("upserts the local admin and resolves its id", func(t *testing.T) {
		queries := db.New(dbtest.NewTx(t))

		local, err := identity.NewLocal(t.Context(), queries, config.LocalUser{Name: localName, Email: localEmail})
		require.NoError(t, err)
		id, err := local.Resolve(httptest.NewRequestWithContext(t.Context(), http.MethodGet, requestURL, nil))

		require.NoError(t, err)
		stored, err := queries.GetUser(t.Context(), id)
		require.NoError(t, err)
		assert.Equal(t, localSub, stored.OidcSubject)
		assert.Equal(t, localName, stored.Name)
		assert.Equal(t, localEmail, stored.Email)
		assert.Equal(t, db.UserRoleAdmin, stored.Role)
	})

	t.Run("store error is returned", func(t *testing.T) {
		queries := db.New(dbtest.NewTx(t))
		canceled, cancel := context.WithCancel(t.Context())
		cancel()

		_, err := identity.NewLocal(canceled, queries, config.LocalUser{})

		require.ErrorIs(t, err, context.Canceled)
	})
}
