package settings_test

import (
	"testing"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/settings"
)

const currency = "EUR"

func TestGetSettings(t *testing.T) {
	t.Run("returns the currency it was built with", func(t *testing.T) {
		response, err := settings.NewHandlers(currency).GetSettings(t.Context(), api.GetSettingsRequestObject{})

		require.NoError(t, err)
		assert.Equal(t, api.GetSettings200JSONResponse(api.Settings{DefaultCurrency: currency}), response)
	})
}
