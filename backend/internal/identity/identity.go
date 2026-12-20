package identity

import (
	"context"
	"log/slog"
	"net/http"

	"github.com/google/uuid"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/problem"
)

type contextKey struct{}

//go:generate go tool moq -rm -out identitymock/resolver_mock.go -pkg identitymock . Resolver:MockResolver
type Resolver interface {
	Resolve(r *http.Request) (uuid.UUID, error)
}

func Middleware(res Resolver) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			id, err := res.Resolve(r)
			if err != nil {
				slog.InfoContext(r.Context(), "resolve identity failed", slog.Any("error", err))
				problem.Write(w, http.StatusUnauthorized)

				return
			}

			next.ServeHTTP(w, r.WithContext(context.WithValue(r.Context(), contextKey{}, id)))
		})
	}
}

func UserID(ctx context.Context) (uuid.UUID, bool) {
	id, ok := ctx.Value(contextKey{}).(uuid.UUID)

	return id, ok
}
