package apperr

import (
	"errors"
	"log/slog"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
)

const (
	codeRestrictViolation   = "23001"
	codeForeignKeyViolation = "23503"
	codeUniqueViolation     = "23505"
	codeCheckViolation      = "23514"
)

var (
	ErrNotFound   = errors.New("not found")
	ErrConflict   = errors.New("conflict")
	ErrInvalid    = errors.New("invalid")
	ErrForeignKey = errors.New("foreign key violation")

	ErrTooLarge         = errors.New("payload too large")
	ErrUnsupportedMedia = errors.New("unsupported media type")
	ErrUpstream         = errors.New("upstream failure")
)

var sentinels = []error{ErrNotFound, ErrConflict, ErrInvalid, ErrForeignKey}

type LogContext interface {
	LogAttrs() []slog.Attr
}

func FromDB(err error) error {
	if err == nil {
		return nil
	}

	for _, sentinel := range sentinels {
		if errors.Is(err, sentinel) {
			return err
		}
	}

	if errors.Is(err, pgx.ErrNoRows) {
		return With(ReasonNotFound, errors.Join(ErrNotFound, err))
	}

	var pgErr *pgconn.PgError
	if errors.As(err, &pgErr) {
		switch pgErr.Code {
		case codeUniqueViolation:
			return With(ReasonAlreadyExists, errors.Join(ErrConflict, err))
		case codeForeignKeyViolation, codeRestrictViolation:
			return With(ReasonStillReferenced, errors.Join(ErrForeignKey, err))
		case codeCheckViolation:
			return With(ReasonInvalid, errors.Join(ErrInvalid, err))
		}
	}

	return err
}
