package identity

import (
	"context"
	"fmt"
	"net/http"

	"github.com/google/uuid"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
)

const localSubject = "local"

type localUserStore interface {
	UpsertUser(ctx context.Context, arg db.UpsertUserParams) (db.User, error)
}

type Local struct {
	id uuid.UUID
}

func NewLocal(ctx context.Context, store localUserStore, user config.LocalUser) (Local, error) {
	stored, err := store.UpsertUser(ctx, db.UpsertUserParams{
		OidcSubject: localSubject,
		Name:        user.Name,
		Email:       user.Email,
		Role:        db.UserRoleAdmin,
	})
	if err != nil {
		return Local{}, fmt.Errorf("upsert local user: %w", err)
	}

	return Local{id: stored.ID}, nil
}

func (l Local) Resolve(*http.Request) (uuid.UUID, error) {
	return l.id, nil
}
