package config

import (
	"errors"
	"net/mail"
	"net/url"
	"os"
	"regexp"
	"strconv"
)

const (
	healthPortEnv       = "HEALTH_PORT"
	apiPortEnv          = "API_PORT"
	webOriginEnv        = "WEB_ORIGIN"
	postgresHostEnv     = "POSTGRES_HOST"
	postgresPortEnv     = "POSTGRES_PORT"
	postgresUserEnv     = "POSTGRES_USER"
	postgresPasswordEnv = "POSTGRES_PASSWORD"
	postgresDBEnv       = "POSTGRES_DB"
	localUserNameEnv    = "LOCAL_USER_NAME"
	localUserEmailEnv   = "LOCAL_USER_EMAIL"
	defaultCurrencyEnv  = "DEFAULT_CURRENCY"

	defaultHealthPort = "8081"
	defaultAPIPort    = "8080"
	defaultWebOrigin  = "http://localhost:8090"
	defaultCurrency   = "EUR"

	currencyPattern = "^[A-Z]{3}$"

	schemeHTTP  = "http"
	schemeHTTPS = "https"

	minPort     = 1
	maxPort     = 65535
	portBase    = 10
	portBitSize = 32
)

var (
	ErrInvalidHealthPort = errors.New("invalid health port")
	ErrInvalidPort       = errors.New("invalid port")
	ErrPortOutOfRange    = errors.New("port out of range")
	ErrPortConflict      = errors.New("port conflict")
	ErrMissingValue      = errors.New("missing value")
	ErrInvalidOrigin     = errors.New("invalid origin")
	ErrInvalidEmail      = errors.New("invalid email")
	ErrInvalidCurrency   = errors.New("invalid currency")
)

var currencyRegexp = regexp.MustCompile(currencyPattern)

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

type Postgres struct {
	Host     string
	Port     uint16
	User     string
	Password string
	Database string
}

type LocalUser struct {
	Name  string
	Email string
}

type Config struct {
	rawHealthPort    string
	rawAPIPort       string
	rawWebOrigin     string
	rawPostgresPort  string
	rawLocalUserMail string
	rawCurrency      string

	healthPort int
	apiPort    int
	webOrigin  string
	postgres   Postgres
	localUser  LocalUser
	currency   string
}

func Load() Config {
	return Config{
		rawHealthPort:    envOrDefault(healthPortEnv, defaultHealthPort),
		rawAPIPort:       envOrDefault(apiPortEnv, defaultAPIPort),
		rawWebOrigin:     envOrDefault(webOriginEnv, defaultWebOrigin),
		rawPostgresPort:  os.Getenv(postgresPortEnv),
		rawLocalUserMail: os.Getenv(localUserEmailEnv),
		rawCurrency:      envOrDefault(defaultCurrencyEnv, defaultCurrency),
		postgres: Postgres{
			Host:     os.Getenv(postgresHostEnv),
			User:     os.Getenv(postgresUserEnv),
			Password: os.Getenv(postgresPasswordEnv),
			Database: os.Getenv(postgresDBEnv),
		},
		localUser: LocalUser{Name: os.Getenv(localUserNameEnv)},
	}
}

func (c *Config) Validate() error {
	healthPort, err := parsePort(healthPortEnv, c.rawHealthPort, ErrInvalidHealthPort)
	if err != nil {
		return err
	}

	apiPort, err := parsePort(apiPortEnv, c.rawAPIPort, ErrInvalidPort)
	if err != nil {
		return err
	}
	if apiPort == healthPort {
		return &ValueError{Variable: apiPortEnv, Value: c.rawAPIPort, Err: ErrPortConflict}
	}

	origin, err := url.Parse(c.rawWebOrigin)
	if err != nil {
		return &ValueError{Variable: webOriginEnv, Value: c.rawWebOrigin, Err: errors.Join(ErrInvalidOrigin, err)}
	}
	validScheme := origin.Scheme == schemeHTTP || origin.Scheme == schemeHTTPS
	if !validScheme || origin.Host == "" || origin.Path != "" || origin.RawQuery != "" || origin.ForceQuery || origin.Fragment != "" {
		return &ValueError{Variable: webOriginEnv, Value: c.rawWebOrigin, Err: ErrInvalidOrigin}
	}

	if c.postgres.Host == "" {
		return &ValueError{Variable: postgresHostEnv, Err: ErrMissingValue}
	}
	if c.rawPostgresPort == "" {
		return &ValueError{Variable: postgresPortEnv, Err: ErrMissingValue}
	}
	postgresPort, err := parsePort(postgresPortEnv, c.rawPostgresPort, ErrInvalidPort)
	if err != nil {
		return err
	}
	if c.postgres.User == "" {
		return &ValueError{Variable: postgresUserEnv, Err: ErrMissingValue}
	}
	if c.postgres.Password == "" {
		return &ValueError{Variable: postgresPasswordEnv, Err: ErrMissingValue}
	}
	if c.postgres.Database == "" {
		return &ValueError{Variable: postgresDBEnv, Err: ErrMissingValue}
	}

	if c.localUser.Name == "" {
		return &ValueError{Variable: localUserNameEnv, Err: ErrMissingValue}
	}
	if c.rawLocalUserMail == "" {
		return &ValueError{Variable: localUserEmailEnv, Err: ErrMissingValue}
	}
	address, err := mail.ParseAddress(c.rawLocalUserMail)
	if err != nil {
		return &ValueError{Variable: localUserEmailEnv, Value: c.rawLocalUserMail, Err: errors.Join(ErrInvalidEmail, err)}
	}
	if address.Address != c.rawLocalUserMail {
		return &ValueError{Variable: localUserEmailEnv, Value: c.rawLocalUserMail, Err: ErrInvalidEmail}
	}

	if !currencyRegexp.MatchString(c.rawCurrency) {
		return &ValueError{Variable: defaultCurrencyEnv, Value: c.rawCurrency, Err: ErrInvalidCurrency}
	}

	c.healthPort = healthPort
	c.apiPort = apiPort
	c.webOrigin = c.rawWebOrigin
	c.postgres.Port = uint16(postgresPort)
	c.localUser.Email = c.rawLocalUserMail
	c.currency = c.rawCurrency

	return nil
}

func (c Config) HealthPort() int {
	return c.healthPort
}

func (c Config) APIPort() int {
	return c.apiPort
}

func (c Config) WebOrigin() string {
	return c.webOrigin
}

func (c Config) Postgres() Postgres {
	return c.postgres
}

func (c Config) LocalUser() LocalUser {
	return c.localUser
}

func (c Config) DefaultCurrency() string {
	return c.currency
}

func envOrDefault(variable, fallback string) string {
	value, ok := os.LookupEnv(variable)
	if !ok || value == "" {
		return fallback
	}

	return value
}

func parsePort(variable, raw string, invalid error) (int, error) {
	port, err := strconv.ParseInt(raw, portBase, portBitSize)
	if err != nil {
		return 0, &ValueError{Variable: variable, Value: raw, Err: errors.Join(invalid, err)}
	}
	if port < minPort || port > maxPort {
		return 0, &ValueError{Variable: variable, Value: raw, Err: errors.Join(invalid, ErrPortOutOfRange)}
	}

	return int(port), nil
}
