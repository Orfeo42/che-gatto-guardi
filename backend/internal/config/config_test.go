package config_test

import (
	"strings"
	"testing"
	"time"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config/configtest"
)

const (
	defaultPort  = 8081
	overridePort = 9090

	defaultAPIPort    = 8080
	overrideAPIPort   = 9000
	postgresPort      = 5432
	defaultOrigin     = "http://localhost:8090"
	validEmail        = "local@example.com"
	postgresPassword  = "s3cret-password"
	validPostgresPort = "5432"
	s3Port            = 3900
	validS3Port       = "3900"
	s3SecretKey       = "s3-secret-key"
)

func setValidEnv(t *testing.T) {
	t.Helper()
	t.Setenv("HEALTH_PORT", "")
	t.Setenv("API_PORT", "")
	t.Setenv("WEB_ORIGIN", "")
	t.Setenv("POSTGRES_HOST", "localhost")
	t.Setenv("POSTGRES_PORT", validPostgresPort)
	t.Setenv("POSTGRES_USER", "gatto")
	t.Setenv("POSTGRES_PASSWORD", postgresPassword)
	t.Setenv("POSTGRES_DB", "gatto")
	t.Setenv("S3_HOST", "localhost")
	t.Setenv("S3_PORT", validS3Port)
	t.Setenv("S3_REGION", "garage")
	t.Setenv("S3_ACCESS_KEY_ID", "key-id")
	t.Setenv("S3_SECRET_ACCESS_KEY", s3SecretKey)
	t.Setenv("S3_BUCKET", "dog-photos")
	t.Setenv("LOCAL_USER_NAME", "Local user")
	t.Setenv("LOCAL_USER_EMAIL", validEmail)
	t.Setenv("DEFAULT_CURRENCY", "")
	configtest.ClearFirebaseEnv(t)
}

func requireValueError(t *testing.T, variable, value string, wantErr error, wantValue string) {
	t.Helper()

	setValidEnv(t)
	t.Setenv(variable, value)

	cfg := config.Load()
	err := cfg.Validate()
	require.ErrorIs(t, err, wantErr)
	var valueErr *config.ValueError
	require.ErrorAs(t, err, &valueErr)
	assert.Equal(t, variable, valueErr.Variable)
	assert.Equal(t, wantValue, valueErr.Value)
}

func TestValidate(t *testing.T) {
	t.Run("default port when unset", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv("HEALTH_PORT", "")

		cfg := config.Load()
		require.NoError(t, cfg.Validate())
		assert.Equal(t, defaultPort, cfg.HealthPort())
	})

	t.Run("valid override", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv("HEALTH_PORT", "9090")

		cfg := config.Load()
		require.NoError(t, cfg.Validate())
		assert.Equal(t, overridePort, cfg.HealthPort())
	})

	t.Run("non numeric port", func(t *testing.T) {
		t.Setenv("HEALTH_PORT", "abc")

		cfg := config.Load()
		err := cfg.Validate()
		require.ErrorIs(t, err, config.ErrInvalidHealthPort)
		var valueErr *config.ValueError
		require.ErrorAs(t, err, &valueErr)
		assert.Equal(t, "HEALTH_PORT", valueErr.Variable)
		assert.Equal(t, "abc", valueErr.Value)
	})

	t.Run("port below range", func(t *testing.T) {
		t.Setenv("HEALTH_PORT", "0")

		cfg := config.Load()
		err := cfg.Validate()
		require.ErrorIs(t, err, config.ErrInvalidHealthPort)
		require.ErrorIs(t, err, config.ErrPortOutOfRange)
		var valueErr *config.ValueError
		require.ErrorAs(t, err, &valueErr)
		assert.Equal(t, "HEALTH_PORT", valueErr.Variable)
		assert.Equal(t, "0", valueErr.Value)
	})

	t.Run("port above range", func(t *testing.T) {
		t.Setenv("HEALTH_PORT", "65536")

		cfg := config.Load()
		err := cfg.Validate()
		require.ErrorIs(t, err, config.ErrInvalidHealthPort)
		require.ErrorIs(t, err, config.ErrPortOutOfRange)
		var valueErr *config.ValueError
		require.ErrorAs(t, err, &valueErr)
		assert.Equal(t, "HEALTH_PORT", valueErr.Variable)
		assert.Equal(t, "65536", valueErr.Value)
	})
}

func TestValueErrorError(t *testing.T) {
	t.Run("static message regardless of fields", func(t *testing.T) {
		err := &config.ValueError{Variable: "X", Value: "y", Err: config.ErrInvalidHealthPort}
		assert.Equal(t, "invalid configuration value", err.Error())
	})
}

func TestValidateNewVariables(t *testing.T) {
	t.Run("defaults and valid values", func(t *testing.T) {
		setValidEnv(t)

		cfg := config.Load()
		require.NoError(t, cfg.Validate())
		assert.Equal(t, defaultAPIPort, cfg.APIPort())
		assert.Equal(t, defaultOrigin, cfg.WebOrigin())
		assert.Equal(t, config.Postgres{
			Host:     "localhost",
			Port:     postgresPort,
			User:     "gatto",
			Password: postgresPassword,
			Database: "gatto",
		}, cfg.Postgres())
		assert.Equal(t, config.S3{
			Host:            "localhost",
			Port:            s3Port,
			Region:          "garage",
			AccessKeyID:     "key-id",
			SecretAccessKey: s3SecretKey,
			Bucket:          "dog-photos",
		}, cfg.S3())
		assert.Equal(t, config.LocalUser{Name: "Local user", Email: validEmail}, cfg.LocalUser())
	})

	t.Run("api port override and https origin", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv("API_PORT", "9000")
		t.Setenv("WEB_ORIGIN", "https://app.example.com:8443")

		cfg := config.Load()
		require.NoError(t, cfg.Validate())
		assert.Equal(t, overrideAPIPort, cfg.APIPort())
		assert.Equal(t, "https://app.example.com:8443", cfg.WebOrigin())
	})

	t.Run("api port not numeric", func(t *testing.T) {
		requireValueError(t, "API_PORT", "abc", config.ErrInvalidPort, "abc")
	})

	t.Run("api port below range", func(t *testing.T) {
		requireValueError(t, "API_PORT", "0", config.ErrPortOutOfRange, "0")
	})

	t.Run("api port above range", func(t *testing.T) {
		requireValueError(t, "API_PORT", "65536", config.ErrPortOutOfRange, "65536")
	})

	t.Run("api port equals health port", func(t *testing.T) {
		requireValueError(t, "API_PORT", "8081", config.ErrPortConflict, "8081")
	})

	t.Run("origin not absolute", func(t *testing.T) {
		requireValueError(t, "WEB_ORIGIN", "localhost:8090", config.ErrInvalidOrigin, "localhost:8090")
	})

	t.Run("origin bad scheme", func(t *testing.T) {
		requireValueError(t, "WEB_ORIGIN", "ftp://localhost", config.ErrInvalidOrigin, "ftp://localhost")
	})

	t.Run("origin without host", func(t *testing.T) {
		requireValueError(t, "WEB_ORIGIN", "http://", config.ErrInvalidOrigin, "http://")
	})

	t.Run("origin with path", func(t *testing.T) {
		requireValueError(t, "WEB_ORIGIN", "http://localhost/app", config.ErrInvalidOrigin, "http://localhost/app")
	})

	t.Run("origin with trailing slash", func(t *testing.T) {
		requireValueError(t, "WEB_ORIGIN", "http://localhost/", config.ErrInvalidOrigin, "http://localhost/")
	})

	t.Run("origin with query", func(t *testing.T) {
		requireValueError(t, "WEB_ORIGIN", "http://localhost?a=b", config.ErrInvalidOrigin, "http://localhost?a=b")
	})

	t.Run("origin with fragment", func(t *testing.T) {
		requireValueError(t, "WEB_ORIGIN", "http://localhost#top", config.ErrInvalidOrigin, "http://localhost#top")
	})

	t.Run("origin unparsable", func(t *testing.T) {
		requireValueError(t, "WEB_ORIGIN", "http://[::1", config.ErrInvalidOrigin, "http://[::1")
	})

	t.Run("postgres host missing", func(t *testing.T) {
		requireValueError(t, "POSTGRES_HOST", "", config.ErrMissingValue, "")
	})

	t.Run("postgres port missing", func(t *testing.T) {
		requireValueError(t, "POSTGRES_PORT", "", config.ErrMissingValue, "")
	})

	t.Run("postgres port not numeric", func(t *testing.T) {
		requireValueError(t, "POSTGRES_PORT", "abc", config.ErrInvalidPort, "abc")
	})

	t.Run("postgres port below range", func(t *testing.T) {
		requireValueError(t, "POSTGRES_PORT", "0", config.ErrPortOutOfRange, "0")
	})

	t.Run("postgres port above range", func(t *testing.T) {
		requireValueError(t, "POSTGRES_PORT", "65536", config.ErrPortOutOfRange, "65536")
	})

	t.Run("postgres user missing", func(t *testing.T) {
		requireValueError(t, "POSTGRES_USER", "", config.ErrMissingValue, "")
	})

	t.Run("postgres password missing", func(t *testing.T) {
		requireValueError(t, "POSTGRES_PASSWORD", "", config.ErrMissingValue, "")
	})

	t.Run("postgres db missing", func(t *testing.T) {
		requireValueError(t, "POSTGRES_DB", "", config.ErrMissingValue, "")
	})

	t.Run("s3 host missing", func(t *testing.T) {
		requireValueError(t, "S3_HOST", "", config.ErrMissingValue, "")
	})

	t.Run("s3 port missing", func(t *testing.T) {
		requireValueError(t, "S3_PORT", "", config.ErrMissingValue, "")
	})

	t.Run("s3 port not numeric", func(t *testing.T) {
		requireValueError(t, "S3_PORT", "abc", config.ErrInvalidPort, "abc")
	})

	t.Run("s3 port below range", func(t *testing.T) {
		requireValueError(t, "S3_PORT", "0", config.ErrPortOutOfRange, "0")
	})

	t.Run("s3 port above range", func(t *testing.T) {
		requireValueError(t, "S3_PORT", "65536", config.ErrPortOutOfRange, "65536")
	})

	t.Run("s3 region missing", func(t *testing.T) {
		requireValueError(t, "S3_REGION", "", config.ErrMissingValue, "")
	})

	t.Run("s3 access key id missing", func(t *testing.T) {
		requireValueError(t, "S3_ACCESS_KEY_ID", "", config.ErrMissingValue, "")
	})

	t.Run("s3 secret access key missing", func(t *testing.T) {
		requireValueError(t, "S3_SECRET_ACCESS_KEY", "", config.ErrMissingValue, "")
	})

	t.Run("s3 bucket missing", func(t *testing.T) {
		requireValueError(t, "S3_BUCKET", "", config.ErrMissingValue, "")
	})

	t.Run("local user name missing", func(t *testing.T) {
		requireValueError(t, "LOCAL_USER_NAME", "", config.ErrMissingValue, "")
	})

	t.Run("local user email missing", func(t *testing.T) {
		requireValueError(t, "LOCAL_USER_EMAIL", "", config.ErrMissingValue, "")
	})

	t.Run("local user email unparsable", func(t *testing.T) {
		requireValueError(t, "LOCAL_USER_EMAIL", "not-an-email", config.ErrInvalidEmail, "not-an-email")
	})

	t.Run("local user email with display name", func(t *testing.T) {
		requireValueError(t, "LOCAL_USER_EMAIL", "Local <local@example.com>", config.ErrInvalidEmail, "Local <local@example.com>")
	})

	t.Run("password never in error value", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv("POSTGRES_PORT", "abc")

		cfg := config.Load()
		err := cfg.Validate()
		var valueErr *config.ValueError
		require.ErrorAs(t, err, &valueErr)
		assert.False(t, strings.Contains(valueErr.Value, postgresPassword))
	})

	t.Run("s3 secret never in error value", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv("S3_PORT", "abc")

		cfg := config.Load()
		err := cfg.Validate()
		var valueErr *config.ValueError
		require.ErrorAs(t, err, &valueErr)
		assert.False(t, strings.Contains(valueErr.Value, s3SecretKey))
	})

	t.Run("s3 error wins over local user", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv("S3_BUCKET", "")
		t.Setenv("LOCAL_USER_NAME", "")

		cfg := config.Load()
		err := cfg.Validate()
		var valueErr *config.ValueError
		require.ErrorAs(t, err, &valueErr)
		assert.Equal(t, "S3_BUCKET", valueErr.Variable)
	})

	t.Run("health port error wins over later errors", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv("HEALTH_PORT", "abc")
		t.Setenv("API_PORT", "abc")
		t.Setenv("POSTGRES_HOST", "")

		cfg := config.Load()
		err := cfg.Validate()
		require.ErrorIs(t, err, config.ErrInvalidHealthPort)
		var valueErr *config.ValueError
		require.ErrorAs(t, err, &valueErr)
		assert.Equal(t, "HEALTH_PORT", valueErr.Variable)
	})

	t.Run("api port error wins over origin and postgres", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv("API_PORT", "abc")
		t.Setenv("WEB_ORIGIN", "nope")
		t.Setenv("POSTGRES_HOST", "")

		cfg := config.Load()
		err := cfg.Validate()
		var valueErr *config.ValueError
		require.ErrorAs(t, err, &valueErr)
		assert.Equal(t, "API_PORT", valueErr.Variable)
	})

	t.Run("origin error wins over postgres and local user", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv("WEB_ORIGIN", "nope")
		t.Setenv("POSTGRES_HOST", "")
		t.Setenv("LOCAL_USER_NAME", "")

		cfg := config.Load()
		err := cfg.Validate()
		var valueErr *config.ValueError
		require.ErrorAs(t, err, &valueErr)
		assert.Equal(t, "WEB_ORIGIN", valueErr.Variable)
	})

	t.Run("postgres error wins over local user", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv("POSTGRES_DB", "")
		t.Setenv("LOCAL_USER_NAME", "")

		cfg := config.Load()
		err := cfg.Validate()
		var valueErr *config.ValueError
		require.ErrorAs(t, err, &valueErr)
		assert.Equal(t, "POSTGRES_DB", valueErr.Variable)
	})
}

func TestDefaultCurrency(t *testing.T) {
	const (
		currencyEUR = "EUR"
		currencyUSD = "USD"
		variable    = "DEFAULT_CURRENCY"
	)

	t.Run("defaults to EUR when unset", func(t *testing.T) {
		setValidEnv(t)

		cfg := config.Load()
		require.NoError(t, cfg.Validate())
		assert.Equal(t, currencyEUR, cfg.DefaultCurrency())
	})

	t.Run("valid override", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv(variable, currencyUSD)

		cfg := config.Load()
		require.NoError(t, cfg.Validate())
		assert.Equal(t, currencyUSD, cfg.DefaultCurrency())
	})

	t.Run("invalid lowercase", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv(variable, "eur")

		cfg := config.Load()
		err := cfg.Validate()
		require.ErrorIs(t, err, config.ErrInvalidCurrency)
		var valueErr *config.ValueError
		require.ErrorAs(t, err, &valueErr)
		assert.Equal(t, variable, valueErr.Variable)
		assert.Equal(t, "eur", valueErr.Value)
	})

	t.Run("invalid too short", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv(variable, "EU")

		cfg := config.Load()
		err := cfg.Validate()
		require.ErrorIs(t, err, config.ErrInvalidCurrency)
		var valueErr *config.ValueError
		require.ErrorAs(t, err, &valueErr)
		assert.Equal(t, variable, valueErr.Variable)
		assert.Equal(t, "EU", valueErr.Value)
	})

	t.Run("invalid too long", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv(variable, "EURO")

		cfg := config.Load()
		err := cfg.Validate()
		require.ErrorIs(t, err, config.ErrInvalidCurrency)
		var valueErr *config.ValueError
		require.ErrorAs(t, err, &valueErr)
		assert.Equal(t, variable, valueErr.Variable)
		assert.Equal(t, "EURO", valueErr.Value)
	})

	t.Run("invalid digit", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv(variable, "E1R")

		cfg := config.Load()
		err := cfg.Validate()
		require.ErrorIs(t, err, config.ErrInvalidCurrency)
		var valueErr *config.ValueError
		require.ErrorAs(t, err, &valueErr)
		assert.Equal(t, variable, valueErr.Variable)
		assert.Equal(t, "E1R", valueErr.Value)
	})

	t.Run("invalid leading space", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv(variable, " EUR")

		cfg := config.Load()
		err := cfg.Validate()
		require.ErrorIs(t, err, config.ErrInvalidCurrency)
		var valueErr *config.ValueError
		require.ErrorAs(t, err, &valueErr)
		assert.Equal(t, variable, valueErr.Variable)
		assert.Equal(t, " EUR", valueErr.Value)
	})
}

func TestOverdueCheckInterval(t *testing.T) {
	const (
		variable        = "OVERDUE_CHECK_INTERVAL"
		overrideRaw     = "30s"
		overrideValue   = 30 * time.Second
		defaultInterval = time.Minute
	)

	t.Run("defaults to one minute when unset", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv(variable, "")

		cfg := config.Load()
		require.NoError(t, cfg.Validate())
		assert.Equal(t, defaultInterval, cfg.OverdueCheckInterval())
	})

	t.Run("valid override", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv(variable, overrideRaw)

		cfg := config.Load()
		require.NoError(t, cfg.Validate())
		assert.Equal(t, overrideValue, cfg.OverdueCheckInterval())
	})

	t.Run("not a duration", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv(variable, "soon")

		cfg := config.Load()
		err := cfg.Validate()
		require.ErrorIs(t, err, config.ErrInvalidInterval)
		var valueErr *config.ValueError
		require.ErrorAs(t, err, &valueErr)
		assert.Equal(t, variable, valueErr.Variable)
		assert.Equal(t, "soon", valueErr.Value)
	})

	t.Run("zero", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv(variable, "0s")

		cfg := config.Load()
		require.ErrorIs(t, cfg.Validate(), config.ErrInvalidInterval)
	})

	t.Run("negative", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv(variable, "-1m")

		cfg := config.Load()
		require.ErrorIs(t, cfg.Validate(), config.ErrInvalidInterval)
	})
}

func TestTimeZone(t *testing.T) {
	const (
		variable    = "APP_TIMEZONE"
		zoneRome    = "Europe/Rome"
		zoneNewYork = "America/New_York"
	)

	t.Run("defaults to Europe/Rome when unset", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv(variable, "")

		cfg := config.Load()
		require.NoError(t, cfg.Validate())
		assert.Equal(t, zoneRome, cfg.TimeZone().String())
	})

	t.Run("valid override", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv(variable, zoneNewYork)

		cfg := config.Load()
		require.NoError(t, cfg.Validate())
		assert.Equal(t, zoneNewYork, cfg.TimeZone().String())
	})

	t.Run("unknown zone", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv(variable, "Mars/Olympus")

		cfg := config.Load()
		err := cfg.Validate()
		require.ErrorIs(t, err, config.ErrInvalidTimezone)
		var valueErr *config.ValueError
		require.ErrorAs(t, err, &valueErr)
		assert.Equal(t, variable, valueErr.Variable)
		assert.Equal(t, "Mars/Olympus", valueErr.Value)
	})
}

func TestValidateMigrate(t *testing.T) {
	t.Run("requires only the database settings", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv("S3_HOST", "")
		t.Setenv("LOCAL_USER_NAME", "")

		cfg := config.Load()
		require.NoError(t, cfg.ValidateMigrate())
		assert.Equal(t, "gatto", cfg.Postgres().Database)
		assert.NotZero(t, cfg.Postgres().Port)
	})

	t.Run("missing database host returns error", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv("POSTGRES_HOST", "")

		cfg := config.Load()
		require.ErrorIs(t, cfg.ValidateMigrate(), config.ErrMissingValue)
	})
}

func TestValidateSeed(t *testing.T) {
	t.Run("does not require the storage settings", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv("S3_HOST", "")
		t.Setenv("APP_TIMEZONE", "")

		cfg := config.Load()
		require.NoError(t, cfg.ValidateSeed())
		assert.Equal(t, validEmail, cfg.LocalUser().Email)
		assert.Equal(t, "EUR", cfg.DefaultCurrency())
		assert.Equal(t, "Europe/Rome", cfg.TimeZone().String())
	})

	t.Run("missing database host returns error", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv("POSTGRES_HOST", "")

		cfg := config.Load()
		require.ErrorIs(t, cfg.ValidateSeed(), config.ErrMissingValue)
	})

	t.Run("missing local user returns error", func(t *testing.T) {
		setValidEnv(t)
		t.Setenv("LOCAL_USER_NAME", "")

		cfg := config.Load()
		require.ErrorIs(t, cfg.ValidateSeed(), config.ErrMissingValue)
	})
}
