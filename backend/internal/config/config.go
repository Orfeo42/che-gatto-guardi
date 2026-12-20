package config

import (
	"errors"
	"os"
	"strconv"
)

const (
	healthPortEnv     = "HEALTH_PORT"
	defaultHealthPort = "8081"
	minPort           = 1
	maxPort           = 65535
	portBase          = 10
	portBitSize       = 32
)

var (
	ErrInvalidHealthPort = errors.New("invalid health port")
	ErrPortOutOfRange    = errors.New("port out of range")
)

type ValueError struct {
	Variable string
	Value    string
	Err      error
}

func (e *ValueError) Error() string {
	return "invalid configuration value"
}

func (e *ValueError) Unwrap() error {
	return e.Err
}

type Config struct {
	rawHealthPort string
	healthPort    int
}

func Load() Config {
	rawHealthPort, ok := os.LookupEnv(healthPortEnv)
	if !ok || rawHealthPort == "" {
		rawHealthPort = defaultHealthPort
	}

	return Config{rawHealthPort: rawHealthPort}
}

func (c *Config) Validate() error {
	port, err := strconv.ParseInt(c.rawHealthPort, portBase, portBitSize)
	if err != nil {
		return &ValueError{Variable: healthPortEnv, Value: c.rawHealthPort, Err: errors.Join(ErrInvalidHealthPort, err)}
	}
	if port < minPort || port > maxPort {
		return &ValueError{Variable: healthPortEnv, Value: c.rawHealthPort, Err: errors.Join(ErrInvalidHealthPort, ErrPortOutOfRange)}
	}
	c.healthPort = int(port)

	return nil
}

func (c Config) HealthPort() int {
	return c.healthPort
}
