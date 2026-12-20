package server

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"net/http"

	"github.com/getkin/kin-openapi/openapi3filter"
	nethttpmiddleware "github.com/oapi-codegen/nethttp-middleware"
	"github.com/rs/cors"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/identity"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/problem"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/users"
)

const baseURL = "/api/v1"

func New(usersHandlers *users.Handlers, resolver identity.Resolver, webOrigin string) (http.Handler, error) {
	spec, err := api.GetSpec()
	if err != nil {
		return nil, fmt.Errorf("load embedded openapi spec: %w", err)
	}

	strict := api.NewStrictHandlerWithOptions(handlers{Handlers: usersHandlers}, nil, api.StrictHTTPServerOptions{
		RequestErrorHandlerFunc: func(w http.ResponseWriter, r *http.Request, err error) {
			slog.InfoContext(r.Context(), "invalid request", slog.Any("error", err))
			problem.Write(w, http.StatusBadRequest)
		},
		ResponseErrorHandlerFunc: func(w http.ResponseWriter, r *http.Request, err error) {
			if errors.Is(err, errNotImplemented) {
				problem.Write(w, http.StatusNotImplemented)

				return
			}
			slog.ErrorContext(r.Context(), "handle request failed", slog.Any("error", err))
			problem.Write(w, http.StatusInternalServerError)
		},
	})

	router := api.HandlerWithOptions(strict, api.StdHTTPServerOptions{
		BaseURL: baseURL,
		ErrorHandlerFunc: func(w http.ResponseWriter, r *http.Request, err error) {
			slog.InfoContext(r.Context(), "invalid request parameters", slog.Any("error", err))
			problem.Write(w, http.StatusBadRequest)
		},
	})

	validator := nethttpmiddleware.OapiRequestValidatorWithOptions(spec, &nethttpmiddleware.Options{
		Options:              openapi3filter.Options{AuthenticationFunc: openapi3filter.NoopAuthenticationFunc},
		Prefix:               baseURL,
		DoNotValidateServers: true,
		ErrorHandlerWithOpts: func(ctx context.Context, err error, w http.ResponseWriter, _ *http.Request, opts nethttpmiddleware.ErrorHandlerOpts) {
			slog.InfoContext(ctx, "request validation failed", slog.Any("error", err), slog.Int("status", opts.StatusCode))
			problem.Write(w, opts.StatusCode)
		},
	})

	corsMiddleware := cors.New(cors.Options{
		AllowedOrigins: []string{webOrigin},
		AllowedMethods: []string{http.MethodGet, http.MethodPost, http.MethodPut, http.MethodPatch, http.MethodDelete},
		AllowedHeaders: []string{"Content-Type", "Authorization"},
	})

	return corsMiddleware.Handler(validator(identity.Middleware(resolver)(router))), nil
}
