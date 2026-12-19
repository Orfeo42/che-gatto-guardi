package config

import (
	"errors"
	"fmt"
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

var ErrInvalidHealthPort = errors.New("invalid health port")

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
		return fmt.Errorf("%w: %s=%q: %w", ErrInvalidHealthPort, healthPortEnv, c.rawHealthPort, err)
	}
	if port < minPort || port > maxPort {
		return fmt.Errorf("%w: %s=%d out of range %d-%d", ErrInvalidHealthPort, healthPortEnv, port, minPort, maxPort)
	}
	c.healthPort = int(port)

	return nil
}

func (c Config) HealthPort() int {
	return c.healthPort
}
