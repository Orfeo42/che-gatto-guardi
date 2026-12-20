package dbmock

import "github.com/jackc/pgx/v5"

//go:generate go tool moq -rm -out row_mock.go . Row:MockRow
//go:generate go tool moq -rm -out rows_mock.go . Rows:MockRows

type Row interface {
	pgx.Row
}

type Rows interface {
	pgx.Rows
}
