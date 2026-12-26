package server_test

import (
	"bytes"
	"cmp"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"maps"
	"mime/multipart"
	"net/http"
	"net/http/httptest"
	"slices"
	"strings"
	"sync"
	"testing"
	"testing/iotest"
	"time"

	"github.com/getkin/kin-openapi/openapi3"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/appointments"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/customers"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db/dbmock"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db/dbtest"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/devices"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/dogs"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/identity/identitymock"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/problem"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/server"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/settings"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/storage"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/storage/storagemock"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/users"
)

const (
	webOrigin   = "http://localhost:8090"
	otherOrigin = "http://evil.example.com"
	userName    = "Ada"
	userEmail   = "ada@example.com"
	userCount   = 5
	currency    = "CHF"
	defaultPage = 50

	headerOrigin        = "Origin"
	headerRequestMethod = "Access-Control-Request-Method"
	headerAllowOrigin   = "Access-Control-Allow-Origin"

	streamedBytes = 64 * 1024

	previewPrice = 900
)

var boundExemptFormats = []string{"uuid", "date", "date-time", "binary"}

var errUnclassified = errors.New("unclassified failure")

type contextError struct{}

func (contextError) Error() string { return "failure with context" }

func (contextError) LogAttrs() []slog.Attr {
	return []slog.Attr{slog.String("subject", "the-subject")}
}

func fixedResolver(id uuid.UUID) *identitymock.MockResolver {
	return &identitymock.MockResolver{
		ResolveFunc: func(*http.Request) (uuid.UUID, error) { return id, nil },
	}
}

func newHandler(t *testing.T, queries *db.Queries, userID uuid.UUID) http.Handler {
	t.Helper()

	handler, err := server.New(server.Handlers{Users: users.NewHandlers(queries)}, fixedResolver(userID), webOrigin)
	require.NoError(t, err)

	return handler
}

func newFailingDB(failure error) *db.Queries {
	return db.New(&dbmock.MockDBTX{
		QueryRowFunc: func(context.Context, string, ...any) pgx.Row {
			return &dbmock.MockRow{ScanFunc: func(...any) error { return failure }}
		},
	})
}

func newPanickingDB(value error) *db.Queries {
	return db.New(&dbmock.MockDBTX{
		QueryRowFunc: func(context.Context, string, ...any) pgx.Row { panic(value) },
	})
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

func assertProblemStatus(t *testing.T, handler http.Handler, target string, status int) {
	t.Helper()

	rec := do(t, handler, http.MethodGet, target, nil)

	assert.Equal(t, status, rec.Code)
	assert.Equal(t, problem.ContentType, rec.Header().Get("Content-Type"))
}

func TestServer(t *testing.T) {
	handler := newHandler(t, nil, uuid.New())

	t.Run("GET /me returns the resolved user", func(t *testing.T) {
		queries := db.New(dbtest.NewTx(t))
		user, err := queries.UpsertUser(t.Context(), db.UpsertUserParams{
			OidcSubject: "subject-" + uuid.NewString(),
			Name:        userName,
			Email:       userEmail,
			Role:        db.UserRoleAdmin,
		})
		require.NoError(t, err)

		rec := do(t, newHandler(t, queries, user.ID), http.MethodGet, "/api/v1/me", nil)

		require.Equal(t, http.StatusOK, rec.Code)
		var got api.User
		require.NoError(t, json.NewDecoder(rec.Body).Decode(&got))
		assert.Equal(t, user.ID, got.Id)
		assert.Equal(t, userName, got.Name)
	})

	t.Run("GET /settings returns the configured currency", func(t *testing.T) {
		settingsHandler, err := server.New(server.Handlers{Settings: settings.NewHandlers(currency, nil)}, fixedResolver(uuid.New()), webOrigin)
		require.NoError(t, err)

		rec := do(t, settingsHandler, http.MethodGet, "/api/v1/settings", nil)

		require.Equal(t, http.StatusOK, rec.Code)
		assert.NotContains(t, rec.Body.String(), "push")
		var got api.Settings
		require.NoError(t, json.NewDecoder(rec.Body).Decode(&got))
		assert.Equal(t, currency, got.DefaultCurrency)
	})

	t.Run("GET /users applies the spec defaults", func(t *testing.T) {
		dbtx := &dbmock.MockDBTX{
			QueryFunc: func(context.Context, string, ...any) (pgx.Rows, error) {
				return &dbmock.MockRows{
					NextFunc:  func() bool { return false },
					ErrFunc:   func() error { return nil },
					CloseFunc: func() {},
				}, nil
			},
			QueryRowFunc: func(context.Context, string, ...any) pgx.Row {
				return &dbmock.MockRow{ScanFunc: func(dest ...any) error {
					*dest[0].(*int64) = userCount

					return nil
				}}
			},
		}

		rec := do(t, newHandler(t, db.New(dbtx), uuid.New()), http.MethodGet, "/api/v1/users", nil)

		require.Equal(t, http.StatusOK, rec.Code)
		require.Len(t, dbtx.QueryCalls(), 1)
		assert.Equal(t, []any{int32(0), int32(defaultPage)}, dbtx.QueryCalls()[0].IfaceVals)
	})

	t.Run("limit out of range returns problem", func(t *testing.T) {
		assertProblemStatus(t, handler, "/api/v1/users?limit=0", http.StatusBadRequest)
	})

	t.Run("malformed path id returns problem", func(t *testing.T) {
		assertProblemStatus(t, handler, "/api/v1/customers/not-a-uuid", http.StatusBadRequest)
	})

	t.Run("unknown route returns problem", func(t *testing.T) {
		assertProblemStatus(t, handler, "/api/v1/unknown", http.StatusNotFound)
	})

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

func assertErrorMapped(t *testing.T, failure error, status int) {
	t.Helper()

	rec := do(t, newHandler(t, newFailingDB(failure), uuid.New()), http.MethodGet, "/api/v1/me", nil)

	assert.Equal(t, status, rec.Code)
	assert.Equal(t, problem.ContentType, rec.Header().Get("Content-Type"))
	assert.NotContains(t, rec.Body.String(), failure.Error())
}

func TestServerErrorMapping(t *testing.T) {
	t.Run("not found", func(t *testing.T) {
		assertErrorMapped(t, apperr.With(apperr.ReasonNotFound, apperr.ErrNotFound), http.StatusNotFound)
	})

	t.Run("conflict", func(t *testing.T) {
		assertErrorMapped(t, apperr.With(apperr.ReasonAlreadyExists, apperr.ErrConflict), http.StatusConflict)
	})

	t.Run("foreign key", func(t *testing.T) {
		assertErrorMapped(t, apperr.With(apperr.ReasonStillReferenced, apperr.ErrForeignKey), http.StatusConflict)
	})

	t.Run("invalid", func(t *testing.T) {
		assertErrorMapped(t, fmt.Errorf("check input: %w", apperr.With(apperr.ReasonInvalid, apperr.ErrInvalid)), http.StatusUnprocessableEntity)
	})

	t.Run("too large", func(t *testing.T) {
		assertErrorMapped(t, apperr.With(apperr.ReasonPayloadTooLarge, apperr.ErrTooLarge), http.StatusRequestEntityTooLarge)
	})

	t.Run("unsupported media", func(t *testing.T) {
		assertErrorMapped(t, apperr.With(apperr.ReasonUnsupportedMediaType, apperr.ErrUnsupportedMedia), http.StatusUnsupportedMediaType)
	})

	t.Run("upstream", func(t *testing.T) {
		assertErrorMapped(t, fmt.Errorf("put object: %w", apperr.With(apperr.ReasonStorageUnavailable, errors.Join(apperr.ErrUpstream, errUnclassified))), http.StatusBadGateway)
	})

	t.Run("wrapped classified error", func(t *testing.T) {
		assertErrorMapped(t, fmt.Errorf("get user: %w", apperr.With(apperr.ReasonNotFound, apperr.ErrNotFound)), http.StatusNotFound)
	})

	t.Run("unclassified error", func(t *testing.T) {
		assertErrorMapped(t, errUnclassified, http.StatusInternalServerError)
	})
}

func TestServerRejectsInvalidInputBeforeHandlers(t *testing.T) {
	const (
		customersPath = "/api/v1/customers"
		servicesPath  = "/api/v1/services"
		offsetTooBig  = "2147483648"
		offsetNeg     = "-1"
	)
	addressesPath := customersPath + "/" + uuid.NewString() + "/addresses"
	negativePrice := `{"service_id":"` + uuid.NewString() + `","price":{"amount_minor":-1,"currency":"EUR"},"valid_from":"2026-01-01"}`
	dogsPath := customersPath + "/" + uuid.NewString() + "/dogs"
	paddedAddress := `{"label":"Home","street":" Via Roma 1","city":"Roma","zip":"00100"}`

	handler, err := server.New(
		server.Handlers{Users: users.NewHandlers(nil), Customers: customers.NewHandlers(nil), Dogs: dogs.NewHandlers(nil, nil)},
		fixedResolver(uuid.New()),
		webOrigin,
	)
	require.NoError(t, err)

	assertRejected := func(t *testing.T, method, target, body string) {
		t.Helper()
		req := httptest.NewRequestWithContext(t.Context(), method, target, strings.NewReader(body))
		req.Header.Set("Content-Type", "application/json")
		rec := httptest.NewRecorder()

		handler.ServeHTTP(rec, req)

		assert.Equal(t, http.StatusBadRequest, rec.Code)
		assert.Equal(t, problem.ContentType, rec.Header().Get("Content-Type"))
	}

	t.Run("empty customer name", func(t *testing.T) {
		assertRejected(t, http.MethodPost, customersPath, `{"name":""}`)
	})

	t.Run("blank customer name", func(t *testing.T) {
		assertRejected(t, http.MethodPost, customersPath, `{"name":"   "}`)
	})

	t.Run("leading space customer name", func(t *testing.T) {
		assertRejected(t, http.MethodPost, customersPath, `{"name":" Rossi"}`)
	})

	t.Run("trailing space customer name", func(t *testing.T) {
		assertRejected(t, http.MethodPost, customersPath, `{"name":"Rossi "}`)
	})

	t.Run("padded address street", func(t *testing.T) {
		assertRejected(t, http.MethodPost, addressesPath, paddedAddress)
	})

	t.Run("negative price amount", func(t *testing.T) {
		assertRejected(t, http.MethodPost, "/api/v1/dogs/"+uuid.NewString()+"/prices", negativePrice)
	})

	t.Run("blank dog name", func(t *testing.T) {
		assertRejected(t, http.MethodPost, dogsPath, `{"name":"   "}`)
	})

	t.Run("padded dog name", func(t *testing.T) {
		assertRejected(t, http.MethodPost, dogsPath, `{"name":"Rex "}`)
	})

	t.Run("billing step below the minimum", func(t *testing.T) {
		assertRejected(t, http.MethodPost, servicesPath, `{"name":"Walk","pricing":"hourly","default_price":{"amount_minor":500,"currency":"EUR"},"billing_step_minutes":0}`)
	})

	t.Run("billing step missing", func(t *testing.T) {
		assertRejected(t, http.MethodPost, servicesPath, `{"name":"Walk","pricing":"hourly","default_price":{"amount_minor":500,"currency":"EUR"}}`)
	})

	t.Run("billing step missing on update", func(t *testing.T) {
		assertRejected(t, http.MethodPut, servicesPath+"/"+uuid.NewString(), `{"name":"Walk","pricing":"hourly","default_price":{"amount_minor":500,"currency":"EUR"}}`)
	})

	t.Run("billing step above the maximum", func(t *testing.T) {
		assertRejected(t, http.MethodPost, servicesPath, `{"name":"Walk","pricing":"hourly","default_price":{"amount_minor":500,"currency":"EUR"},"billing_step_minutes":1441}`)
	})

	t.Run("offset above int32", func(t *testing.T) {
		assertRejected(t, http.MethodGet, customersPath+"?offset="+offsetTooBig, "")
	})

	t.Run("negative offset", func(t *testing.T) {
		assertRejected(t, http.MethodGet, customersPath+"?offset="+offsetNeg, "")
	})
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
		server.Handlers{Users: users.NewHandlers(nil), Customers: customers.NewHandlers(nil)},
		fixedResolver(uuid.New()),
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

func TestServerRecoversPanics(t *testing.T) {
	const (
		customersPath = "/api/v1/customers"
		mePath        = "/api/v1/me"
		panicMessage  = "boom"
	)

	t.Run("a panicking handler yields a problem+json 500", func(t *testing.T) {
		handler, err := server.New(
			server.Handlers{Users: users.NewHandlers(nil), Customers: customers.NewHandlers(nil)},
			fixedResolver(uuid.New()),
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
			server.Handlers{Users: users.NewHandlers(nil), Customers: customers.NewHandlers(nil)},
			fixedResolver(uuid.New()),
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
			server.Handlers{Users: users.NewHandlers(newPanickingDB(errors.New(panicMessage)))},
			fixedResolver(uuid.New()),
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
			server.Handlers{Users: users.NewHandlers(newPanickingDB(http.ErrAbortHandler))},
			fixedResolver(uuid.New()),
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
	const readOnlyExtension = "x-read-only"

	spec, err := api.GetSpec()
	require.NoError(t, err)

	t.Run("mutations document conflict and unprocessable", func(t *testing.T) {
		var missing []string
		for path, item := range spec.Paths.Map() {
			for method, operation := range item.Operations() {
				if method == http.MethodGet || operation.Extensions[readOnlyExtension] == true {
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
		server.Handlers{Users: users.NewHandlers(nil), Customers: customers.NewHandlers(nil), Dogs: dogs.NewHandlers(nil, nil)},
		fixedResolver(uuid.New()),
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

type watchedContext struct {
	context.Context
	waiting chan struct{}
	once    *sync.Once
}

func (c watchedContext) Done() <-chan struct{} {
	c.once.Do(func() { close(c.waiting) })

	return c.Context.Done()
}

const (
	uploadSlots       = 2
	unslottedBytes    = 64 * 1024
	largeUploadBytes  = 128 * 1024
	uploadReadTimeout = 60 * time.Second
	contentJSON       = "application/json"
	customersTarget   = "/api/v1/customers"
)

func multipartPhoto(t *testing.T, size int) ([]byte, string) {
	t.Helper()

	var body bytes.Buffer
	writer := multipart.NewWriter(&body)
	photo, err := writer.CreateFormFile("photo", "photo.png")
	require.NoError(t, err)
	_, err = photo.Write(bytes.Repeat([]byte("x"), size))
	require.NoError(t, err)
	require.NoError(t, writer.Close())

	return body.Bytes(), writer.FormDataContentType()
}

func paddedCustomer(size int) []byte {
	const customer = `{"name":"Ada"}`

	return []byte(customer + strings.Repeat(" ", size-len(customer)))
}

func newBlockingHandler(t *testing.T, reached chan struct{}, release chan error) http.Handler {
	t.Helper()

	resolver := &identitymock.MockResolver{ResolveFunc: func(r *http.Request) (uuid.UUID, error) {
		if r.Method == http.MethodGet {
			return uuid.Nil, errUnclassified
		}
		reached <- struct{}{}
		if failure := <-release; failure != nil {
			panic(failure)
		}

		return uuid.Nil, errUnclassified
	}}
	handler, err := server.New(
		server.Handlers{Customers: customers.NewHandlers(nil), Dogs: dogs.NewHandlers(nil, nil)},
		resolver,
		webOrigin,
	)
	require.NoError(t, err)

	return handler
}

func start(handler http.Handler, w http.ResponseWriter, req *http.Request) <-chan any {
	finished := make(chan any, 1)
	go func() {
		defer func() { finished <- recover() }()
		handler.ServeHTTP(w, req)
	}()

	return finished
}

func TestServerUploadSlots(t *testing.T) {
	body, contentType := multipartPhoto(t, largeUploadBytes)
	target := "/api/v1/dogs/" + uuid.NewString() + "/photo"

	upload := func(ctx context.Context) *http.Request {
		req := httptest.NewRequestWithContext(ctx, http.MethodPut, target, bytes.NewReader(body))
		req.Header.Set("Content-Type", contentType)

		return req
	}

	customer := func(ctx context.Context, size int) *http.Request {
		req := httptest.NewRequestWithContext(ctx, http.MethodPost, customersTarget, bytes.NewReader(paddedCustomer(size)))
		req.Header.Set("Content-Type", contentJSON)

		return req
	}

	fillSlots := func(t *testing.T, handler http.Handler, reached chan struct{}) []<-chan any {
		t.Helper()
		var running []<-chan any
		for range uploadSlots {
			running = append(running, start(handler, httptest.NewRecorder(), upload(t.Context())))
			<-reached
		}

		return running
	}

	watch := func(ctx context.Context) watchedContext {
		return watchedContext{Context: ctx, waiting: make(chan struct{}), once: &sync.Once{}}
	}

	assertWaits := func(t *testing.T, request func(context.Context) *http.Request) {
		t.Helper()
		reached := make(chan struct{}, uploadSlots+1)
		release := make(chan error)
		handler := newBlockingHandler(t, reached, release)
		running := fillSlots(t, handler, reached)
		ctx := watch(t.Context())

		running = append(running, start(handler, httptest.NewRecorder(), request(ctx)))

		<-ctx.waiting
		assert.Empty(t, reached)
		release <- nil
		<-reached
		for range uploadSlots {
			release <- nil
		}
		for _, finished := range running {
			assert.Nil(t, <-finished)
		}
	}

	t.Run("further upload waits until a slot is released", func(t *testing.T) {
		assertWaits(t, upload)
	})

	t.Run("large body of another media type takes a slot", func(t *testing.T) {
		assertWaits(t, func(ctx context.Context) *http.Request { return customer(ctx, unslottedBytes+1) })
	})

	t.Run("body of unknown length takes a slot", func(t *testing.T) {
		assertWaits(t, func(ctx context.Context) *http.Request {
			req := customer(ctx, unslottedBytes)
			req.ContentLength = -1

			return req
		})
	})

	t.Run("small body does not take a slot", func(t *testing.T) {
		reached := make(chan struct{}, uploadSlots+1)
		release := make(chan error)
		handler := newBlockingHandler(t, reached, release)
		running := fillSlots(t, handler, reached)

		running = append(running, start(handler, httptest.NewRecorder(), customer(t.Context(), unslottedBytes)))

		<-reached
		for range uploadSlots + 1 {
			release <- nil
		}
		for _, finished := range running {
			assert.Nil(t, <-finished)
		}
	})

	t.Run("request without a body is not blocked", func(t *testing.T) {
		reached := make(chan struct{}, uploadSlots)
		release := make(chan error)
		handler := newBlockingHandler(t, reached, release)
		running := fillSlots(t, handler, reached)

		rec := do(t, handler, http.MethodGet, "/api/v1/me", nil)

		assert.Equal(t, http.StatusUnauthorized, rec.Code)
		for range uploadSlots {
			release <- nil
		}
		for _, finished := range running {
			assert.Nil(t, <-finished)
		}
	})

	t.Run("cancelled waiting upload does not reach the next handler", func(t *testing.T) {
		reached := make(chan struct{}, uploadSlots+1)
		release := make(chan error)
		handler := newBlockingHandler(t, reached, release)
		running := fillSlots(t, handler, reached)
		cancelled, cancel := context.WithCancel(t.Context())
		ctx := watch(cancelled)
		finished := start(handler, httptest.NewRecorder(), upload(ctx))
		<-ctx.waiting

		cancel()

		assert.Nil(t, <-finished)
		assert.Empty(t, reached)
		for range uploadSlots {
			release <- nil
		}
		for _, other := range running {
			assert.Nil(t, <-other)
		}
	})

	t.Run("slot is released after a handler panic", func(t *testing.T) {
		reached := make(chan struct{}, uploadSlots+1)
		release := make(chan error)
		handler := newBlockingHandler(t, reached, release)
		for range uploadSlots {
			finished := start(handler, httptest.NewRecorder(), upload(t.Context()))
			<-reached
			release <- errUnclassified
			<-finished
		}

		running := fillSlots(t, handler, reached)

		for range uploadSlots {
			release <- nil
		}
		for _, finished := range running {
			assert.Nil(t, <-finished)
		}
	})

	t.Run("slot is released after an aborted handler", func(t *testing.T) {
		reached := make(chan struct{}, uploadSlots+1)
		release := make(chan error)
		handler := newBlockingHandler(t, reached, release)
		for range uploadSlots {
			finished := start(handler, httptest.NewRecorder(), upload(t.Context()))
			<-reached
			release <- http.ErrAbortHandler
			<-finished
		}

		running := fillSlots(t, handler, reached)

		for range uploadSlots {
			release <- nil
		}
		for _, finished := range running {
			assert.Nil(t, <-finished)
		}
	})
}

type deadlineRecorder struct {
	*httptest.ResponseRecorder
	deadline time.Time
	failure  error
}

func (d *deadlineRecorder) SetReadDeadline(deadline time.Time) error {
	d.deadline = deadline

	return d.failure
}

func TestServerUploadReadDeadline(t *testing.T) {
	const (
		serverReadTimeout = 500 * time.Millisecond
		queueTime         = 2 * serverReadTimeout
		uploadBytes       = 4 * 1024 * 1024
		warnLine          = `level=WARN msg="set upload read deadline"`
	)

	body, contentType := multipartPhoto(t, uploadBytes)
	target := "/api/v1/dogs/" + uuid.NewString() + "/photo"

	serve := func(t *testing.T, writer *deadlineRecorder) {
		t.Helper()
		reached := make(chan struct{}, 1)
		release := make(chan error)
		req := httptest.NewRequestWithContext(t.Context(), http.MethodPut, target, bytes.NewReader(body))
		req.Header.Set("Content-Type", contentType)
		finished := start(newBlockingHandler(t, reached, release), writer, req)
		<-reached
		release <- nil
		assert.Nil(t, <-finished)
		assert.Equal(t, http.StatusUnauthorized, writer.Code)
	}

	t.Run("upload gets its own read deadline", func(t *testing.T) {
		writer := &deadlineRecorder{ResponseRecorder: httptest.NewRecorder()}
		before := time.Now()

		serve(t, writer)

		assert.WithinRange(t, writer.deadline, before.Add(uploadReadTimeout), time.Now().Add(uploadReadTimeout))
	})

	t.Run("failure to set the deadline is logged once and the request continues", func(t *testing.T) {
		logs := captureLogs(t)

		serve(t, &deadlineRecorder{ResponseRecorder: httptest.NewRecorder(), failure: errUnclassified})

		assert.Equal(t, 1, strings.Count(logs.String(), warnLine))
	})

	t.Run("writer without deadline support is not logged", func(t *testing.T) {
		logs := captureLogs(t)

		serve(t, &deadlineRecorder{ResponseRecorder: httptest.NewRecorder(), failure: http.ErrNotSupported})

		assert.NotContains(t, logs.String(), warnLine)
	})

	t.Run("upload queued longer than the server read timeout is read completely", func(t *testing.T) {
		reached := make(chan struct{}, uploadSlots+1)
		release := make(chan error)
		received := make(chan int64, uploadSlots+1)
		resolver := &identitymock.MockResolver{ResolveFunc: func(r *http.Request) (uuid.UUID, error) {
			reached <- struct{}{}
			assert.NoError(t, <-release)
			count, err := io.Copy(io.Discard, r.Body)
			assert.NoError(t, err)
			received <- count

			return uuid.Nil, errUnclassified
		}}
		handler, err := server.New(server.Handlers{Dogs: dogs.NewHandlers(nil, nil)}, resolver, webOrigin)
		require.NoError(t, err)
		var running []<-chan any
		for range uploadSlots {
			req := httptest.NewRequestWithContext(t.Context(), http.MethodPut, target, bytes.NewReader(body))
			req.Header.Set("Content-Type", contentType)
			running = append(running, start(handler, httptest.NewRecorder(), req))
			<-reached
		}
		waiting := make(chan struct{})
		backend := httptest.NewUnstartedServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			ctx := watchedContext{Context: r.Context(), waiting: waiting, once: &sync.Once{}}
			handler.ServeHTTP(w, r.WithContext(ctx))
		}))
		backend.Config.ReadTimeout = serverReadTimeout
		backend.Start()
		defer backend.Close()
		req, err := http.NewRequestWithContext(t.Context(), http.MethodPut, backend.URL+target, bytes.NewReader(body))
		require.NoError(t, err)
		req.Header.Set("Content-Type", contentType)
		status := make(chan int, 1)
		go func() {
			resp, doErr := backend.Client().Do(req)
			if !assert.NoError(t, doErr) {
				status <- 0

				return
			}
			assert.NoError(t, resp.Body.Close())
			status <- resp.StatusCode
		}()
		<-waiting

		time.Sleep(queueTime)
		for range uploadSlots {
			release <- nil
		}
		for _, finished := range running {
			assert.Nil(t, <-finished)
		}

		select {
		case <-reached:
			release <- nil
			assert.Equal(t, http.StatusUnauthorized, <-status)
			for range uploadSlots + 1 {
				assert.Equal(t, int64(len(body)), <-received)
			}
		case code := <-status:
			assert.Fail(t, "upload was rejected before reaching the handler", "status %d", code)
		}
	})
}

func problemCode(t *testing.T, rec *httptest.ResponseRecorder) string {
	t.Helper()

	var body struct {
		Code string `json:"code"`
	}
	require.NoError(t, json.Unmarshal(rec.Body.Bytes(), &body))

	return body.Code
}

func TestServerWritesReasonCodes(t *testing.T) {
	assertCode := func(t *testing.T, failure error, status int, code string) {
		t.Helper()

		rec := do(t, newHandler(t, newFailingDB(failure), uuid.New()), http.MethodGet, "/api/v1/me", nil)

		assert.Equal(t, status, rec.Code)
		assert.Equal(t, code, problemCode(t, rec))
	}

	t.Run("not found carries its reason", func(t *testing.T) {
		assertCode(t, apperr.With(apperr.ReasonNotFound, apperr.ErrNotFound), http.StatusNotFound, "not_found")
	})

	t.Run("conflict carries its reason", func(t *testing.T) {
		assertCode(t, apperr.With(apperr.ReasonInvoiceNotDraft, apperr.ErrConflict), http.StatusConflict, "invoice_not_draft")
	})

	t.Run("foreign key carries its reason", func(t *testing.T) {
		assertCode(t, apperr.With(apperr.ReasonStillReferenced, apperr.ErrForeignKey), http.StatusConflict, "still_referenced")
	})

	t.Run("invalid carries its reason", func(t *testing.T) {
		assertCode(t, apperr.With(apperr.ReasonCurrencyMismatch, apperr.ErrInvalid), http.StatusUnprocessableEntity, "currency_mismatch")
	})

	t.Run("too large carries its reason", func(t *testing.T) {
		assertCode(t, apperr.With(apperr.ReasonPayloadTooLarge, apperr.ErrTooLarge), http.StatusRequestEntityTooLarge, "payload_too_large")
	})

	t.Run("unsupported media carries its reason", func(t *testing.T) {
		assertCode(t, apperr.With(apperr.ReasonUnsupportedMediaType, apperr.ErrUnsupportedMedia), http.StatusUnsupportedMediaType, "unsupported_media_type")
	})

	t.Run("upstream carries its reason", func(t *testing.T) {
		assertCode(t, apperr.With(apperr.ReasonStorageUnavailable, apperr.ErrUpstream), http.StatusBadGateway, "storage_unavailable")
	})

	t.Run("reason survives wrapping", func(t *testing.T) {
		wrapped := fmt.Errorf("generate invoice: %w", apperr.With(apperr.ReasonCurrencyMismatch, apperr.ErrInvalid))

		assertCode(t, wrapped, http.StatusUnprocessableEntity, "currency_mismatch")
	})

	t.Run("unclassified error is internal", func(t *testing.T) {
		assertCode(t, errUnclassified, http.StatusInternalServerError, "internal")
	})
}

func TestServerRejectsClassifiedErrorWithoutReason(t *testing.T) {
	assertInternal := func(t *testing.T, failure error) {
		t.Helper()

		rec := do(t, newHandler(t, newFailingDB(failure), uuid.New()), http.MethodGet, "/api/v1/me", nil)

		assert.Equal(t, http.StatusInternalServerError, rec.Code)
		assert.Equal(t, "internal", problemCode(t, rec))
	}

	t.Run("not found", func(t *testing.T) {
		assertInternal(t, apperr.ErrNotFound)
	})

	t.Run("conflict", func(t *testing.T) {
		assertInternal(t, apperr.ErrConflict)
	})

	t.Run("foreign key", func(t *testing.T) {
		assertInternal(t, apperr.ErrForeignKey)
	})

	t.Run("invalid", func(t *testing.T) {
		assertInternal(t, apperr.ErrInvalid)
	})

	t.Run("too large", func(t *testing.T) {
		assertInternal(t, apperr.ErrTooLarge)
	})

	t.Run("unsupported media", func(t *testing.T) {
		assertInternal(t, apperr.ErrUnsupportedMedia)
	})

	t.Run("upstream", func(t *testing.T) {
		assertInternal(t, apperr.ErrUpstream)
	})
}

func TestServerWritesCodesForRequestFailures(t *testing.T) {
	handler := newHandler(t, newFailingDB(errUnclassified), uuid.New())

	t.Run("invalid query parameter", func(t *testing.T) {
		rec := do(t, handler, http.MethodGet, "/api/v1/users?limit=0", nil)

		assert.Equal(t, http.StatusBadRequest, rec.Code)
		assert.Equal(t, "validation_failed", problemCode(t, rec))
	})

	t.Run("malformed path id", func(t *testing.T) {
		rec := do(t, handler, http.MethodGet, "/api/v1/customers/not-a-uuid", nil)

		assert.Equal(t, http.StatusBadRequest, rec.Code)
		assert.Equal(t, "validation_failed", problemCode(t, rec))
	})

	t.Run("unknown route", func(t *testing.T) {
		rec := do(t, handler, http.MethodGet, "/api/v1/nothing-here", nil)

		assert.Equal(t, http.StatusNotFound, rec.Code)
		assert.Equal(t, "not_found", problemCode(t, rec))
	})
}

type cancellingReader struct {
	cancel context.CancelFunc
}

func (r cancellingReader) Read([]byte) (int, error) {
	r.cancel()

	return 0, context.Canceled
}

func createDogWithPhoto(t *testing.T) (*pgxpool.Pool, uuid.UUID) {
	t.Helper()
	if testing.Short() {
		t.Skip("integration test needs Postgres")
	}
	pool, err := pgxpool.New(t.Context(), "")
	require.NoError(t, err)
	t.Cleanup(pool.Close)

	exec := func(sql string, args pgx.NamedArgs) {
		_, execErr := pool.Exec(context.WithoutCancel(t.Context()), sql, args)
		require.NoError(t, execErr)
	}
	customerID, dogID := uuid.New(), uuid.New()
	exec("INSERT INTO customers (id, name) VALUES (@id, @name)", pgx.NamedArgs{"id": customerID, "name": "stream-" + customerID.String()})
	t.Cleanup(func() { exec("DELETE FROM customers WHERE id = @id", pgx.NamedArgs{"id": customerID}) })
	exec("INSERT INTO dogs (id, customer_id, name, photo_key) VALUES (@id, @customer_id, @name, @photo_key)",
		pgx.NamedArgs{"id": dogID, "customer_id": customerID, "name": userName, "photo_key": "dogs/stream/photo"})
	t.Cleanup(func() { exec("DELETE FROM dogs WHERE id = @id", pgx.NamedArgs{"id": dogID}) })

	return pool, dogID
}

func photoHandler(t *testing.T, pool *pgxpool.Pool, body io.Reader, size int64) http.Handler {
	t.Helper()
	store := &storagemock.MockStorage{GetFunc: func(context.Context, string) (storage.Object, error) {
		return storage.Object{Body: io.NopCloser(body), ContentType: "image/png", Size: size}, nil
	}}
	handler, err := server.New(server.Handlers{Dogs: dogs.NewHandlers(pool, store)}, fixedResolver(uuid.New()), webOrigin)
	require.NoError(t, err)

	return handler
}

func captureLogs(t *testing.T) *bytes.Buffer {
	t.Helper()
	var logs bytes.Buffer
	previous := slog.Default()
	slog.SetDefault(slog.New(slog.NewTextHandler(&logs, nil)))
	t.Cleanup(func() { slog.SetDefault(previous) })

	return &logs
}

func abortedPhotoLogs(t *testing.T, pool *pgxpool.Pool, dogID uuid.UUID, failure error, size int64) string {
	t.Helper()
	partial := strings.Repeat("x", streamedBytes)
	logs := captureLogs(t)
	backend := httptest.NewUnstartedServer(photoHandler(t, pool, io.MultiReader(strings.NewReader(partial), iotest.ErrReader(failure)), size))
	backend.Config.ErrorLog = slog.NewLogLogger(slog.Default().Handler(), slog.LevelError)
	backend.Start()
	defer backend.Close()

	req, err := http.NewRequestWithContext(t.Context(), http.MethodGet, backend.URL+"/api/v1/dogs/"+dogID.String()+"/photo", nil)
	require.NoError(t, err)
	resp, err := backend.Client().Do(req)
	require.NoError(t, err)
	defer func() { assert.NoError(t, resp.Body.Close()) }()
	body, err := io.ReadAll(resp.Body)
	backend.Close()

	require.ErrorIs(t, err, io.ErrUnexpectedEOF)
	assert.Equal(t, http.StatusOK, resp.StatusCode)
	assert.True(t, strings.HasPrefix(partial, string(body)))
	assert.Equal(t, 1, strings.Count(logs.String(), "level="))

	return logs.String()
}

func TestServerFailureAfterResponseStarted(t *testing.T) {
	pool, dogID := createDogWithPhoto(t)

	t.Run("client went away", func(t *testing.T) {
		const partial = "partial image bytes"
		ctx, cancel := context.WithCancel(t.Context())
		defer cancel()
		logs := captureLogs(t)
		handler := photoHandler(t, pool, io.MultiReader(strings.NewReader(partial), cancellingReader{cancel: cancel}), 0)
		rec := httptest.NewRecorder()

		handler.ServeHTTP(rec, httptest.NewRequestWithContext(ctx, http.MethodGet, "/api/v1/dogs/"+dogID.String()+"/photo?v=photo", nil))

		assert.Equal(t, http.StatusOK, rec.Code)
		assert.Equal(t, partial, rec.Body.String())
		assert.Equal(t, 1, strings.Count(logs.String(), "level="))
		assert.Contains(t, logs.String(), `level=INFO msg="client went away during the response"`)
	})

	upstream := apperr.With(apperr.ReasonStorageUnavailable, errors.Join(apperr.ErrUpstream, errUnclassified))

	t.Run("storage read fails mid-stream without a content length", func(t *testing.T) {
		logs := abortedPhotoLogs(t, pool, dogID, upstream, 0)

		assert.Contains(t, logs, `level=WARN msg="response interrupted after it started"`)
		assert.NotContains(t, logs, "stack=")
	})

	t.Run("storage read fails mid-stream with a content length", func(t *testing.T) {
		logs := abortedPhotoLogs(t, pool, dogID, upstream, streamedBytes+1)

		assert.Contains(t, logs, `level=WARN msg="response interrupted after it started"`)
		assert.NotContains(t, logs, "stack=")
	})

	t.Run("own fault mid-stream", func(t *testing.T) {
		logs := abortedPhotoLogs(t, pool, dogID, errUnclassified, 0)

		assert.Contains(t, logs, `level=ERROR msg="response failed after it started"`)
		assert.Contains(t, logs, "stack=")
	})
}

func TestServerMissingPhotoObject(t *testing.T) {
	pool, dogID := createDogWithPhoto(t)
	store := &storagemock.MockStorage{GetFunc: func(context.Context, string) (storage.Object, error) {
		return storage.Object{}, apperr.With(apperr.ReasonNotFound, apperr.ErrNotFound)
	}}
	handler, err := server.New(server.Handlers{Dogs: dogs.NewHandlers(pool, store)}, fixedResolver(uuid.New()), webOrigin)
	require.NoError(t, err)
	logs := captureLogs(t)

	rec := do(t, handler, http.MethodGet, "/api/v1/dogs/"+dogID.String()+"/photo", nil)

	assert.Equal(t, http.StatusInternalServerError, rec.Code)
	assert.Equal(t, "internal", problemCode(t, rec))
	assert.Equal(t, 1, strings.Count(logs.String(), "level="))
	assert.Contains(t, logs.String(), `level=ERROR msg="handle request failed"`)
	assert.Contains(t, logs.String(), "dog_id="+dogID.String())
	assert.Contains(t, logs.String(), "key=dogs/stream/photo")
}

func TestServerLogsErrorContext(t *testing.T) {
	serveFailure := func(t *testing.T, failure error) string {
		t.Helper()
		logs := captureLogs(t)

		do(t, newHandler(t, newFailingDB(failure), uuid.New()), http.MethodGet, "/api/v1/me", nil)

		assert.Equal(t, 1, strings.Count(logs.String(), "level="))

		return logs.String()
	}

	t.Run("internal error", func(t *testing.T) {
		logs := serveFailure(t, fmt.Errorf("get me: %w", contextError{}))

		assert.Contains(t, logs, `level=ERROR msg="handle request failed"`)
		assert.Contains(t, logs, "subject=the-subject")
	})

	t.Run("classified error", func(t *testing.T) {
		logs := serveFailure(t, apperr.With(apperr.ReasonNotFound, errors.Join(apperr.ErrNotFound, contextError{})))

		assert.Contains(t, logs, `level=INFO msg="resource not found"`)
		assert.Contains(t, logs, "subject=the-subject")
	})
}

func TestServerNeverLogsRejectedDeviceTokens(t *testing.T) {
	const token = "secret-device-token"
	handler, err := server.New(server.Handlers{Devices: devices.NewHandlers(nil)}, fixedResolver(uuid.New()), webOrigin)
	require.NoError(t, err)

	bodies := map[string]string{
		"missing locale":      `{"token":"` + token + `","platform":"web"}`,
		"unknown platform":    `{"token":"` + token + `","platform":"ios","locale":"it"}`,
		"token with a space":  `{"token":"` + token + ` ","platform":"web","locale":"it"}`,
		"token that is empty": `{"token":"","platform":"web","locale":"it"}`,
		"token with a NUL":    `{"token":"` + token + `\u0000","platform":"web","locale":"it"}`,
		"token not in ASCII":  `{"token":"` + token + `è","platform":"web","locale":"it"}`,
	}
	for name, body := range bodies {
		t.Run(name, func(t *testing.T) {
			logs := captureLogs(t)
			req := httptest.NewRequestWithContext(t.Context(), http.MethodPost, "/api/v1/devices", strings.NewReader(body))
			req.Header.Set("Content-Type", "application/json")
			rec := httptest.NewRecorder()

			handler.ServeHTTP(rec, req)

			assert.Equal(t, http.StatusBadRequest, rec.Code)
			assert.Contains(t, logs.String(), "request validation failed")
			assert.NotContains(t, logs.String(), token)
		})
	}
}

func TestServerNeverLogsRejectedParameters(t *testing.T) {
	const secret = "secret-value"
	handler := newHandler(t, db.New(nil), uuid.New())

	const impossibleDate = "2026-02-31"
	tests := []struct{ name, method, target, wantLog, hidden string }{
		{name: "impossible date", method: http.MethodGet, target: "/api/v1/appointments?from=" + impossibleDate + "T10:00:00Z", wantLog: "invalid date-time", hidden: impossibleDate},
		{name: "path parameter", method: http.MethodDelete, target: "/api/v1/devices/" + secret, wantLog: "device_id"},
		{name: "integer query parameter", method: http.MethodGet, target: "/api/v1/customers?limit=" + secret, wantLog: "an invalid integer"},
		{name: "date query parameter", method: http.MethodGet, target: "/api/v1/appointments?from=" + secret, wantLog: "from"},
		{name: "enum query parameter", method: http.MethodGet, target: "/api/v1/appointments?status=" + secret, wantLog: "status"},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			logs := captureLogs(t)

			rec := do(t, handler, test.method, test.target, nil)

			assert.Equal(t, http.StatusBadRequest, rec.Code)
			assert.Contains(t, logs.String(), test.wantLog)
			assert.NotContains(t, logs.String(), cmp.Or(test.hidden, secret))
		})
	}
}

func TestServerNeverLogsRejectedBodyValues(t *testing.T) {
	const (
		id   = "6ba7b810-9dad-11d1-80b4-00c04fd430c8"
		date = `"2026-03-10T09:00:00Z"`
	)
	handler, err := server.New(server.Handlers{Appointments: appointments.NewHandlers(nil, nil, currency, time.UTC)}, fixedResolver(uuid.New()), webOrigin)
	require.NoError(t, err)

	tests := []struct{ name, startAt, serviceID, price, wantLog, hidden string }{
		{name: "impossible date", startAt: `"2026-02-31T10:00:00Z"`, serviceID: id, price: "null", wantLog: "invalid date-time", hidden: "2026-02-31"},
		{name: "wrong UUID prefix", startAt: date, serviceID: "xyz:uuid:" + id, price: "null", wantLog: "the request body cannot be decoded", hidden: "xyz:uuid:"},
		{name: "wrong UUID length", startAt: date, serviceID: "secret-value", price: "null", wantLog: "invalid UUID length: 12", hidden: "secret-value"},
		{name: "number in exponent form", startAt: date, serviceID: id, price: `{"amount_minor":1234e2,"currency":"CHF"}`, wantLog: "amount_minor", hidden: "1234e2"},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			logs := captureLogs(t)
			body := fmt.Sprintf(`{"appointment_id":null,"start_at":%s,"end_at":null,"service_id":%q,"dogs":[{"dog_id":%q,"price_override":%s}]}`,
				test.startAt, test.serviceID, id, test.price)
			req := httptest.NewRequestWithContext(t.Context(), http.MethodPost, "/api/v1/appointments/preview", strings.NewReader(body))
			req.Header.Set("Content-Type", "application/json")
			rec := httptest.NewRecorder()

			handler.ServeHTTP(rec, req)

			assert.Equal(t, http.StatusBadRequest, rec.Code)
			assert.Contains(t, logs.String(), test.wantLog)
			assert.NotContains(t, logs.String(), test.hidden)
		})
	}
}

func TestServerRoutesAppointmentPreview(t *testing.T) {
	pool, dogID := createDogWithPhoto(t)
	serviceID := uuid.New()
	_, err := pool.Exec(t.Context(), "INSERT INTO services (id, name, pricing, default_price, currency) VALUES (@id, @name, 'unit', @default_price, @currency)",
		pgx.NamedArgs{"id": serviceID, "name": "preview-" + serviceID.String(), "default_price": previewPrice, "currency": currency})
	require.NoError(t, err)
	t.Cleanup(func() {
		_, execErr := pool.Exec(context.WithoutCancel(t.Context()), "DELETE FROM services WHERE id = @id", pgx.NamedArgs{"id": serviceID})
		require.NoError(t, execErr)
	})
	handler, err := server.New(server.Handlers{Appointments: appointments.NewHandlers(pool, nil, currency, time.UTC)}, fixedResolver(uuid.New()), webOrigin)
	require.NoError(t, err)
	body := fmt.Sprintf(`{"appointment_id":null,"start_at":"2026-03-10T09:00:00Z","end_at":null,"service_id":%q,"dogs":[{"dog_id":%q,"price_override":null}]}`, serviceID, dogID)
	req := httptest.NewRequestWithContext(t.Context(), http.MethodPost, "/api/v1/appointments/preview", strings.NewReader(body))
	req.Header.Set("Content-Type", "application/json")
	rec := httptest.NewRecorder()

	handler.ServeHTTP(rec, req)

	require.Equal(t, http.StatusOK, rec.Code, rec.Body.String())
	var preview api.AppointmentPreview
	require.NoError(t, json.Unmarshal(rec.Body.Bytes(), &preview))
	require.Len(t, preview.Dogs, 1)
	assert.Equal(t, dogID, preview.Dogs[0].DogId)
	assert.Equal(t, api.Money{AmountMinor: previewPrice, Currency: currency}, preview.Dogs[0].Applied.Price)
	assert.Nil(t, preview.Dogs[0].Billing)
}
