package problem_test

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/problem"
)

func assertProblem(t *testing.T, status int) {
	t.Helper()

	rec := httptest.NewRecorder()

	problem.Write(rec, status)

	assert.Equal(t, status, rec.Code)
	assert.Equal(t, problem.ContentType, rec.Header().Get("Content-Type"))
	var got map[string]any
	require.NoError(t, json.Unmarshal(rec.Body.Bytes(), &got))
	assert.Equal(t, map[string]any{
		"type":   "about:blank",
		"title":  http.StatusText(status),
		"status": float64(status),
	}, got)
}

func TestWrite(t *testing.T) {
	t.Run("bad request", func(t *testing.T) {
		assertProblem(t, http.StatusBadRequest)
	})

	t.Run("not found", func(t *testing.T) {
		assertProblem(t, http.StatusNotFound)
	})

	t.Run("internal server error", func(t *testing.T) {
		assertProblem(t, http.StatusInternalServerError)
	})
}

func TestWriteReason(t *testing.T) {
	t.Run("the code is written", func(t *testing.T) {
		rec := httptest.NewRecorder()

		problem.WriteReason(rec, http.StatusConflict, apperr.ReasonInvoiceNotDraft)

		assert.Equal(t, http.StatusConflict, rec.Code)
		assert.Equal(t, problem.ContentType, rec.Header().Get("Content-Type"))
		var got map[string]any
		require.NoError(t, json.Unmarshal(rec.Body.Bytes(), &got))
		assert.Equal(t, map[string]any{
			"type":   "about:blank",
			"title":  http.StatusText(http.StatusConflict),
			"status": float64(http.StatusConflict),
			"code":   "invoice_not_draft",
		}, got)
	})

	t.Run("write omits the code", func(t *testing.T) {
		rec := httptest.NewRecorder()

		problem.Write(rec, http.StatusUnauthorized)

		assert.NotContains(t, rec.Body.String(), "code")
	})
}
