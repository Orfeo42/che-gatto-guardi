package config_test

import (
	"testing"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
)

const (
	defaultPort  = 8081
	overridePort = 9090
)

func TestValidate(t *testing.T) {
	t.Run("default port when unset", func(t *testing.T) {
		t.Setenv("HEALTH_PORT", "")

		cfg := config.Load()
		require.NoError(t, cfg.Validate())
		assert.Equal(t, defaultPort, cfg.HealthPort())
	})

	t.Run("valid override", func(t *testing.T) {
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
