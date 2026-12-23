package config

import (
	"errors"
	"net/mail"
	"net/url"
	"os"
	"regexp"
	"strconv"
	"time"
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
	s3HostEnv           = "S3_HOST"
	s3PortEnv           = "S3_PORT"
	s3RegionEnv         = "S3_REGION"
	s3AccessKeyIDEnv    = "S3_ACCESS_KEY_ID"
	s3SecretAccessEnv   = "S3_SECRET_ACCESS_KEY"
	s3BucketEnv         = "S3_BUCKET"
	localUserNameEnv    = "LOCAL_USER_NAME"
	localUserEmailEnv   = "LOCAL_USER_EMAIL"
	defaultCurrencyEnv  = "DEFAULT_CURRENCY"
	overdueIntervalEnv  = "OVERDUE_CHECK_INTERVAL"
	reminderDelayEnv    = "OVERDUE_REMINDER_DELAY"
	timezoneEnv         = "APP_TIMEZONE"

	defaultHealthPort      = "8081"
	defaultAPIPort         = "8080"
	defaultWebOrigin       = "http://localhost:8090"
	defaultCurrency        = "EUR"
	defaultOverdueInterval = "1m"
	defaultReminderDelay   = "2h"
	defaultTimezone        = "Europe/Rome"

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
	ErrInvalidInterval   = errors.New("invalid interval")
	ErrInvalidTimezone   = errors.New("invalid timezone")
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

type S3 struct {
	Host            string
	Port            uint16
	Region          string
	AccessKeyID     string
	SecretAccessKey string
	Bucket          string
}

type LocalUser struct {
	Name  string
	Email string
}

type Config struct {
	rawHealthPort      string
	rawAPIPort         string
	rawWebOrigin       string
	rawPostgresPort    string
	rawS3Port          string
	rawLocalUserMail   string
	rawCurrency        string
	rawOverdueInterval string
	rawReminderDelay   string
	rawTimezone        string
	rawFirebase        rawFirebase

	healthPort      int
	apiPort         int
	webOrigin       string
	postgres        Postgres
	s3              S3
	localUser       LocalUser
	currency        string
	overdueInterval time.Duration
	reminderDelay   time.Duration
	timezone        *time.Location
	firebase        *Firebase
}

func Load() Config {
	return Config{
		rawHealthPort:      envOrDefault(healthPortEnv, defaultHealthPort),
		rawAPIPort:         envOrDefault(apiPortEnv, defaultAPIPort),
		rawWebOrigin:       envOrDefault(webOriginEnv, defaultWebOrigin),
		rawPostgresPort:    os.Getenv(postgresPortEnv),
		rawS3Port:          os.Getenv(s3PortEnv),
		rawLocalUserMail:   os.Getenv(localUserEmailEnv),
		rawCurrency:        envOrDefault(defaultCurrencyEnv, defaultCurrency),
		rawOverdueInterval: envOrDefault(overdueIntervalEnv, defaultOverdueInterval),
		rawReminderDelay:   envOrDefault(reminderDelayEnv, defaultReminderDelay),
		rawTimezone:        envOrDefault(timezoneEnv, defaultTimezone),
		rawFirebase:        loadFirebase(),
		postgres: Postgres{
			Host:     os.Getenv(postgresHostEnv),
			User:     os.Getenv(postgresUserEnv),
			Password: os.Getenv(postgresPasswordEnv),
			Database: os.Getenv(postgresDBEnv),
		},
		s3: S3{
			Host:            os.Getenv(s3HostEnv),
			Region:          os.Getenv(s3RegionEnv),
			AccessKeyID:     os.Getenv(s3AccessKeyIDEnv),
			SecretAccessKey: os.Getenv(s3SecretAccessEnv),
			Bucket:          os.Getenv(s3BucketEnv),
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

	if err = c.validatePostgres(); err != nil {
		return err
	}
	if err = c.validateS3(); err != nil {
		return err
	}
	if err = c.validateData(); err != nil {
		return err
	}

	overdueInterval, err := parseInterval(overdueIntervalEnv, c.rawOverdueInterval)
	if err != nil {
		return err
	}
	reminderDelay, err := parseInterval(reminderDelayEnv, c.rawReminderDelay)
	if err != nil {
		return err
	}
	if err = c.validateFirebase(); err != nil {
		return err
	}

	c.healthPort = healthPort
	c.apiPort = apiPort
	c.webOrigin = c.rawWebOrigin
	c.overdueInterval = overdueInterval
	c.reminderDelay = reminderDelay

	return nil
}

func (c *Config) ValidateMigrate() error {
	return c.validatePostgres()
}

func (c *Config) ValidateSeed() error {
	if err := c.validatePostgres(); err != nil {
		return err
	}

	return c.validateData()
}

func (c *Config) validatePostgres() error {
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

	c.postgres.Port = uint16(postgresPort)

	return nil
}

func (c *Config) validateData() error {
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

	timezone, err := time.LoadLocation(c.rawTimezone)
	if err != nil {
		return &ValueError{Variable: timezoneEnv, Value: c.rawTimezone, Err: errors.Join(ErrInvalidTimezone, err)}
	}

	c.localUser.Email = c.rawLocalUserMail
	c.currency = c.rawCurrency
	c.timezone = timezone

	return nil
}

func (c *Config) validateS3() error {
	if c.s3.Host == "" {
		return &ValueError{Variable: s3HostEnv, Err: ErrMissingValue}
	}
	if c.rawS3Port == "" {
		return &ValueError{Variable: s3PortEnv, Err: ErrMissingValue}
	}
	port, err := parsePort(s3PortEnv, c.rawS3Port, ErrInvalidPort)
	if err != nil {
		return err
	}
	if c.s3.Region == "" {
		return &ValueError{Variable: s3RegionEnv, Err: ErrMissingValue}
	}
	if c.s3.AccessKeyID == "" {
		return &ValueError{Variable: s3AccessKeyIDEnv, Err: ErrMissingValue}
	}
	if c.s3.SecretAccessKey == "" {
		return &ValueError{Variable: s3SecretAccessEnv, Err: ErrMissingValue}
	}
	if c.s3.Bucket == "" {
		return &ValueError{Variable: s3BucketEnv, Err: ErrMissingValue}
	}

	c.s3.Port = uint16(port)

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

func (c Config) S3() S3 {
	return c.s3
}

func (c Config) LocalUser() LocalUser {
	return c.localUser
}

func (c Config) DefaultCurrency() string {
	return c.currency
}

func (c Config) OverdueCheckInterval() time.Duration {
	return c.overdueInterval
}

func (c Config) OverdueReminderDelay() time.Duration {
	return c.reminderDelay
}

func (c Config) TimeZone() *time.Location {
	return c.timezone
}

func envOrDefault(variable, fallback string) string {
	value, ok := os.LookupEnv(variable)
	if !ok || value == "" {
		return fallback
	}

	return value
}

func parseInterval(variable, raw string) (time.Duration, error) {
	interval, err := time.ParseDuration(raw)
	if err != nil {
		return 0, &ValueError{Variable: variable, Value: raw, Err: errors.Join(ErrInvalidInterval, err)}
	}
	if interval <= 0 {
		return 0, &ValueError{Variable: variable, Value: raw, Err: ErrInvalidInterval}
	}

	return interval, nil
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
