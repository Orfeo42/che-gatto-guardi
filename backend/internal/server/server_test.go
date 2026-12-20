package server_test

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"maps"
	"mime/multipart"
	"net/http"
	"net/http/httptest"
	"slices"
	"strings"
	"testing"

	"github.com/getkin/kin-openapi/openapi3"
	"github.com/google/uuid"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/customers"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/dogs"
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

var boundExemptFormats = []string{"uuid", "date", "date-time", "binary"}

var errUnclassified = errors.New("unclassified failure")

type fakeStore struct {
	user      db.User
	gotParams db.ListUsersParams
	getErr    error
}

func (f *fakeStore) GetUser(context.Context, uuid.UUID) (db.User, error) {
	return f.user, f.getErr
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

	handler, err := server.New(server.Handlers{Users: users.NewHandlers(store)}, fixedResolver{id: store.user.ID}, webOrigin)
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
		{name: "unimplemented operation", method: http.MethodGet, target: "/api/v1/invoices", status: http.StatusNotImplemented},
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

func TestServerErrorMapping(t *testing.T) {
	tests := []struct {
		name   string
		err    error
		status int
	}{
		{name: "not found", err: apperr.ErrNotFound, status: http.StatusNotFound},
		{name: "conflict", err: apperr.ErrConflict, status: http.StatusConflict},
		{name: "foreign key", err: apperr.ErrForeignKey, status: http.StatusConflict},
		{name: "invalid", err: apperr.ErrInvalid, status: http.StatusUnprocessableEntity},
		{name: "too large", err: apperr.ErrTooLarge, status: http.StatusRequestEntityTooLarge},
		{name: "unsupported media", err: apperr.ErrUnsupportedMedia, status: http.StatusUnsupportedMediaType},
		{name: "upstream", err: fmt.Errorf("put object: %w", errors.Join(apperr.ErrUpstream, errUnclassified)), status: http.StatusBadGateway},
		{name: "wrapped classified error", err: fmt.Errorf("get user: %w", apperr.ErrNotFound), status: http.StatusNotFound},
		{name: "unclassified error", err: errUnclassified, status: http.StatusInternalServerError},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &fakeStore{user: db.User{ID: uuid.New()}, getErr: tt.err}

			rec := do(t, newHandler(t, store), http.MethodGet, "/api/v1/me", nil)

			assert.Equal(t, tt.status, rec.Code)
			assert.Equal(t, problem.ContentType, rec.Header().Get("Content-Type"))
			assert.NotContains(t, rec.Body.String(), tt.err.Error())
		})
	}
}

func TestServerRejectsInvalidInputBeforeHandlers(t *testing.T) {
	const (
		customersPath = "/api/v1/customers"
		offsetTooBig  = "2147483648"
		offsetNeg     = "-1"
	)
	addressesPath := customersPath + "/" + uuid.NewString() + "/addresses"
	negativePrice := `{"service_id":"` + uuid.NewString() + `","price":{"amount_minor":-1,"currency":"EUR"},"valid_from":"2026-01-01"}`
	dogsPath := customersPath + "/" + uuid.NewString() + "/dogs"
	paddedAddress := `{"label":"Home","street":" Via Roma 1","city":"Roma","zip":"00100"}`

	tests := []struct {
		name   string
		method string
		target string
		body   string
	}{
		{name: "empty customer name", method: http.MethodPost, target: customersPath, body: `{"name":""}`},
		{name: "blank customer name", method: http.MethodPost, target: customersPath, body: `{"name":"   "}`},
		{name: "leading space customer name", method: http.MethodPost, target: customersPath, body: `{"name":" Rossi"}`},
		{name: "trailing space customer name", method: http.MethodPost, target: customersPath, body: `{"name":"Rossi "}`},
		{name: "padded address street", method: http.MethodPost, target: addressesPath, body: paddedAddress},
		{name: "negative price amount", method: http.MethodPost, target: "/api/v1/dogs/" + uuid.NewString() + "/prices", body: negativePrice},
		{name: "blank dog name", method: http.MethodPost, target: dogsPath, body: `{"name":"   "}`},
		{name: "padded dog name", method: http.MethodPost, target: dogsPath, body: `{"name":"Rex "}`},
		{name: "offset above int32", method: http.MethodGet, target: customersPath + "?offset=" + offsetTooBig},
		{name: "negative offset", method: http.MethodGet, target: customersPath + "?offset=" + offsetNeg},
	}

	handler, err := server.New(
		server.Handlers{Users: users.NewHandlers(&fakeStore{}), Customers: customers.NewHandlers(nil), Dogs: dogs.NewHandlers(nil, nil)},
		fixedResolver{id: uuid.New()},
		webOrigin,
	)
	require.NoError(t, err)

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			req := httptest.NewRequestWithContext(t.Context(), tt.method, tt.target, strings.NewReader(tt.body))
			req.Header.Set("Content-Type", "application/json")
			rec := httptest.NewRecorder()

			handler.ServeHTTP(rec, req)

			assert.Equal(t, http.StatusBadRequest, rec.Code)
			assert.Equal(t, problem.ContentType, rec.Header().Get("Content-Type"))
		})
	}
}

func TestServerRejectsTooLongText(t *testing.T) {
	const (
		customersPath = "/api/v1/customers"
		nameMaxLength = 200
		zipMaxLength  = 20
		paddingChar   = "a"
		multiByteChar = "à"
	)
	addressesPath := customersPath + "/" + uuid.NewString() + "/addresses"

	handler, err := server.New(
		server.Handlers{Users: users.NewHandlers(&fakeStore{}), Customers: customers.NewHandlers(nil)},
		fixedResolver{id: uuid.New()},
		webOrigin,
	)
	require.NoError(t, err)

	post := func(t *testing.T, target, body string) *httptest.ResponseRecorder {
		t.Helper()
		req := httptest.NewRequestWithContext(t.Context(), http.MethodPost, target, strings.NewReader(body))
		req.Header.Set("Content-Type", "application/json")
		rec := httptest.NewRecorder()
		handler.ServeHTTP(rec, req)

		return rec
	}

	t.Run("customer name over the limit is rejected", func(t *testing.T) {
		rec := post(t, customersPath, `{"name":"`+strings.Repeat(paddingChar, nameMaxLength+1)+`"}`)

		assert.Equal(t, http.StatusBadRequest, rec.Code)
		assert.Equal(t, problem.ContentType, rec.Header().Get("Content-Type"))
	})

	t.Run("text at the limit passes validation", func(t *testing.T) {
		rec := post(t, customersPath, `{"name":"`+strings.Repeat(paddingChar, nameMaxLength)+`"}`)

		assert.NotEqual(t, http.StatusBadRequest, rec.Code)
	})

	t.Run("address zip over the limit is rejected", func(t *testing.T) {
		rec := post(t, addressesPath, `{"label":"Home","street":"Via Roma 1","city":"Roma","zip":"`+strings.Repeat("1", zipMaxLength+1)+`"}`)

		assert.Equal(t, http.StatusBadRequest, rec.Code)
		assert.Equal(t, problem.ContentType, rec.Header().Get("Content-Type"))
	})

	t.Run("address zip at the limit passes validation", func(t *testing.T) {
		rec := post(t, addressesPath, `{"label":"Home","street":"Via Roma 1","city":"Roma","zip":"`+strings.Repeat("1", zipMaxLength)+`"}`)

		assert.NotEqual(t, http.StatusBadRequest, rec.Code)
	})

	t.Run("multi-byte name at the character limit passes validation", func(t *testing.T) {
		rec := post(t, customersPath, `{"name":"`+strings.Repeat(multiByteChar, nameMaxLength)+`"}`)

		assert.NotEqual(t, http.StatusBadRequest, rec.Code)
	})

	t.Run("multi-byte name over the character limit is rejected", func(t *testing.T) {
		rec := post(t, customersPath, `{"name":"`+strings.Repeat(multiByteChar, nameMaxLength+1)+`"}`)

		assert.Equal(t, http.StatusBadRequest, rec.Code)
		assert.Equal(t, problem.ContentType, rec.Header().Get("Content-Type"))
	})
}

type panicStore struct {
	fakeStore
	value error
}

func (p *panicStore) GetUser(context.Context, uuid.UUID) (db.User, error) {
	panic(p.value)
}

func TestServerRecoversPanics(t *testing.T) {
	const (
		customersPath = "/api/v1/customers"
		mePath        = "/api/v1/me"
		panicMessage  = "boom"
	)

	t.Run("a panicking handler yields a problem+json 500", func(t *testing.T) {
		handler, err := server.New(
			server.Handlers{Users: users.NewHandlers(&fakeStore{}), Customers: customers.NewHandlers(nil)},
			fixedResolver{id: uuid.New()},
			webOrigin,
		)
		require.NoError(t, err)
		req := httptest.NewRequestWithContext(t.Context(), http.MethodPost, customersPath, strings.NewReader(`{"name":"Ada"}`))
		req.Header.Set("Content-Type", "application/json")
		rec := httptest.NewRecorder()

		require.NotPanics(t, func() { handler.ServeHTTP(rec, req) })

		assert.Equal(t, http.StatusInternalServerError, rec.Code)
		assert.Equal(t, problem.ContentType, rec.Header().Get("Content-Type"))
		assert.NotContains(t, rec.Body.String(), panicMessage)
	})

	t.Run("a recovered panic keeps the CORS header", func(t *testing.T) {
		handler, err := server.New(
			server.Handlers{Users: users.NewHandlers(&fakeStore{}), Customers: customers.NewHandlers(nil)},
			fixedResolver{id: uuid.New()},
			webOrigin,
		)
		require.NoError(t, err)
		req := httptest.NewRequestWithContext(t.Context(), http.MethodPost, customersPath, strings.NewReader(`{"name":"Ada"}`))
		req.Header.Set("Content-Type", "application/json")
		req.Header.Set(headerOrigin, webOrigin)
		rec := httptest.NewRecorder()

		require.NotPanics(t, func() { handler.ServeHTTP(rec, req) })

		assert.Equal(t, http.StatusInternalServerError, rec.Code)
		assert.Equal(t, webOrigin, rec.Header().Get(headerAllowOrigin))
	})

	t.Run("a panic with a value yields a problem+json 500", func(t *testing.T) {
		handler, err := server.New(
			server.Handlers{Users: users.NewHandlers(&panicStore{value: errors.New(panicMessage)})},
			fixedResolver{id: uuid.New()},
			webOrigin,
		)
		require.NoError(t, err)

		var rec *httptest.ResponseRecorder
		require.NotPanics(t, func() { rec = do(t, handler, http.MethodGet, mePath, nil) })

		assert.Equal(t, http.StatusInternalServerError, rec.Code)
		assert.Equal(t, problem.ContentType, rec.Header().Get("Content-Type"))
		assert.NotContains(t, rec.Body.String(), panicMessage)
	})

	t.Run("http.ErrAbortHandler is re-panicked", func(t *testing.T) {
		handler, err := server.New(
			server.Handlers{Users: users.NewHandlers(&panicStore{value: http.ErrAbortHandler})},
			fixedResolver{id: uuid.New()},
			webOrigin,
		)
		require.NoError(t, err)

		assert.PanicsWithValue(t, http.ErrAbortHandler, func() { do(t, handler, http.MethodGet, mePath, nil) })
	})
}

func TestSpecBoundsRequestText(t *testing.T) {
	spec, err := api.GetSpec()
	require.NoError(t, err)

	unbounded := map[string]bool{}
	var walk func(owner string, schema *openapi3.Schema, seen map[*openapi3.Schema]bool)
	walk = func(owner string, schema *openapi3.Schema, seen map[*openapi3.Schema]bool) {
		if schema == nil || seen[schema] {
			return
		}
		seen[schema] = true
		if schema.Type.Is(openapi3.TypeString) &&
			schema.MaxLength == nil &&
			len(schema.Enum) == 0 &&
			!slices.Contains(boundExemptFormats, schema.Format) {
			unbounded[owner] = true
		}
		for name, ref := range schema.Properties {
			walk(owner+"."+name, ref.Value, seen)
		}
		if schema.Items != nil {
			walk(owner+"[]", schema.Items.Value, seen)
		}
		if schema.AdditionalProperties.Schema != nil {
			walk(owner+"{}", schema.AdditionalProperties.Schema.Value, seen)
		}
		for _, group := range []openapi3.SchemaRefs{schema.AllOf, schema.OneOf, schema.AnyOf} {
			for _, ref := range group {
				walk(owner, ref.Value, seen)
			}
		}
	}

	for path, item := range spec.Paths.Map() {
		for method, operation := range item.Operations() {
			if operation.RequestBody == nil {
				continue
			}
			for _, media := range operation.RequestBody.Value.Content {
				walk(method+" "+path, media.Schema.Value, map[*openapi3.Schema]bool{})
			}
		}
	}

	assert.Empty(t, slices.Sorted(maps.Keys(unbounded)))
}

func TestSpecDocumentsMappedStatuses(t *testing.T) {
	spec, err := api.GetSpec()
	require.NoError(t, err)

	t.Run("mutations document conflict and unprocessable", func(t *testing.T) {
		var missing []string
		for path, item := range spec.Paths.Map() {
			for method, operation := range item.Operations() {
				if method == http.MethodGet {
					continue
				}
				for _, status := range []int{http.StatusConflict, http.StatusUnprocessableEntity} {
					if operation.Responses.Status(status) == nil {
						missing = append(missing, fmt.Sprintf("%s %s (%s) lacks %d", method, path, operation.OperationID, status))
					}
				}
			}
		}

		assert.Empty(t, missing)
	})

	t.Run("operations with a path parameter document not found", func(t *testing.T) {
		var missing []string
		for path, item := range spec.Paths.Map() {
			if !strings.Contains(path, "{") {
				continue
			}
			for method, operation := range item.Operations() {
				if operation.Responses.Status(http.StatusNotFound) == nil {
					missing = append(missing, fmt.Sprintf("%s %s (%s) lacks %d", method, path, operation.OperationID, http.StatusNotFound))
				}
			}
		}

		assert.Empty(t, missing)
	})
}

func TestServerBodyLimit(t *testing.T) {
	const (
		customersPath = "/api/v1/customers"
		jsonPrefix    = `{"name":"`
		jsonSuffix    = `"}`
		junkField     = "junk"
		photoField    = "photo"
		photoName     = "photo.png"
		contentJSON   = "application/json"
		paddingByte   = "a"
	)

	handler, err := server.New(
		server.Handlers{Users: users.NewHandlers(&fakeStore{}), Customers: customers.NewHandlers(nil), Dogs: dogs.NewHandlers(nil, nil)},
		fixedResolver{id: uuid.New()},
		webOrigin,
	)
	require.NoError(t, err)

	serve := func(t *testing.T, method, target, contentType string, body []byte) *httptest.ResponseRecorder {
		t.Helper()
		req := httptest.NewRequestWithContext(t.Context(), method, target, bytes.NewReader(body))
		req.Header.Set("Content-Type", contentType)
		rec := httptest.NewRecorder()
		handler.ServeHTTP(rec, req)

		return rec
	}

	t.Run("oversized JSON body is rejected", func(t *testing.T) {
		body := []byte(jsonPrefix + strings.Repeat(paddingByte, server.MaxBodyBytes) + jsonSuffix)

		rec := serve(t, http.MethodPost, customersPath, contentJSON, body)

		assert.Equal(t, http.StatusRequestEntityTooLarge, rec.Code)
		assert.Equal(t, problem.ContentType, rec.Header().Get("Content-Type"))
	})

	t.Run("body just under the limit is not rejected by the limit", func(t *testing.T) {
		padding := server.MaxBodyBytes - len(jsonPrefix) - len(jsonSuffix) - 1
		body := []byte(jsonPrefix + " " + strings.Repeat(paddingByte, padding-1) + jsonSuffix)
		require.Less(t, len(body), server.MaxBodyBytes)

		rec := serve(t, http.MethodPost, customersPath, contentJSON, body)

		assert.Equal(t, http.StatusBadRequest, rec.Code)
	})

	t.Run("multipart with a large leading part is rejected", func(t *testing.T) {
		var buf bytes.Buffer
		writer := multipart.NewWriter(&buf)
		junk, err := writer.CreateFormField(junkField)
		require.NoError(t, err)
		_, err = junk.Write(bytes.Repeat([]byte(paddingByte), server.MaxBodyBytes))
		require.NoError(t, err)
		photo, err := writer.CreateFormFile(photoField, photoName)
		require.NoError(t, err)
		_, err = photo.Write([]byte(paddingByte))
		require.NoError(t, err)
		require.NoError(t, writer.Close())

		rec := serve(t, http.MethodPut, "/api/v1/dogs/"+uuid.NewString()+"/photo", writer.FormDataContentType(), buf.Bytes())

		assert.Equal(t, http.StatusRequestEntityTooLarge, rec.Code)
		assert.Equal(t, problem.ContentType, rec.Header().Get("Content-Type"))
	})
}
