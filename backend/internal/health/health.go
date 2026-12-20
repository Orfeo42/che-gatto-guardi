package health

import (
	"context"
	"encoding/json"
	"log/slog"
	"net/http"
)

const (
	healthzPattern  = http.MethodGet + " /healthz"
	contentType     = "Content-Type"
	contentTypeJSON = "application/json"
	statusOK        = "ok"
)

type response struct {
	Status string `json:"status"`
}

func New() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc(healthzPattern, serveHealthz)

	return mux
}

func serveHealthz(w http.ResponseWriter, r *http.Request) {
	w.Header().Set(contentType, contentTypeJSON)
	w.WriteHeader(http.StatusOK)
	if err := json.NewEncoder(w).Encode(response{Status: statusOK}); err != nil {
		slog.ErrorContext(context.WithoutCancel(r.Context()), "write health response failed", slog.Any("error", err))
	}
}
