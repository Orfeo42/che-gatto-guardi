package config_test

import (
	"crypto/ed25519"
	"crypto/rand"
	"crypto/rsa"
	"crypto/x509"
	"encoding/json"
	"encoding/pem"
	"maps"
	"slices"
	"testing"
	"time"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config/configtest"
)

const (
	serviceAccountEnv = "FIREBASE_SERVICE_ACCOUNT"
	projectIDEnv      = "FIREBASE_PROJECT_ID"
	senderIDEnv       = "FIREBASE_SENDER_ID"
	tokenURI          = "https://token.example.com"
	keyMarker         = "s3cret-private-key"
)

var publicFirebaseEnv = map[string]string{
	projectIDEnv:              configtest.ProjectID,
	"FIREBASE_API_KEY":        "api-key",
	senderIDEnv:               "123456789012",
	"FIREBASE_WEB_APP_ID":     "web-app",
	"FIREBASE_WEB_VAPID_KEY":  "vapid",
	"FIREBASE_ANDROID_APP_ID": "android-app",
}

func encodeKey(t *testing.T, kind string, account config.ServiceAccount) string {
	t.Helper()
	encoded, err := json.Marshal(struct {
		config.ServiceAccount
		Type string `json:"type"`
	}{ServiceAccount: account, Type: kind})
	require.NoError(t, err)

	return string(encoded)
}

func setFirebaseEnv(t *testing.T, serviceAccount string) {
	t.Helper()
	setValidEnv(t)
	t.Setenv(serviceAccountEnv, serviceAccount)
	for variable, value := range publicFirebaseEnv {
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
	account := configtest.NewServiceAccount(t, tokenURI)
	validKey := encodeKey(t, "service_account", account)

	t.Run("push is off when nothing is set", func(t *testing.T) {
		setFirebaseEnv(t, "")
		for variable := range publicFirebaseEnv {
			t.Setenv(variable, "")
		}

		cfg := config.Load()
		require.NoError(t, cfg.Validate())
		assert.Nil(t, cfg.Firebase())
	})

	t.Run("reads every value", func(t *testing.T) {
		setFirebaseEnv(t, validKey)

		cfg := config.Load()
		require.NoError(t, cfg.Validate())
		assert.Equal(t, &config.Firebase{
			ServiceAccount: account,
			ProjectID:      configtest.ProjectID,
			APIKey:         "api-key",
			SenderID:       "123456789012",
			WebAppID:       "web-app",
			WebVapidKey:    "vapid",
			AndroidAppID:   "android-app",
		}, cfg.Firebase())
	})

	for _, variable := range append(slices.Collect(maps.Keys(publicFirebaseEnv)), serviceAccountEnv) {
		t.Run("only "+variable+" missing", func(t *testing.T) {
			setFirebaseEnv(t, validKey)
			t.Setenv(variable, "")

			valueErr := firebaseError(t)

			require.ErrorIs(t, valueErr, config.ErrMissingValue)
			assert.Equal(t, variable, valueErr.Variable)
		})
	}

	t.Run("sender id in scientific notation", func(t *testing.T) {
		setFirebaseEnv(t, validKey)
		t.Setenv(senderIDEnv, "1.23456789012e+11")

		valueErr := firebaseError(t)

		require.ErrorIs(t, valueErr, config.ErrInvalidSenderID)
		assert.Equal(t, senderIDEnv, valueErr.Variable)
	})

	t.Run("service account of another project", func(t *testing.T) {
		setFirebaseEnv(t, validKey)
		t.Setenv(projectIDEnv, "other-project")

		valueErr := firebaseError(t)

		require.ErrorIs(t, valueErr, config.ErrServiceAccountProject)
		assert.Equal(t, projectIDEnv, valueErr.Variable)
		assert.Equal(t, "other-project", valueErr.Value)
	})
}

func TestServiceAccountPrivateKey(t *testing.T) {
	rsaKey, err := rsa.GenerateKey(rand.Reader, 2048)
	require.NoError(t, err)
	_, ed25519Key, err := ed25519.GenerateKey(rand.Reader)
	require.NoError(t, err)
	pkcs1 := string(pem.EncodeToMemory(&pem.Block{Type: "RSA PRIVATE KEY", Bytes: x509.MarshalPKCS1PrivateKey(rsaKey)}))
	account := func(privateKey string) config.ServiceAccount {
		return config.ServiceAccount{ProjectID: configtest.ProjectID, ClientEmail: "push@example.com", PrivateKey: privateKey, TokenURI: tokenURI}
	}
	without := func(change func(*config.ServiceAccount)) config.ServiceAccount {
		changed := account(pkcs1)
		change(&changed)

		return changed
	}

	t.Run("accepts a PKCS1 key", func(t *testing.T) {
		setFirebaseEnv(t, encodeKey(t, "service_account", account(pkcs1)))

		cfg := config.Load()
		require.NoError(t, cfg.Validate())
	})

	broken := string(pem.EncodeToMemory(&pem.Block{Type: "PRIVATE KEY", Bytes: []byte(keyMarker)}))
	invalid := map[string]string{
		"that is not json":           keyMarker,
		"of another type":            encodeKey(t, "authorized_user", account(pkcs1)),
		"without a private key":      encodeKey(t, "service_account", account("")),
		"with a key that is not PEM": encodeKey(t, "service_account", account(keyMarker)),
		"with a broken PEM key":      encodeKey(t, "service_account", account(broken)),
		"with a key that is not RSA": encodeKey(t, "service_account", account(configtest.EncodePKCS8(t, ed25519Key))),
		"without a client email":     encodeKey(t, "service_account", without(func(a *config.ServiceAccount) { a.ClientEmail = "" })),
		"without a token uri":        encodeKey(t, "service_account", without(func(a *config.ServiceAccount) { a.TokenURI = "" })),
	}
	for name, value := range invalid {
		t.Run("refuses a key "+name+" without showing it", func(t *testing.T) {
			setFirebaseEnv(t, value)

			valueErr := firebaseError(t)

			assert.Equal(t, serviceAccountEnv, valueErr.Variable)
			assert.Empty(t, valueErr.Value)
			assert.Equal(t, config.ErrInvalidServiceAccount, valueErr.Err)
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
