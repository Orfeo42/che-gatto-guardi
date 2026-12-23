package storage_test

import (
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"strconv"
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
	portBase    = 10
	portBits    = 16
	testBucket  = "bucket"
	missingKey  = "missing"
	deniedKey   = "denied"

	noSuchKeyBody    = "<Error><Code>NoSuchKey</Code></Error>"
	accessDeniedBody = "<Error><Code>AccessDenied</Code></Error>"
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

func TestS3PutGetDelete(t *testing.T) {
	store := newStore(t)
	key := keyPrefix + uuid.NewString()
	t.Cleanup(func() { _ = store.Delete(t.Context(), key) })

	require.NoError(t, store.Put(t.Context(), key, strings.NewReader(payload), int64(len(payload)), contentType))

	object, err := store.Get(t.Context(), key)
	require.NoError(t, err)
	body, err := io.ReadAll(object.Body)
	require.NoError(t, err)
	require.NoError(t, object.Body.Close())
	assert.Equal(t, payload, string(body))
	assert.Equal(t, contentType, object.ContentType)
	assert.Equal(t, int64(len(payload)), object.Size)

	require.NoError(t, store.Delete(t.Context(), key))
	_, err = store.Get(t.Context(), key)
	require.ErrorIs(t, err, apperr.ErrNotFound)
	require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
}

func newFakeStore(t *testing.T) *storage.S3 {
	t.Helper()
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.Path {
		case "/" + testBucket + "/" + missingKey:
			w.WriteHeader(http.StatusNotFound)
			_, err := io.WriteString(w, noSuchKeyBody)
			assert.NoError(t, err)
		case "/" + testBucket + "/" + deniedKey:
			w.WriteHeader(http.StatusForbidden)
			_, err := io.WriteString(w, accessDeniedBody)
			assert.NoError(t, err)
		default:
			w.Header().Set("Content-Type", contentType)
			_, err := io.WriteString(w, payload)
			assert.NoError(t, err)
		}
	}))
	t.Cleanup(server.Close)
	host, portText, err := net.SplitHostPort(server.Listener.Addr().String())
	require.NoError(t, err)
	port, err := strconv.ParseUint(portText, portBase, portBits)
	require.NoError(t, err)

	return storage.NewS3(config.S3{Host: host, Port: uint16(port), Region: "garage", AccessKeyID: "id", SecretAccessKey: "secret", Bucket: testBucket})
}

func TestS3Get(t *testing.T) {
	store := newFakeStore(t)

	t.Run("returns the body, type and size", func(t *testing.T) {
		object, err := store.Get(t.Context(), keyPrefix+"x")

		require.NoError(t, err)
		body, err := io.ReadAll(object.Body)
		require.NoError(t, err)
		require.NoError(t, object.Body.Close())
		assert.Equal(t, payload, string(body))
		assert.Equal(t, contentType, object.ContentType)
		assert.Equal(t, int64(len(payload)), object.Size)
	})

	t.Run("no such key is not found", func(t *testing.T) {
		_, err := store.Get(t.Context(), missingKey)

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})

	t.Run("another failure is unavailable storage", func(t *testing.T) {
		_, err := store.Get(t.Context(), deniedKey)

		require.ErrorIs(t, err, apperr.ErrUpstream)
		require.Equal(t, apperr.ReasonStorageUnavailable, apperr.ReasonOf(err))
	})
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

	_, err = store.Get(t.Context(), keyPrefix+"x")
	require.ErrorIs(t, err, apperr.ErrUpstream)
	require.Equal(t, apperr.ReasonStorageUnavailable, apperr.ReasonOf(err))
}
