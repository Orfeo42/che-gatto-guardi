package settings

import (
	"context"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
)

type Handlers struct {
	defaultCurrency string
	push            *api.PushSettings
}

func NewHandlers(defaultCurrency string, firebase *config.Firebase) *Handlers {
	return &Handlers{defaultCurrency: defaultCurrency, push: toPushSettings(firebase)}
}

func (h *Handlers) GetSettings(context.Context, api.GetSettingsRequestObject) (api.GetSettingsResponseObject, error) {
	return api.GetSettings200JSONResponse(api.Settings{DefaultCurrency: h.defaultCurrency, Push: h.push}), nil
}

func toPushSettings(firebase *config.Firebase) *api.PushSettings {
	if firebase == nil {
		return nil
	}

	return &api.PushSettings{
		ProjectId:    firebase.ProjectID,
		ApiKey:       firebase.APIKey,
		SenderId:     firebase.SenderID,
		WebAppId:     firebase.WebAppID,
		WebVapidKey:  firebase.WebVapidKey,
		AndroidAppId: firebase.AndroidAppID,
	}
}
