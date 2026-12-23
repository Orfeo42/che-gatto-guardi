package devices

import (
	"context"
	"fmt"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/identity"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/users"
)

type Handlers struct {
	queries *db.Queries
}

func NewHandlers(queries *db.Queries) *Handlers {
	return &Handlers{queries: queries}
}

func (h *Handlers) RegisterDevice(ctx context.Context, request api.RegisterDeviceRequestObject) (api.RegisterDeviceResponseObject, error) {
	userID, ok := identity.UserID(ctx)
	if !ok {
		return nil, users.ErrNoIdentity
	}

	device, err := h.queries.RegisterDevice(ctx, db.RegisterDeviceParams{
		UserID:   userID,
		Token:    request.Body.Token,
		Platform: db.DevicePlatform(request.Body.Platform),
		Locale:   db.DeviceLocale(request.Body.Locale),
	})
	if err != nil {
		return nil, fmt.Errorf("register device: %w", apperr.FromDB(err))
	}

	return api.RegisterDevice200JSONResponse(toAPI(device)), nil
}

func (h *Handlers) DeleteDevice(ctx context.Context, request api.DeleteDeviceRequestObject) (api.DeleteDeviceResponseObject, error) {
	userID, ok := identity.UserID(ctx)
	if !ok {
		return nil, users.ErrNoIdentity
	}

	if _, err := h.queries.DeleteUserDevice(ctx, db.DeleteUserDeviceParams{ID: request.DeviceId, UserID: userID}); err != nil {
		return nil, fmt.Errorf("delete device: %w", apperr.FromDB(err))
	}

	return api.DeleteDevice204Response{}, nil
}

func toAPI(device db.Device) api.Device {
	return api.Device{
		Id:       device.ID,
		Platform: api.DevicePlatform(device.Platform),
		Locale:   api.DeviceLocale(device.Locale),
	}
}
