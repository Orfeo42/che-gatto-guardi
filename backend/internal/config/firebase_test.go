package config_test

import (
	"testing"
	"time"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
)

const (
	serviceAccountEnv = "FIREBASE_SERVICE_ACCOUNT"
	senderIDEnv       = "FIREBASE_SENDER_ID"
	serviceAccountKey = "s3cret-private-key"
	serviceAccount    = `{"type":"service_account","project_id":"project","private_key_id":"key-id","private_key":"` + serviceAccountKey + `","client_email":"push@example.com","token_uri":"https://token.example.com"}`
)

var firebaseEnv = map[string]string{
	serviceAccountEnv:         serviceAccount,
	"FIREBASE_PROJECT_ID":     "project",
	"FIREBASE_API_KEY":        "api-key",
	senderIDEnv:               "123456789012",
	"FIREBASE_WEB_APP_ID":     "web-app",
	"FIREBASE_WEB_VAPID_KEY":  "vapid",
	"FIREBASE_ANDROID_APP_ID": "android-app",
}

func setFirebaseEnv(t *testing.T) {
	t.Helper()
	setValidEnv(t)
	for variable, value := range firebaseEnv {
		t.Setenv(variable, value)
	}
}

func firebaseError(t *testing.T) *config.ValueError {
	t.Helper()
	cfg := config.Load()
	err := cfg.Validate()
	var valueErr *config.ValueError
	require.ErrorAs(t, err, &valueErr)
	assert.Nil(t, cfg.Firebase())

	return valueErr
}

func TestFirebase(t *testing.T) {
	t.Run("push is off when nothing is set", func(t *testing.T) {
		setValidEnv(t)
		for variable := range firebaseEnv {
			t.Setenv(variable, "")
		}

		cfg := config.Load()
		require.NoError(t, cfg.Validate())
		assert.Nil(t, cfg.Firebase())
	})

	t.Run("reads every value", func(t *testing.T) {
		setFirebaseEnv(t)

		cfg := config.Load()
		require.NoError(t, cfg.Validate())
		assert.Equal(t, &config.Firebase{
			ServiceAccount: config.ServiceAccount{
				ClientEmail:  "push@example.com",
				PrivateKeyID: "key-id",
				PrivateKey:   serviceAccountKey,
				TokenURI:     "https://token.example.com",
			},
			ProjectID:    "project",
			APIKey:       "api-key",
			SenderID:     "123456789012",
			WebAppID:     "web-app",
			WebVapidKey:  "vapid",
			AndroidAppID: "android-app",
		}, cfg.Firebase())
	})

	for variable := range firebaseEnv {
		t.Run("only "+variable+" missing", func(t *testing.T) {
			setFirebaseEnv(t)
			t.Setenv(variable, "")

			valueErr := firebaseError(t)

			require.ErrorIs(t, valueErr, config.ErrMissingValue)
			assert.Equal(t, variable, valueErr.Variable)
		})
	}

	t.Run("sender id in scientific notation", func(t *testing.T) {
		setFirebaseEnv(t)
		t.Setenv(senderIDEnv, "1.23456789012e+11")

		valueErr := firebaseError(t)

		require.ErrorIs(t, valueErr, config.ErrInvalidSenderID)
		assert.Equal(t, senderIDEnv, valueErr.Variable)
	})

	invalidAccounts := map[string]string{
		"not json":            serviceAccountKey,
		"another type of key": `{"type":"authorized_user","private_key":"` + serviceAccountKey + `","client_email":"a@example.com","token_uri":"https://token.example.com"}`,
		"no private key":      `{"type":"service_account","client_email":"a@example.com","token_uri":"https://token.example.com"}`,
		"no client email":     `{"type":"service_account","private_key":"` + serviceAccountKey + `","token_uri":"https://token.example.com"}`,
		"no token uri":        `{"type":"service_account","private_key":"` + serviceAccountKey + `","client_email":"a@example.com"}`,
	}
	for name, value := range invalidAccounts {
		t.Run("service account with "+name+" is refused without showing it", func(t *testing.T) {
			setFirebaseEnv(t)
			t.Setenv(serviceAccountEnv, value)

			valueErr := firebaseError(t)

			require.ErrorIs(t, valueErr, config.ErrInvalidServiceAccount)
			assert.Equal(t, serviceAccountEnv, valueErr.Variable)
			assert.Empty(t, valueErr.Value)
			assert.NotContains(t, valueErr.Err.Error(), serviceAccountKey)
		})
	}
}

func TestOverdueReminderDelay(t *testing.T) {
	const (
		variable     = "OVERDUE_REMINDER_DELAY"
		defaultDelay = 2 * time.Hour
		override     = 5 * time.Minute
	)

	t.Run("defaults to two hours when unset", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv(variable, "")

		cfg := config.Load()
		require.NoError(t, cfg.Validate())
		assert.Equal(t, defaultDelay, cfg.OverdueReminderDelay())
	})

	t.Run("valid override", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv(variable, "5m")

		cfg := config.Load()
		require.NoError(t, cfg.Validate())
		assert.Equal(t, override, cfg.OverdueReminderDelay())
	})

	for _, value := range []string{"later", "0s", "-1h"} {
		t.Run("refuses "+value, func(t *testing.T) {
			requireValueError(t, variable, value, config.ErrInvalidInterval, value)
		})
	}
}
