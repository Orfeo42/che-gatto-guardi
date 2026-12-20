package storage_test

import (
	"io"
	"net/http"
	"strings"
	"testing"

	"github.com/google/uuid"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/storage"
)

const (
	keyPrefix   = "storage-test/"
	payload     = "photo bytes"
	contentType = "image/png"
	unusedPort  = 1
)

func newStore(t *testing.T) *storage.S3 {
	t.Helper()
	if testing.Short() {
		t.Skip("integration test needs S3")
	}
	cfg := config.Load()
	require.NoError(t, cfg.Validate())

	return storage.NewS3(cfg.S3())
}

func get(t *testing.T, url string) (int, string) {
	t.Helper()
	req, err := http.NewRequestWithContext(t.Context(), http.MethodGet, url, nil)
	require.NoError(t, err)
	resp, err := http.DefaultClient.Do(req)
	require.NoError(t, err)
	defer func() { assert.NoError(t, resp.Body.Close()) }()
	body, err := io.ReadAll(resp.Body)
	require.NoError(t, err)

	return resp.StatusCode, string(body)
}

func TestS3PutPresignDelete(t *testing.T) {
	store := newStore(t)
	key := keyPrefix + uuid.NewString()
	t.Cleanup(func() { _ = store.Delete(t.Context(), key) })

	require.NoError(t, store.Put(t.Context(), key, strings.NewReader(payload), int64(len(payload)), contentType))

	url, err := store.PresignGet(t.Context(), key)
	require.NoError(t, err)
	status, body := get(t, url)
	assert.Equal(t, http.StatusOK, status)
	assert.Equal(t, payload, body)

	require.NoError(t, store.Delete(t.Context(), key))
	status, _ = get(t, url)
	assert.Equal(t, http.StatusNotFound, status)
}

func TestS3UpstreamFailure(t *testing.T) {
	if testing.Short() {
		t.Skip("integration test needs a closed port")
	}
	store := storage.NewS3(config.S3{Host: "127.0.0.1", Port: unusedPort, Region: "garage", AccessKeyID: "id", SecretAccessKey: "secret", Bucket: "bucket"})

	err := store.Put(t.Context(), keyPrefix+"x", strings.NewReader(payload), int64(len(payload)), contentType)
	require.ErrorIs(t, err, apperr.ErrUpstream)
	require.Equal(t, apperr.ReasonStorageUnavailable, apperr.ReasonOf(err))

	err = store.Delete(t.Context(), keyPrefix+"x")
	require.ErrorIs(t, err, apperr.ErrUpstream)
	require.Equal(t, apperr.ReasonStorageUnavailable, apperr.ReasonOf(err))
}
