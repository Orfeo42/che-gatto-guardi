package config_test

import (
	"strings"
	"testing"
	"time"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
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

	tests := []struct {
		name      string
		variable  string
		value     string
		wantErr   error
		wantValue string
	}{
		{name: "api port not numeric", variable: "API_PORT", value: "abc", wantErr: config.ErrInvalidPort, wantValue: "abc"},
		{name: "api port below range", variable: "API_PORT", value: "0", wantErr: config.ErrPortOutOfRange, wantValue: "0"},
		{name: "api port above range", variable: "API_PORT", value: "65536", wantErr: config.ErrPortOutOfRange, wantValue: "65536"},
		{name: "api port equals health port", variable: "API_PORT", value: "8081", wantErr: config.ErrPortConflict, wantValue: "8081"},
		{name: "origin not absolute", variable: "WEB_ORIGIN", value: "localhost:8090", wantErr: config.ErrInvalidOrigin, wantValue: "localhost:8090"},
		{name: "origin bad scheme", variable: "WEB_ORIGIN", value: "ftp://localhost", wantErr: config.ErrInvalidOrigin, wantValue: "ftp://localhost"},
		{name: "origin without host", variable: "WEB_ORIGIN", value: "http://", wantErr: config.ErrInvalidOrigin, wantValue: "http://"},
		{name: "origin with path", variable: "WEB_ORIGIN", value: "http://localhost/app", wantErr: config.ErrInvalidOrigin, wantValue: "http://localhost/app"},
		{name: "origin with trailing slash", variable: "WEB_ORIGIN", value: "http://localhost/", wantErr: config.ErrInvalidOrigin, wantValue: "http://localhost/"},
		{name: "origin with query", variable: "WEB_ORIGIN", value: "http://localhost?a=b", wantErr: config.ErrInvalidOrigin, wantValue: "http://localhost?a=b"},
		{name: "origin with fragment", variable: "WEB_ORIGIN", value: "http://localhost#top", wantErr: config.ErrInvalidOrigin, wantValue: "http://localhost#top"},
		{name: "origin unparsable", variable: "WEB_ORIGIN", value: "http://[::1", wantErr: config.ErrInvalidOrigin, wantValue: "http://[::1"},
		{name: "postgres host missing", variable: "POSTGRES_HOST", value: "", wantErr: config.ErrMissingValue},
		{name: "postgres port missing", variable: "POSTGRES_PORT", value: "", wantErr: config.ErrMissingValue},
		{name: "postgres port not numeric", variable: "POSTGRES_PORT", value: "abc", wantErr: config.ErrInvalidPort, wantValue: "abc"},
		{name: "postgres port below range", variable: "POSTGRES_PORT", value: "0", wantErr: config.ErrPortOutOfRange, wantValue: "0"},
		{name: "postgres port above range", variable: "POSTGRES_PORT", value: "65536", wantErr: config.ErrPortOutOfRange, wantValue: "65536"},
		{name: "postgres user missing", variable: "POSTGRES_USER", value: "", wantErr: config.ErrMissingValue},
		{name: "postgres password missing", variable: "POSTGRES_PASSWORD", value: "", wantErr: config.ErrMissingValue},
		{name: "postgres db missing", variable: "POSTGRES_DB", value: "", wantErr: config.ErrMissingValue},
		{name: "s3 host missing", variable: "S3_HOST", value: "", wantErr: config.ErrMissingValue},
		{name: "s3 port missing", variable: "S3_PORT", value: "", wantErr: config.ErrMissingValue},
		{name: "s3 port not numeric", variable: "S3_PORT", value: "abc", wantErr: config.ErrInvalidPort, wantValue: "abc"},
		{name: "s3 port below range", variable: "S3_PORT", value: "0", wantErr: config.ErrPortOutOfRange, wantValue: "0"},
		{name: "s3 port above range", variable: "S3_PORT", value: "65536", wantErr: config.ErrPortOutOfRange, wantValue: "65536"},
		{name: "s3 region missing", variable: "S3_REGION", value: "", wantErr: config.ErrMissingValue},
		{name: "s3 access key id missing", variable: "S3_ACCESS_KEY_ID", value: "", wantErr: config.ErrMissingValue},
		{name: "s3 secret access key missing", variable: "S3_SECRET_ACCESS_KEY", value: "", wantErr: config.ErrMissingValue},
		{name: "s3 bucket missing", variable: "S3_BUCKET", value: "", wantErr: config.ErrMissingValue},
		{name: "local user name missing", variable: "LOCAL_USER_NAME", value: "", wantErr: config.ErrMissingValue},
		{name: "local user email missing", variable: "LOCAL_USER_EMAIL", value: "", wantErr: config.ErrMissingValue},
		{name: "local user email unparsable", variable: "LOCAL_USER_EMAIL", value: "not-an-email", wantErr: config.ErrInvalidEmail, wantValue: "not-an-email"},
		{name: "local user email with display name", variable: "LOCAL_USER_EMAIL", value: "Local <local@example.com>", wantErr: config.ErrInvalidEmail, wantValue: "Local <local@example.com>"},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			setValidEnv(t)
			t.Setenv(tt.variable, tt.value)

			cfg := config.Load()
			err := cfg.Validate()
			require.ErrorIs(t, err, tt.wantErr)
			var valueErr *config.ValueError
			require.ErrorAs(t, err, &valueErr)
			assert.Equal(t, tt.variable, valueErr.Variable)
			assert.Equal(t, tt.wantValue, valueErr.Value)
		})
	}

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
