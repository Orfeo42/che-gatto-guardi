package problem

import (
	"context"
	"encoding/json"
	"log/slog"
	"net/http"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
)

const (
	ContentType = "application/problem+json"
	aboutBlank  = "about:blank"
)

type body struct {
	Type   string `json:"type"`
	Title  string `json:"title"`
	Status int    `json:"status"`
	Code   string `json:"code,omitempty"`
}

func Write(w http.ResponseWriter, status int) {
	WriteReason(w, status, "")
}

func WriteReason(w http.ResponseWriter, status int, reason apperr.Reason) {
	w.Header().Set("Content-Type", ContentType)
	w.WriteHeader(status)

	err := json.NewEncoder(w).Encode(body{Type: aboutBlank, Title: http.StatusText(status), Status: status, Code: string(reason)})
	if err != nil {
		slog.ErrorContext(context.Background(), "write problem response", slog.Any("error", err))
	}
}
