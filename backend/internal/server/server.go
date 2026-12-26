package server

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"net/http"
	"runtime/debug"
	"strings"
	"time"

	"github.com/getkin/kin-openapi/openapi3"
	"github.com/getkin/kin-openapi/openapi3filter"
	"github.com/google/uuid"
	nethttpmiddleware "github.com/oapi-codegen/nethttp-middleware"
	"github.com/rs/cors"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/appointments"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/customers"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/devices"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/dogs"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/identity"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/invoices"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/prices"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/problem"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/services"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/settings"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/users"
)

const (
	multipartOverheadBytes = 64 * 1024
	MaxBodyBytes           = dogs.MaxPhotoBytes + multipartOverheadBytes

	uploadSlotCount       = 2
	maxUnslottedBodyBytes = 64 * 1024
	uploadReadTimeout     = 60 * time.Second
)

type Handlers struct {
	Users        *users.Handlers
	Settings     *settings.Handlers
	Devices      *devices.Handlers
	Customers    *customers.Handlers
	Services     *services.Handlers
	Prices       *prices.Handlers
	Dogs         *dogs.Handlers
	Appointments *appointments.Handlers
	Invoices     *invoices.Handlers
}

func New(domain Handlers, resolver identity.Resolver, webOrigin string) (http.Handler, error) {
	spec, err := api.GetSpec()
	if err != nil {
		return nil, fmt.Errorf("load embedded openapi spec: %w", err)
	}

	strict := api.NewStrictHandlerWithOptions(handlers{
		usersHandlers:        domain.Users,
		settingsHandlers:     domain.Settings,
		devicesHandlers:      domain.Devices,
		customersHandlers:    domain.Customers,
		dogsHandlers:         domain.Dogs,
		servicesHandlers:     domain.Services,
		pricesHandlers:       domain.Prices,
		appointmentsHandlers: domain.Appointments,
		invoicesHandlers:     domain.Invoices,
	}, nil, api.StrictHTTPServerOptions{
		RequestErrorHandlerFunc: func(w http.ResponseWriter, r *http.Request, err error) {
			var maxBytesErr *http.MaxBytesError
			if errors.As(err, &maxBytesErr) {
				slog.InfoContext(r.Context(), "request body too large", slog.Any("error", err))
				problem.WriteReason(w, http.StatusRequestEntityTooLarge, apperr.ReasonPayloadTooLarge)

				return
			}
			slog.InfoContext(r.Context(), "invalid request", slog.String("error", describeRequestError(err)))
			problem.WriteReason(w, http.StatusBadRequest, apperr.ReasonValidationFailed)
		},
		ResponseErrorHandlerFunc: func(w http.ResponseWriter, r *http.Request, err error) {
			attrs := []slog.Attr{slog.Any("error", err)}
			var logContext apperr.LogContext
			if errors.As(err, &logContext) {
				attrs = append(attrs, logContext.LogAttrs()...)
			}
			if tw, ok := w.(*trackingWriter); ok && tw.wrote {
				if r.Context().Err() != nil {
					slog.LogAttrs(r.Context(), slog.LevelInfo, "client went away during the response", attrs...)

					return
				}
				if errors.Is(err, apperr.ErrUpstream) {
					slog.LogAttrs(r.Context(), slog.LevelWarn, "response interrupted after it started", attrs...)
				} else {
					slog.LogAttrs(r.Context(), slog.LevelError, "response failed after it started", append(attrs, slog.String("stack", string(debug.Stack())))...)
				}
				panic(http.ErrAbortHandler)
			}
			status := http.StatusInternalServerError
			switch {
			case errors.Is(err, apperr.ErrNotFound):
				slog.LogAttrs(r.Context(), slog.LevelInfo, "resource not found", attrs...)
				status = http.StatusNotFound
			case errors.Is(err, apperr.ErrConflict), errors.Is(err, apperr.ErrForeignKey):
				slog.LogAttrs(r.Context(), slog.LevelInfo, "request conflicts with current state", attrs...)
				status = http.StatusConflict
			case errors.Is(err, apperr.ErrTooLarge):
				slog.LogAttrs(r.Context(), slog.LevelInfo, "request body too large", attrs...)
				status = http.StatusRequestEntityTooLarge
			case errors.Is(err, apperr.ErrUnsupportedMedia):
				slog.LogAttrs(r.Context(), slog.LevelInfo, "request media type not supported", attrs...)
				status = http.StatusUnsupportedMediaType
			case errors.Is(err, apperr.ErrUpstream):
				slog.LogAttrs(r.Context(), slog.LevelWarn, "upstream dependency failed", attrs...)
				status = http.StatusBadGateway
			case errors.Is(err, apperr.ErrInvalid):
				slog.LogAttrs(r.Context(), slog.LevelInfo, "request is not processable", attrs...)
				status = http.StatusUnprocessableEntity
			default:
				slog.LogAttrs(r.Context(), slog.LevelError, "handle request failed", attrs...)
			}

			reason := apperr.ReasonOf(err)
			if status != http.StatusInternalServerError && reason == "" {
				slog.LogAttrs(r.Context(), slog.LevelError, "classified error without a reason", attrs...)
				status = http.StatusInternalServerError
			}
			if status == http.StatusInternalServerError {
				reason = apperr.ReasonInternal
			}
			problem.WriteReason(w, status, reason)
		},
	})

	router := api.HandlerWithOptions(strict, api.StdHTTPServerOptions{
		BaseURL: api.BasePath,
		ErrorHandlerFunc: func(w http.ResponseWriter, r *http.Request, err error) {
			slog.InfoContext(r.Context(), "invalid request parameters", slog.String("error", describeParameterError(err)))
			problem.WriteReason(w, http.StatusBadRequest, apperr.ReasonValidationFailed)
		},
	})

	filterOptions := openapi3filter.Options{AuthenticationFunc: openapi3filter.NoopAuthenticationFunc}
	filterOptions.WithCustomSchemaErrorFunc(describeSchemaError)
	validator := nethttpmiddleware.OapiRequestValidatorWithOptions(spec, &nethttpmiddleware.Options{
		Options:              filterOptions,
		Prefix:               api.BasePath,
		DoNotValidateServers: true,
		ErrorHandlerWithOpts: func(ctx context.Context, err error, w http.ResponseWriter, _ *http.Request, opts nethttpmiddleware.ErrorHandlerOpts) {
			var maxBytesErr *http.MaxBytesError
			if errors.As(err, &maxBytesErr) {
				slog.InfoContext(ctx, "request body too large", slog.Any("error", err))
				problem.WriteReason(w, http.StatusRequestEntityTooLarge, apperr.ReasonPayloadTooLarge)

				return
			}
			slog.InfoContext(ctx, "request validation failed", slog.String("error", describeValidationError(err)), slog.Int("status", opts.StatusCode))
			switch opts.StatusCode {
			case http.StatusBadRequest:
				problem.WriteReason(w, opts.StatusCode, apperr.ReasonValidationFailed)
			case http.StatusNotFound:
				problem.WriteReason(w, opts.StatusCode, apperr.ReasonNotFound)
			default:
				problem.Write(w, opts.StatusCode)
			}
		},
	})

	corsMiddleware := cors.New(cors.Options{
		AllowedOrigins: []string{webOrigin},
		AllowedMethods: []string{http.MethodGet, http.MethodPost, http.MethodPut, http.MethodPatch, http.MethodDelete},
		AllowedHeaders: []string{"Content-Type", "Authorization"},
	})

	limitBody := func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			r.Body = http.MaxBytesReader(w, r.Body, MaxBodyBytes)
			next.ServeHTTP(w, r)
		})
	}

	uploadSlots := make(chan struct{}, uploadSlotCount)
	limitUploads := func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			if r.ContentLength < 0 || r.ContentLength > maxUnslottedBodyBytes {
				select {
				case uploadSlots <- struct{}{}:
					defer func() { <-uploadSlots }()
					err := http.NewResponseController(w).SetReadDeadline(time.Now().Add(uploadReadTimeout))
					if err != nil && !errors.Is(err, http.ErrNotSupported) {
						slog.WarnContext(r.Context(), "set upload read deadline", slog.Any("error", err))
					}
				case <-r.Context().Done():
					slog.InfoContext(r.Context(), "request ended while waiting for an upload slot", slog.Any("error", r.Context().Err()))

					return
				}
			}
			next.ServeHTTP(w, r)
		})
	}

	return corsMiddleware.Handler(recoverPanics(limitUploads(limitBody(validator(identity.Middleware(resolver)(router)))))), nil
}

// describeSchemaError leaves out the rejected value, which can hold the Firebase installation ID of a device.
func describeSchemaError(err *openapi3.SchemaError) string {
	return fmt.Sprintf("error at \"/%s\": %s", strings.Join(err.JSONPointer(), "/"), schemaReason(err))
}

// schemaReason replaces the reason of a format failure, which can quote the value.
func schemaReason(err *openapi3.SchemaError) string {
	if err.SchemaField == "format" {
		return "invalid " + err.Schema.Format
	}

	return err.Reason
}

// describeRequestError replaces the message of a body that cannot be decoded, which can quote part of it.
func describeRequestError(err error) string {
	var mismatch *json.UnmarshalTypeError
	if errors.As(err, &mismatch) {
		return fmt.Sprintf("field %q cannot be decoded as %s", mismatch.Field, mismatch.Type)
	}
	if cause := errors.Unwrap(err); uuid.IsInvalidLengthError(cause) {
		return cause.Error()
	}

	return "the request body cannot be decoded"
}

// describeParameterError names the parameter and leaves out its value.
func describeParameterError(err error) string {
	var invalid *api.InvalidParamFormatError
	if errors.As(err, &invalid) {
		return fmt.Sprintf("parameter %q has an invalid format", invalid.ParamName)
	}

	return err.Error()
}

// describeValidationError leaves out the value of a parameter that cannot be parsed.
func describeValidationError(err error) string {
	var rejected *openapi3filter.RequestError
	var unparsed *openapi3filter.ParseError
	if !errors.As(err, &rejected) || rejected.Parameter == nil || !errors.As(err, &unparsed) {
		return err.Error()
	}

	return fmt.Sprintf("parameter %q in %s has an error: %s", rejected.Parameter.Name, rejected.Parameter.In, parseReason(unparsed))
}

func parseReason(err *openapi3filter.ParseError) string {
	if err.Reason != "" {
		return err.Reason
	}
	var cause *openapi3filter.ParseError
	if errors.As(err.Cause, &cause) {
		return parseReason(cause)
	}

	return "invalid format"
}

type trackingWriter struct {
	http.ResponseWriter
	wrote bool
}

func (t *trackingWriter) WriteHeader(status int) {
	t.wrote = true
	t.ResponseWriter.WriteHeader(status)
}

func (t *trackingWriter) Write(b []byte) (int, error) {
	t.wrote = true

	return t.ResponseWriter.Write(b)
}

func (t *trackingWriter) Unwrap() http.ResponseWriter {
	return t.ResponseWriter
}

func recoverPanics(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		tw := &trackingWriter{ResponseWriter: w}
		defer func() {
			recovered := recover()
			if recovered == nil {
				return
			}
			if err, ok := recovered.(error); ok && errors.Is(err, http.ErrAbortHandler) {
				panic(recovered)
			}
			slog.ErrorContext(r.Context(), "handler panicked",
				slog.Any("panic", recovered),
				slog.String("stack", string(debug.Stack())),
				slog.String("method", r.Method),
				slog.String("path", r.URL.Path),
			)
			if !tw.wrote {
				problem.WriteReason(w, http.StatusInternalServerError, apperr.ReasonInternal)
			}
		}()
		next.ServeHTTP(tw, r)
	})
}
