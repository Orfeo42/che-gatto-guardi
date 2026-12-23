package server

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"net/http"
	"runtime/debug"

	"github.com/getkin/kin-openapi/openapi3filter"
	nethttpmiddleware "github.com/oapi-codegen/nethttp-middleware"
	"github.com/rs/cors"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/appointments"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/customers"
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
)

type Handlers struct {
	Users        *users.Handlers
	Settings     *settings.Handlers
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
			slog.InfoContext(r.Context(), "invalid request", slog.Any("error", err))
			problem.WriteReason(w, http.StatusBadRequest, apperr.ReasonValidationFailed)
		},
		ResponseErrorHandlerFunc: func(w http.ResponseWriter, r *http.Request, err error) {
			if tw, ok := w.(*trackingWriter); ok && tw.wrote {
				if r.Context().Err() != nil {
					slog.InfoContext(r.Context(), "client went away during the response", slog.Any("error", err))

					return
				}
				if errors.Is(err, apperr.ErrUpstream) {
					slog.WarnContext(r.Context(), "response interrupted after it started", slog.Any("error", err))
				} else {
					slog.ErrorContext(r.Context(), "response failed after it started", slog.Any("error", err), slog.String("stack", string(debug.Stack())))
				}
				panic(http.ErrAbortHandler)
			}
			status := http.StatusInternalServerError
			switch {
			case errors.Is(err, apperr.ErrNotFound):
				slog.InfoContext(r.Context(), "resource not found", slog.Any("error", err))
				status = http.StatusNotFound
			case errors.Is(err, apperr.ErrConflict), errors.Is(err, apperr.ErrForeignKey):
				slog.InfoContext(r.Context(), "request conflicts with current state", slog.Any("error", err))
				status = http.StatusConflict
			case errors.Is(err, apperr.ErrTooLarge):
				slog.InfoContext(r.Context(), "request body too large", slog.Any("error", err))
				status = http.StatusRequestEntityTooLarge
			case errors.Is(err, apperr.ErrUnsupportedMedia):
				slog.InfoContext(r.Context(), "request media type not supported", slog.Any("error", err))
				status = http.StatusUnsupportedMediaType
			case errors.Is(err, apperr.ErrUpstream):
				slog.WarnContext(r.Context(), "upstream dependency failed", slog.Any("error", err))
				status = http.StatusBadGateway
			case errors.Is(err, apperr.ErrInvalid):
				slog.InfoContext(r.Context(), "request is not processable", slog.Any("error", err))
				status = http.StatusUnprocessableEntity
			default:
				slog.ErrorContext(r.Context(), "handle request failed", slog.Any("error", err))
			}

			reason := apperr.ReasonOf(err)
			if status != http.StatusInternalServerError && reason == "" {
				slog.ErrorContext(r.Context(), "classified error without a reason", slog.Any("error", err))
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
			slog.InfoContext(r.Context(), "invalid request parameters", slog.Any("error", err))
			problem.WriteReason(w, http.StatusBadRequest, apperr.ReasonValidationFailed)
		},
	})

	validator := nethttpmiddleware.OapiRequestValidatorWithOptions(spec, &nethttpmiddleware.Options{
		Options:              openapi3filter.Options{AuthenticationFunc: openapi3filter.NoopAuthenticationFunc},
		Prefix:               api.BasePath,
		DoNotValidateServers: true,
		ErrorHandlerWithOpts: func(ctx context.Context, err error, w http.ResponseWriter, _ *http.Request, opts nethttpmiddleware.ErrorHandlerOpts) {
			var maxBytesErr *http.MaxBytesError
			if errors.As(err, &maxBytesErr) {
				slog.InfoContext(ctx, "request body too large", slog.Any("error", err))
				problem.WriteReason(w, http.StatusRequestEntityTooLarge, apperr.ReasonPayloadTooLarge)

				return
			}
			slog.InfoContext(ctx, "request validation failed", slog.Any("error", err), slog.Int("status", opts.StatusCode))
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

	return corsMiddleware.Handler(recoverPanics(limitBody(validator(identity.Middleware(resolver)(router))))), nil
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
