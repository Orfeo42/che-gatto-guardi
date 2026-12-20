package db

import "github.com/jackc/pgx/v5/pgtype"

func TextFromPtr(value *string) pgtype.Text {
	if value == nil {
		return pgtype.Text{}
	}

	return pgtype.Text{String: *value, Valid: true}
}

func PtrFromText(value pgtype.Text) *string {
	if !value.Valid {
		return nil
	}

	return &value.String
}
