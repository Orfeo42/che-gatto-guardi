package devices_test

import (
	"context"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db/dbtest"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/devices"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/identity"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/identity/identitymock"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/users"
)

const (
	userName       = "Ada"
	userEmail      = "ada@example.com"
	requestURL     = "/anything"
	maxTokenLength = 4096
)

type env struct {
	tx       pgx.Tx
	queries  *db.Queries
	handlers *devices.Handlers
}

func newEnv(t *testing.T) env {
	t.Helper()
	tx := dbtest.NewTx(t)
	queries := db.New(tx)

	return env{tx: tx, queries: queries, handlers: devices.NewHandlers(queries)}
}

func (e env) createUser(t *testing.T) uuid.UUID {
	t.Helper()
	user, err := e.queries.UpsertUser(t.Context(), db.UpsertUserParams{
		OidcSubject: "subject-" + uuid.NewString(),
		Name:        userName,
		Email:       userEmail,
		Role:        db.UserRoleSitter,
	})
	require.NoError(t, err)

	return user.ID
}

func (e env) register(t *testing.T, userID uuid.UUID, input api.DeviceInput) api.Device {
	t.Helper()
	response, err := e.handlers.RegisterDevice(idContext(t, userID), api.RegisterDeviceRequestObject{Body: &input})
	require.NoError(t, err)
	device, ok := response.(api.RegisterDevice200JSONResponse)
	require.True(t, ok)

	return api.Device(device)
}

func (e env) list(t *testing.T, userID uuid.UUID) []db.Device {
	t.Helper()
	rows, err := e.tx.Query(t.Context(), "SELECT * FROM devices WHERE user_id = @user_id ORDER BY created_at, id", pgx.NamedArgs{"user_id": userID})
	require.NoError(t, err)
	found, err := pgx.CollectRows(rows, pgx.RowToStructByName[db.Device])
	require.NoError(t, err)

	return found
}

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

func newToken() string {
	return "token-" + uuid.NewString()
}

func TestRegisterDevice(t *testing.T) {
	t.Run("stores a new device for the current user", func(t *testing.T) {
		e := newEnv(t)
		userID := e.createUser(t)
		token := newToken()

		device := e.register(t, userID, api.DeviceInput{Token: token, Platform: api.Android, Locale: api.It})

		assert.Equal(t, api.Android, device.Platform)
		assert.Equal(t, api.It, device.Locale)
		stored := e.list(t, userID)
		require.Len(t, stored, 1)
		assert.Equal(t, device.Id, stored[0].ID)
		assert.Equal(t, token, stored[0].Token)
	})

	t.Run("a known token keeps its id and moves to the current user", func(t *testing.T) {
		e := newEnv(t)
		previousUser, currentUser := e.createUser(t), e.createUser(t)
		token := newToken()
		first := e.register(t, previousUser, api.DeviceInput{Token: token, Platform: api.Android, Locale: api.It})

		second := e.register(t, currentUser, api.DeviceInput{Token: token, Platform: api.Web, Locale: api.En})

		assert.Equal(t, api.Device{Id: first.Id, Platform: api.Web, Locale: api.En}, second)
		assert.Empty(t, e.list(t, previousUser))
		require.Len(t, e.list(t, currentUser), 1)
	})

	t.Run("a user can have several devices", func(t *testing.T) {
		e := newEnv(t)
		userID := e.createUser(t)

		first := e.register(t, userID, api.DeviceInput{Token: newToken(), Platform: api.Android, Locale: api.It})
		second := e.register(t, userID, api.DeviceInput{Token: newToken(), Platform: api.Web, Locale: api.It})

		assert.NotEqual(t, first.Id, second.Id)
		assert.Len(t, e.list(t, userID), 2)
	})

	t.Run("accepts the longest token of the contract", func(t *testing.T) {
		e := newEnv(t)
		userID := e.createUser(t)
		var token strings.Builder
		for token.Len() < maxTokenLength {
			token.WriteString(uuid.NewString())
		}

		e.register(t, userID, api.DeviceInput{Token: token.String()[:maxTokenLength], Platform: api.Web, Locale: api.It})

		assert.Len(t, e.list(t, userID), 1)
	})

	for name, token := range map[string]string{"spaces": "not a token", "characters outside ASCII": "tokèn", "control characters": "token\x01"} {
		t.Run("a token with "+name+" is invalid", func(t *testing.T) {
			e := newEnv(t)
			userID := e.createUser(t)

			_, err := e.handlers.RegisterDevice(idContext(t, userID), api.RegisterDeviceRequestObject{
				Body: &api.DeviceInput{Token: token, Platform: api.Web, Locale: api.It},
			})

			require.ErrorIs(t, err, apperr.ErrInvalid)
			require.Equal(t, apperr.ReasonInvalid, apperr.ReasonOf(err))
		})
	}

	t.Run("missing identity returns error", func(t *testing.T) {
		_, err := devices.NewHandlers(nil).RegisterDevice(t.Context(), api.RegisterDeviceRequestObject{})

		require.ErrorIs(t, err, users.ErrNoIdentity)
	})
}

func TestDeleteDevice(t *testing.T) {
	t.Run("deletes a device of the current user", func(t *testing.T) {
		e := newEnv(t)
		userID := e.createUser(t)
		device := e.register(t, userID, api.DeviceInput{Token: newToken(), Platform: api.Web, Locale: api.It})

		response, err := e.handlers.DeleteDevice(idContext(t, userID), api.DeleteDeviceRequestObject{DeviceId: device.Id})

		require.NoError(t, err)
		assert.IsType(t, api.DeleteDevice204Response{}, response)
		assert.Empty(t, e.list(t, userID))
	})

	t.Run("the device of another user is not found and stays", func(t *testing.T) {
		e := newEnv(t)
		owner, stranger := e.createUser(t), e.createUser(t)
		device := e.register(t, owner, api.DeviceInput{Token: newToken(), Platform: api.Web, Locale: api.It})

		_, err := e.handlers.DeleteDevice(idContext(t, stranger), api.DeleteDeviceRequestObject{DeviceId: device.Id})

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
		assert.Len(t, e.list(t, owner), 1)
	})

	t.Run("an unknown device is not found", func(t *testing.T) {
		e := newEnv(t)

		_, err := e.handlers.DeleteDevice(idContext(t, e.createUser(t)), api.DeleteDeviceRequestObject{DeviceId: uuid.New()})

		require.ErrorIs(t, err, apperr.ErrNotFound)
	})

	t.Run("missing identity returns error", func(t *testing.T) {
		_, err := devices.NewHandlers(nil).DeleteDevice(t.Context(), api.DeleteDeviceRequestObject{})

		require.ErrorIs(t, err, users.ErrNoIdentity)
	})
}

func TestDeletingAUserDeletesItsDevices(t *testing.T) {
	e := newEnv(t)
	userID := e.createUser(t)
	e.register(t, userID, api.DeviceInput{Token: newToken(), Platform: api.Web, Locale: api.It})

	_, err := e.tx.Exec(t.Context(), "DELETE FROM users WHERE id = @id", pgx.NamedArgs{"id": userID})

	require.NoError(t, err)
	assert.Empty(t, e.list(t, userID))
}
