package settings

import (
	"context"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
)

type Handlers struct {
	defaultCurrency string
}

func NewHandlers(defaultCurrency string) *Handlers {
	return &Handlers{defaultCurrency: defaultCurrency}
}

func (h *Handlers) GetSettings(context.Context, api.GetSettingsRequestObject) (api.GetSettingsResponseObject, error) {
	return api.GetSettings200JSONResponse(api.Settings{DefaultCurrency: h.defaultCurrency}), nil
}
