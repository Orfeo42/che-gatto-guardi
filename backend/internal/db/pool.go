package db

import (
	"context"
	"fmt"
	"net"
	"net/url"
	"strconv"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
)

const (
	postgresScheme = "postgres"
	sslModeKey     = "sslmode"
	sslModeDisable = "disable"
)

func ConnString(pg config.Postgres) string {
	connString := url.URL{
		Scheme:   postgresScheme,
		User:     url.UserPassword(pg.User, pg.Password),
		Host:     net.JoinHostPort(pg.Host, strconv.FormatUint(uint64(pg.Port), 10)),
		Path:     pg.Database,
		RawQuery: url.Values{sslModeKey: {sslModeDisable}}.Encode(),
	}

	return connString.String()
}

func NewPool(ctx context.Context, pg config.Postgres) (*pgxpool.Pool, error) {
	poolConfig, err := pgxpool.ParseConfig(ConnString(pg))
	if err != nil {
		return nil, fmt.Errorf("parse postgres connection config: %w", err)
	}

	pool, err := pgxpool.NewWithConfig(ctx, poolConfig)
	if err != nil {
		return nil, fmt.Errorf("create postgres pool: %w", err)
	}

	if err := pool.Ping(ctx); err != nil {
		pool.Close()

		return nil, fmt.Errorf("ping postgres: %w", err)
	}

	return pool, nil
}
