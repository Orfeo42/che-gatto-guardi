package problem

import (
	"context"
	"encoding/json"
	"log/slog"
	"net/http"
)

const (
	ContentType = "application/problem+json"
	aboutBlank  = "about:blank"
)

type body struct {
	Type   string `json:"type"`
	Title  string `json:"title"`
	Status int    `json:"status"`
}

func Write(w http.ResponseWriter, status int) {
	w.Header().Set("Content-Type", ContentType)
	w.WriteHeader(status)

	err := json.NewEncoder(w).Encode(body{Type: aboutBlank, Title: http.StatusText(status), Status: status})
	if err != nil {
		slog.ErrorContext(context.Background(), "write problem response", slog.Any("error", err))
	}
}
