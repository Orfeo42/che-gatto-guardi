package users

import (
	"context"
	"errors"
	"fmt"

	"github.com/google/uuid"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/identity"
)

var ErrNoIdentity = errors.New("no identity in request context")

type Store interface {
	GetUser(ctx context.Context, id uuid.UUID) (db.User, error)
	ListUsers(ctx context.Context, arg db.ListUsersParams) ([]db.User, error)
	CountUsers(ctx context.Context) (int64, error)
}

type Handlers struct {
	store Store
}

func NewHandlers(store Store) *Handlers {
	return &Handlers{store: store}
}

func (h *Handlers) GetMe(ctx context.Context, _ api.GetMeRequestObject) (api.GetMeResponseObject, error) {
	id, ok := identity.UserID(ctx)
	if !ok {
		return nil, ErrNoIdentity
	}

	user, err := h.store.GetUser(ctx, id)
	if err != nil {
		return nil, fmt.Errorf("get user: %w", err)
	}

	return api.GetMe200JSONResponse(toAPI(user)), nil
}

func (h *Handlers) ListUsers(ctx context.Context, request api.ListUsersRequestObject) (api.ListUsersResponseObject, error) {
	rows, err := h.store.ListUsers(ctx, db.ListUsersParams{
		PageOffset: int32(*request.Params.Offset),
		PageLimit:  int32(*request.Params.Limit),
	})
	if err != nil {
		return nil, fmt.Errorf("list users: %w", err)
	}

	total, err := h.store.CountUsers(ctx)
	if err != nil {
		return nil, fmt.Errorf("count users: %w", err)
	}

	items := make([]api.User, 0, len(rows))
	for _, row := range rows {
		items = append(items, toAPI(row))
	}

	return api.ListUsers200JSONResponse(api.UserList{Items: items, Total: int(total)}), nil
}

func toAPI(user db.User) api.User {
	var calendarID *string
	if user.CalendarID.Valid {
		calendarID = &user.CalendarID.String
	}

	return api.User{
		CalendarId:  calendarID,
		Email:       user.Email,
		Id:          user.ID,
		Name:        user.Name,
		OidcSubject: user.OidcSubject,
		Role:        api.UserRole(user.Role),
	}
}
