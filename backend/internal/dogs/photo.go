package dogs

import (
	"bytes"
	"context"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"net/http"
	"path"

	"github.com/google/uuid"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/storage"
)

const (
	MaxPhotoBytes = 5 * 1024 * 1024

	photoField   = "photo"
	keyPrefix    = "dogs"
	contentJPEG  = "image/jpeg"
	contentPNG   = "image/png"
	contentWebP  = "image/webp"
	oneExtraByte = 1

	maxPhotoReadAttempts = 3

	photoCacheImmutable  = "private, max-age=31536000, immutable"
	photoCacheRevalidate = "no-cache"
)

var allowedPhotoTypes = map[string]struct{}{
	contentJPEG: {},
	contentPNG:  {},
	contentWebP: {},
}

type MissingPhotoObjectError struct {
	DogID uuid.UUID
	Key   string
	Cause error
}

func (e *MissingPhotoObjectError) Error() string {
	return "dog photo object is missing from storage: " + e.Cause.Error()
}

func (e *MissingPhotoObjectError) LogAttrs() []slog.Attr {
	return []slog.Attr{slog.String("dog_id", e.DogID.String()), slog.String("key", e.Key)}
}

func (h *Handlers) PutDogPhoto(ctx context.Context, request api.PutDogPhotoRequestObject) (api.PutDogPhotoResponseObject, error) {
	if _, err := h.queries.GetDog(ctx, request.DogId); err != nil {
		return nil, fmt.Errorf("get dog: %w", apperr.FromDB(err))
	}

	var data []byte
	var maxBytesErr *http.MaxBytesError
	for {
		part, err := request.Body.NextPart()
		if errors.Is(err, io.EOF) {
			return nil, fmt.Errorf("read photo: %w", apperr.With(apperr.ReasonInvalidUpload, apperr.ErrInvalid))
		}
		if errors.As(err, &maxBytesErr) {
			return nil, fmt.Errorf("read multipart: %w", apperr.With(apperr.ReasonPayloadTooLarge, errors.Join(apperr.ErrTooLarge, err)))
		}
		if err != nil {
			return nil, fmt.Errorf("read multipart: %w", apperr.With(apperr.ReasonInvalidUpload, errors.Join(apperr.ErrInvalid, err)))
		}
		if part.FormName() != photoField {
			continue
		}
		data, err = io.ReadAll(io.LimitReader(part, MaxPhotoBytes+oneExtraByte))
		if errors.As(err, &maxBytesErr) {
			return nil, fmt.Errorf("read photo: %w", apperr.With(apperr.ReasonPayloadTooLarge, errors.Join(apperr.ErrTooLarge, err)))
		}
		if err != nil {
			return nil, fmt.Errorf("read photo: %w", apperr.With(apperr.ReasonInvalidUpload, errors.Join(apperr.ErrInvalid, err)))
		}

		break
	}
	if len(data) > MaxPhotoBytes {
		return nil, fmt.Errorf("photo over size limit: %w", apperr.With(apperr.ReasonPayloadTooLarge, apperr.ErrTooLarge))
	}

	contentType := http.DetectContentType(data)
	if _, ok := allowedPhotoTypes[contentType]; !ok {
		return nil, fmt.Errorf("photo content type not allowed: %w", apperr.With(apperr.ReasonUnsupportedMediaType, apperr.ErrUnsupportedMedia))
	}

	key := path.Join(keyPrefix, request.DogId.String(), uuid.NewString())
	if err := h.store.Put(ctx, key, bytes.NewReader(data), int64(len(data)), contentType); err != nil {
		return nil, fmt.Errorf("store photo: %w", err)
	}

	previous, err := h.queries.SetDogPhotoKey(ctx, db.SetDogPhotoKeyParams{ID: request.DogId, PhotoKey: db.TextFromPtr(&key)})
	if err != nil {
		h.deleteObject(ctx, key, true)

		return nil, fmt.Errorf("set dog photo key: %w", apperr.FromDB(err))
	}
	h.deleteObject(ctx, previous.String, previous.Valid)

	row, err := h.queries.GetDog(ctx, request.DogId)
	if err != nil {
		return nil, fmt.Errorf("get dog: %w", apperr.FromDB(err))
	}
	return api.PutDogPhoto200JSONResponse(toDog(row)), nil
}

func (h *Handlers) GetDogPhoto(ctx context.Context, request api.GetDogPhotoRequestObject) (api.GetDogPhotoResponseObject, error) {
	row, err := h.queries.GetDog(ctx, request.DogId)
	if err != nil {
		return nil, fmt.Errorf("get dog: %w", apperr.FromDB(err))
	}
	if !row.PhotoKey.Valid {
		return nil, fmt.Errorf("dog has no photo: %w", apperr.With(apperr.ReasonNotFound, apperr.ErrNotFound))
	}

	key := row.PhotoKey.String
	var object storage.Object
	for attempt := 1; ; attempt++ {
		object, err = h.store.Get(ctx, key)
		if err == nil {
			break
		}
		if !errors.Is(err, apperr.ErrNotFound) {
			return nil, fmt.Errorf("get dog photo: %w", err)
		}
		current, currentErr := h.queries.GetDog(ctx, request.DogId)
		if currentErr != nil {
			return nil, fmt.Errorf("get dog: %w", apperr.FromDB(currentErr))
		}
		if !current.PhotoKey.Valid {
			return nil, fmt.Errorf("dog has no photo: %w", apperr.With(apperr.ReasonNotFound, apperr.ErrNotFound))
		}
		if current.PhotoKey.String == key {
			return nil, fmt.Errorf("get dog photo: %w", &MissingPhotoObjectError{DogID: request.DogId, Key: key, Cause: err})
		}
		if attempt == maxPhotoReadAttempts {
			return nil, fmt.Errorf("dog photo kept changing: %w", apperr.With(apperr.ReasonPhotoChanging, apperr.ErrConflict))
		}
		key = current.PhotoKey.String
	}
	cacheControl := photoCacheRevalidate
	if request.Params.V != nil && *request.Params.V == photoVersion(key) {
		cacheControl = photoCacheImmutable
	}

	return api.GetDogPhoto200ImageResponse{
		Body:          object.Body,
		Headers:       api.GetDogPhoto200ResponseHeaders{CacheControl: &cacheControl},
		ContentType:   object.ContentType,
		ContentLength: object.Size,
	}, nil
}

func photoVersion(key string) string {
	return path.Base(key)
}

func (h *Handlers) DeleteDogPhoto(ctx context.Context, request api.DeleteDogPhotoRequestObject) (api.DeleteDogPhotoResponseObject, error) {
	previous, err := h.queries.ClearDogPhotoKey(ctx, request.DogId)
	if err != nil {
		return nil, fmt.Errorf("clear dog photo key: %w", apperr.FromDB(err))
	}
	h.deleteObject(ctx, previous.String, previous.Valid)

	return api.DeleteDogPhoto204Response{}, nil
}
