package settings_test

import (
	"net/http/httptest"
	"testing"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/settings"
)

const (
	currency   = "CHF"
	privateKey = "private-key"
)

func TestGetSettings(t *testing.T) {
	t.Run("returns the currency it was built with", func(t *testing.T) {
		response, err := settings.NewHandlers(currency, nil).GetSettings(t.Context(), api.GetSettingsRequestObject{})

		require.NoError(t, err)
		assert.Equal(t, api.GetSettings200JSONResponse(api.Settings{DefaultCurrency: currency}), response)
	})

	t.Run("returns only the public firebase values", func(t *testing.T) {
		firebase := &config.Firebase{
			ServiceAccount: config.ServiceAccount{PrivateKey: privateKey},
			ProjectID:      "project",
			APIKey:         "api-key",
			SenderID:       "123",
			WebAppID:       "web-app",
			WebVapidKey:    "vapid",
			AndroidAppID:   "android-app",
		}

		response, err := settings.NewHandlers(currency, firebase).GetSettings(t.Context(), api.GetSettingsRequestObject{})

		require.NoError(t, err)
		assert.Equal(t, api.GetSettings200JSONResponse(api.Settings{DefaultCurrency: currency, Push: &api.PushSettings{
			ProjectId:    "project",
			ApiKey:       "api-key",
			SenderId:     "123",
			WebAppId:     "web-app",
			WebVapidKey:  "vapid",
			AndroidAppId: "android-app",
		}}), response)
		recorder := httptest.NewRecorder()
		require.NoError(t, response.VisitGetSettingsResponse(recorder))
		assert.NotContains(t, recorder.Body.String(), privateKey)
	})
}
