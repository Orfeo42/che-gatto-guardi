package dogs_test

import (
	"bytes"
	"context"
	"errors"
	"image"
	"image/jpeg"
	"image/png"
	"io"
	"mime/multipart"
	"net/http"
	"testing"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/dogs"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/storage"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/storage/storagemock"
)

const (
	namePrefix     = "test-dog"
	dogName        = "Rex"
	otherName      = "Luna"
	breedValue     = "Beagle"
	notesValue     = "afraid of storms"
	pageLimit      = 100
	smallPage      = 1
	dogRows        = 3
	imageSide      = 4
	pricingValue   = "hourly"
	roleValue      = "sitter"
	emailValue     = "dogs@example.com"
	currencyEUR    = "EUR"
	firstStop      = 1
	photoField     = "photo"
	otherField     = "caption"
	storedPhotoKey = "dogs/test/stored"
	fileName       = "photo.png"
	textPayload    = "this is not an image"
	webpHeader     = "RIFF\x00\x00\x00\x00WEBPVP8 "
	oversize       = dogs.MaxPhotoBytes + 1

	smallBodyLimit = 16
)

var errStorageDown = errors.New("storage down")

type env struct {
	pool     *pgxpool.Pool
	store    *storage.S3
	handlers *dogs.Handlers
}

func newEnv(t *testing.T) env {
	t.Helper()
	if testing.Short() {
		t.Skip("integration test needs Postgres and S3")
	}
	cfg := config.Load()
	require.NoError(t, cfg.Validate())

	pool, err := pgxpool.New(t.Context(), "")
	require.NoError(t, err)
	t.Cleanup(pool.Close)
	store := storage.NewS3(cfg.S3())

	return env{pool: pool, store: store, handlers: dogs.NewHandlers(pool, store)}
}

func (e env) exec(t *testing.T, sql string, args pgx.NamedArgs) {
	t.Helper()
	_, err := e.pool.Exec(context.WithoutCancel(t.Context()), sql, args)
	require.NoError(t, err)
}

func (e env) createCustomer(t *testing.T) uuid.UUID {
	t.Helper()
	id := uuid.New()
	e.exec(t, "INSERT INTO customers (id, name) VALUES (@id, @name)", pgx.NamedArgs{"id": id, "name": namePrefix + "-" + id.String()})
	t.Cleanup(func() { e.exec(t, "DELETE FROM customers WHERE id = @id", pgx.NamedArgs{"id": id}) })

	return id
}

func (e env) photoKey(t *testing.T, dogID uuid.UUID) (string, bool) {
	t.Helper()
	var key *string
	err := e.pool.QueryRow(t.Context(), "SELECT photo_key FROM dogs WHERE id = @id", pgx.NamedArgs{"id": dogID}).Scan(&key)
	if err != nil {
		return "", false
	}
	if key == nil {
		return "", false
	}

	return *key, true
}

func (e env) createDog(t *testing.T, customerID uuid.UUID, name string) api.Dog {
	t.Helper()
	resp, err := e.handlers.CreateCustomerDog(t.Context(), api.CreateCustomerDogRequestObject{
		CustomerId: customerID,
		Body:       &api.CreateCustomerDogJSONRequestBody{Name: name},
	})
	require.NoError(t, err)
	created, ok := resp.(api.CreateCustomerDog201JSONResponse)
	require.True(t, ok)
	t.Cleanup(func() {
		if key, found := e.photoKey(t, created.Id); found {
			_ = e.store.Delete(context.WithoutCancel(t.Context()), key)
		}
		e.exec(t, "DELETE FROM dogs WHERE id = @id", pgx.NamedArgs{"id": created.Id})
	})

	return api.Dog(created)
}

func (e env) listDogs(t *testing.T, customerID uuid.UUID, limit, offset int) api.DogList {
	t.Helper()
	resp, err := e.handlers.ListCustomerDogs(t.Context(), api.ListCustomerDogsRequestObject{
		CustomerId: customerID,
		Params:     api.ListCustomerDogsParams{Limit: &limit, Offset: &offset},
	})
	require.NoError(t, err)
	list, ok := resp.(api.ListCustomerDogs200JSONResponse)
	require.True(t, ok)

	return api.DogList(list)
}

func (e env) putPhoto(t *testing.T, dogID uuid.UUID, data []byte) (api.Dog, error) {
	t.Helper()
	var buf bytes.Buffer
	writer := multipart.NewWriter(&buf)
	part, err := writer.CreateFormFile(photoField, fileName)
	require.NoError(t, err)
	_, err = part.Write(data)
	require.NoError(t, err)
	require.NoError(t, writer.Close())

	resp, err := e.handlers.PutDogPhoto(t.Context(), api.PutDogPhotoRequestObject{
		DogId: dogID,
		Body:  multipart.NewReader(&buf, writer.Boundary()),
	})
	if err != nil {
		return api.Dog{}, err
	}
	ok, isOK := resp.(api.PutDogPhoto200JSONResponse)
	require.True(t, isOK)

	return api.Dog(ok), nil
}

func fetch(t *testing.T, url string) (int, []byte) {
	t.Helper()
	req, err := http.NewRequestWithContext(t.Context(), http.MethodGet, url, nil)
	require.NoError(t, err)
	resp, err := http.DefaultClient.Do(req)
	require.NoError(t, err)
	defer func() { assert.NoError(t, resp.Body.Close()) }()
	body, err := io.ReadAll(resp.Body)
	require.NoError(t, err)

	return resp.StatusCode, body
}

func pngBytes(t *testing.T) []byte {
	t.Helper()
	var buf bytes.Buffer
	require.NoError(t, png.Encode(&buf, image.NewRGBA(image.Rect(0, 0, imageSide, imageSide))))

	return buf.Bytes()
}

func jpegBytes(t *testing.T) []byte {
	t.Helper()
	var buf bytes.Buffer
	require.NoError(t, jpeg.Encode(&buf, image.NewRGBA(image.Rect(0, 0, imageSide, imageSide)), nil))

	return buf.Bytes()
}

func TestDogCRUD(t *testing.T) {
	e := newEnv(t)
	customerID := e.createCustomer(t)

	created := e.createDog(t, customerID, dogName)
	assert.Equal(t, customerID, created.CustomerId)
	assert.Equal(t, dogName, created.Name)
	assert.Nil(t, created.Breed)
	assert.Nil(t, created.PhotoUrl)

	breed, notes := breedValue, notesValue
	updatedResp, err := e.handlers.UpdateDog(t.Context(), api.UpdateDogRequestObject{
		DogId: created.Id,
		Body:  &api.UpdateDogJSONRequestBody{Name: otherName, Breed: &breed, Notes: &notes},
	})
	require.NoError(t, err)
	updated, ok := updatedResp.(api.UpdateDog200JSONResponse)
	require.True(t, ok)
	assert.Equal(t, otherName, updated.Name)
	assert.Equal(t, &breed, updated.Breed)
	assert.Equal(t, &notes, updated.Notes)

	gotResp, err := e.handlers.GetDog(t.Context(), api.GetDogRequestObject{DogId: created.Id})
	require.NoError(t, err)
	assert.Equal(t, api.GetDog200JSONResponse(updated), gotResp)

	_, err = e.handlers.DeleteDog(t.Context(), api.DeleteDogRequestObject{DogId: created.Id})
	require.NoError(t, err)
	_, err = e.handlers.GetDog(t.Context(), api.GetDogRequestObject{DogId: created.Id})
	require.ErrorIs(t, err, apperr.ErrNotFound)
	require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
}

func TestDogNotFound(t *testing.T) {
	e := newEnv(t)
	missing := uuid.New()

	_, err := e.handlers.GetDog(t.Context(), api.GetDogRequestObject{DogId: missing})
	require.ErrorIs(t, err, apperr.ErrNotFound)
	require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))

	_, err = e.handlers.UpdateDog(t.Context(), api.UpdateDogRequestObject{DogId: missing, Body: &api.UpdateDogJSONRequestBody{Name: dogName}})
	require.ErrorIs(t, err, apperr.ErrNotFound)
	require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))

	_, err = e.handlers.DeleteDog(t.Context(), api.DeleteDogRequestObject{DogId: missing})
	require.ErrorIs(t, err, apperr.ErrNotFound)
	require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))

	_, err = e.handlers.DeleteDogPhoto(t.Context(), api.DeleteDogPhotoRequestObject{DogId: missing})
	require.ErrorIs(t, err, apperr.ErrNotFound)
	require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))

	_, err = e.putPhoto(t, missing, pngBytes(t))
	require.ErrorIs(t, err, apperr.ErrNotFound)
	require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))

	_, err = e.handlers.CreateCustomerDog(t.Context(), api.CreateCustomerDogRequestObject{CustomerId: missing, Body: &api.CreateCustomerDogJSONRequestBody{Name: dogName}})
	require.ErrorIs(t, err, apperr.ErrNotFound)
	require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))

	limit, offset := pageLimit, 0
	_, err = e.handlers.ListCustomerDogs(t.Context(), api.ListCustomerDogsRequestObject{
		CustomerId: missing,
		Params:     api.ListCustomerDogsParams{Limit: &limit, Offset: &offset},
	})
	require.ErrorIs(t, err, apperr.ErrNotFound)
	require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
}

func TestListCustomerDogs(t *testing.T) {
	e := newEnv(t)
	customerID := e.createCustomer(t)
	otherCustomerID := e.createCustomer(t)
	e.createDog(t, otherCustomerID, "Zed")
	e.createDog(t, customerID, "Charlie")
	e.createDog(t, customerID, "Alfie")
	withPhoto := e.createDog(t, customerID, "Bruno")
	_, err := e.putPhoto(t, withPhoto.Id, pngBytes(t))
	require.NoError(t, err)

	list := e.listDogs(t, customerID, pageLimit, 0)
	require.Len(t, list.Items, dogRows)
	assert.Equal(t, dogRows, list.Total)
	assert.Equal(t, []string{"Alfie", "Bruno", "Charlie"}, []string{list.Items[0].Name, list.Items[1].Name, list.Items[2].Name})
	assert.Nil(t, list.Items[0].PhotoUrl)
	require.NotNil(t, list.Items[1].PhotoUrl)
	status, _ := fetch(t, *list.Items[1].PhotoUrl)
	assert.Equal(t, http.StatusOK, status)

	paged := e.listDogs(t, customerID, smallPage, smallPage)
	require.Len(t, paged.Items, smallPage)
	assert.Equal(t, "Bruno", paged.Items[0].Name)
	assert.Equal(t, dogRows, paged.Total)
}

func TestDeleteDogReferencedByAppointment(t *testing.T) {
	e := newEnv(t)
	customerID := e.createCustomer(t)
	dog := e.createDog(t, customerID, dogName)
	serviceID, userID, appointmentID, addressID := uuid.New(), uuid.New(), uuid.New(), uuid.New()

	e.exec(t, "INSERT INTO customer_addresses (id, customer_id, label, street, city, zip, is_default) VALUES (@id, @customer_id, @label, @street, @city, @zip, true)",
		pgx.NamedArgs{"id": addressID, "customer_id": customerID, "label": "Home", "street": "Via Roma 1", "city": "Milano", "zip": "20100"})
	e.exec(t, "INSERT INTO services (id, name, pricing) VALUES (@id, @name, @pricing)",
		pgx.NamedArgs{"id": serviceID, "name": "service-" + serviceID.String(), "pricing": pricingValue})
	t.Cleanup(func() { e.exec(t, "DELETE FROM services WHERE id = @id", pgx.NamedArgs{"id": serviceID}) })
	e.exec(t, "INSERT INTO users (id, oidc_subject, name, email, role) VALUES (@id, @subject, @name, @email, @role)",
		pgx.NamedArgs{"id": userID, "subject": "subject-" + userID.String(), "name": namePrefix, "email": emailValue, "role": roleValue})
	t.Cleanup(func() { e.exec(t, "DELETE FROM users WHERE id = @id", pgx.NamedArgs{"id": userID}) })
	e.exec(t, "INSERT INTO appointments (id, start_at, end_at, service_id, user_id) VALUES (@id, now(), now() + interval '1 hour', @service_id, @user_id)",
		pgx.NamedArgs{"id": appointmentID, "service_id": serviceID, "user_id": userID})
	t.Cleanup(func() { e.exec(t, "DELETE FROM appointments WHERE id = @id", pgx.NamedArgs{"id": appointmentID}) })
	e.exec(t, "INSERT INTO appointment_dogs (appointment_id, customer_id, dog_id, address_id, stop_order, currency) VALUES (@appointment_id, @customer_id, @dog_id, @address_id, @stop_order, @currency)",
		pgx.NamedArgs{"appointment_id": appointmentID, "customer_id": customerID, "dog_id": dog.Id, "address_id": addressID, "stop_order": firstStop, "currency": currencyEUR})

	_, err := e.handlers.DeleteDog(t.Context(), api.DeleteDogRequestObject{DogId: dog.Id})

	require.ErrorIs(t, err, apperr.ErrForeignKey)
	require.Equal(t, apperr.ReasonStillReferenced, apperr.ReasonOf(err))
	_, err = e.handlers.GetDog(t.Context(), api.GetDogRequestObject{DogId: dog.Id})
	require.NoError(t, err)
}

func TestDogPhoto(t *testing.T) {
	e := newEnv(t)
	customerID := e.createCustomer(t)

	t.Run("upload, replace and delete", func(t *testing.T) {
		dog := e.createDog(t, customerID, dogName)
		original := pngBytes(t)

		uploaded, err := e.putPhoto(t, dog.Id, original)
		require.NoError(t, err)
		require.NotNil(t, uploaded.PhotoUrl)
		status, body := fetch(t, *uploaded.PhotoUrl)
		assert.Equal(t, http.StatusOK, status)
		assert.Equal(t, original, body)
		firstKey, found := e.photoKey(t, dog.Id)
		require.True(t, found)
		firstURL, err := e.store.PresignGet(t.Context(), firstKey)
		require.NoError(t, err)

		replacement := jpegBytes(t)
		replaced, err := e.putPhoto(t, dog.Id, replacement)
		require.NoError(t, err)
		require.NotNil(t, replaced.PhotoUrl)
		status, body = fetch(t, *replaced.PhotoUrl)
		assert.Equal(t, http.StatusOK, status)
		assert.Equal(t, replacement, body)
		status, _ = fetch(t, firstURL)
		assert.Equal(t, http.StatusNotFound, status)
		secondKey, found := e.photoKey(t, dog.Id)
		require.True(t, found)
		assert.NotEqual(t, firstKey, secondKey)

		_, err = e.handlers.DeleteDogPhoto(t.Context(), api.DeleteDogPhotoRequestObject{DogId: dog.Id})
		require.NoError(t, err)
		status, _ = fetch(t, *replaced.PhotoUrl)
		assert.Equal(t, http.StatusNotFound, status)
		_, found = e.photoKey(t, dog.Id)
		assert.False(t, found)
		gotResp, err := e.handlers.GetDog(t.Context(), api.GetDogRequestObject{DogId: dog.Id})
		require.NoError(t, err)
		got, ok := gotResp.(api.GetDog200JSONResponse)
		require.True(t, ok)
		assert.Nil(t, got.PhotoUrl)
	})

	t.Run("webp is accepted", func(t *testing.T) {
		dog := e.createDog(t, customerID, dogName)

		uploaded, err := e.putPhoto(t, dog.Id, []byte(webpHeader))

		require.NoError(t, err)
		assert.NotNil(t, uploaded.PhotoUrl)
	})

	t.Run("delete dog removes the object", func(t *testing.T) {
		dog := e.createDog(t, customerID, dogName)
		uploaded, err := e.putPhoto(t, dog.Id, pngBytes(t))
		require.NoError(t, err)
		require.NotNil(t, uploaded.PhotoUrl)

		_, err = e.handlers.DeleteDog(t.Context(), api.DeleteDogRequestObject{DogId: dog.Id})

		require.NoError(t, err)
		status, _ := fetch(t, *uploaded.PhotoUrl)
		assert.Equal(t, http.StatusNotFound, status)
	})

	t.Run("over the size limit is rejected", func(t *testing.T) {
		dog := e.createDog(t, customerID, dogName)
		data := append(pngBytes(t), make([]byte, oversize)...)

		_, err := e.putPhoto(t, dog.Id, data)

		require.ErrorIs(t, err, apperr.ErrTooLarge)
		require.Equal(t, apperr.ReasonPayloadTooLarge, apperr.ReasonOf(err))
		_, found := e.photoKey(t, dog.Id)
		assert.False(t, found)
	})

	t.Run("unknown dog is rejected before any upload", func(t *testing.T) {
		counting := &storagemock.MockStorage{PutFunc: e.store.Put}
		unknown := env{pool: e.pool, store: e.store, handlers: dogs.NewHandlers(e.pool, counting)}

		_, err := unknown.putPhoto(t, uuid.New(), pngBytes(t))

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
		assert.Empty(t, counting.PutCalls())
	})

	t.Run("body read over the request limit is too large", func(t *testing.T) {
		dog := e.createDog(t, customerID, dogName)
		var buf bytes.Buffer
		writer := multipart.NewWriter(&buf)
		part, err := writer.CreateFormFile(photoField, fileName)
		require.NoError(t, err)
		_, err = part.Write(pngBytes(t))
		require.NoError(t, err)
		require.NoError(t, writer.Close())
		limited := http.MaxBytesReader(nil, io.NopCloser(&buf), smallBodyLimit)

		_, err = e.handlers.PutDogPhoto(t.Context(), api.PutDogPhotoRequestObject{
			DogId: dog.Id,
			Body:  multipart.NewReader(limited, writer.Boundary()),
		})

		require.ErrorIs(t, err, apperr.ErrTooLarge)
		require.Equal(t, apperr.ReasonPayloadTooLarge, apperr.ReasonOf(err))
		_, found := e.photoKey(t, dog.Id)
		assert.False(t, found)
	})

	t.Run("not an image is rejected", func(t *testing.T) {
		dog := e.createDog(t, customerID, dogName)

		_, err := e.putPhoto(t, dog.Id, []byte(textPayload))

		require.ErrorIs(t, err, apperr.ErrUnsupportedMedia)
		require.Equal(t, apperr.ReasonUnsupportedMediaType, apperr.ReasonOf(err))
		_, found := e.photoKey(t, dog.Id)
		assert.False(t, found)
	})
}

func (e env) withUnavailableStorage() env {
	failure := apperr.With(apperr.ReasonStorageUnavailable, errors.Join(apperr.ErrUpstream, errStorageDown))
	store := &storagemock.MockStorage{
		PutFunc: func(context.Context, string, io.Reader, int64, string) error { return failure },
		PresignGetFunc: func(context.Context, string) (string, error) {
			return "", failure
		},
	}

	return env{pool: e.pool, store: e.store, handlers: dogs.NewHandlers(e.pool, store)}
}

func (e env) createDogWithPhotoKey(t *testing.T, customerID uuid.UUID) api.Dog {
	t.Helper()
	dog := e.createDog(t, customerID, dogName)
	e.exec(t, "UPDATE dogs SET photo_key = @key WHERE id = @id", pgx.NamedArgs{"key": storedPhotoKey, "id": dog.Id})

	return dog
}

func TestStorageUnavailable(t *testing.T) {
	e := newEnv(t)
	customerID := e.createCustomer(t)
	unavailable := e.withUnavailableStorage()

	t.Run("listing the dogs of a customer with a photo", func(t *testing.T) {
		e.createDogWithPhotoKey(t, customerID)
		limit, offset := pageLimit, 0

		_, err := unavailable.handlers.ListCustomerDogs(t.Context(), api.ListCustomerDogsRequestObject{
			CustomerId: customerID,
			Params:     api.ListCustomerDogsParams{Limit: &limit, Offset: &offset},
		})

		require.ErrorIs(t, err, apperr.ErrUpstream)
		require.Equal(t, apperr.ReasonStorageUnavailable, apperr.ReasonOf(err))
	})

	t.Run("getting a dog with a photo", func(t *testing.T) {
		dog := e.createDogWithPhotoKey(t, customerID)

		_, err := unavailable.handlers.GetDog(t.Context(), api.GetDogRequestObject{DogId: dog.Id})

		require.ErrorIs(t, err, apperr.ErrUpstream)
		require.Equal(t, apperr.ReasonStorageUnavailable, apperr.ReasonOf(err))
	})

	t.Run("updating a dog with a photo", func(t *testing.T) {
		dog := e.createDogWithPhotoKey(t, customerID)

		_, err := unavailable.handlers.UpdateDog(t.Context(), api.UpdateDogRequestObject{DogId: dog.Id, Body: &api.UpdateDogJSONRequestBody{Name: otherName}})

		require.ErrorIs(t, err, apperr.ErrUpstream)
		require.Equal(t, apperr.ReasonStorageUnavailable, apperr.ReasonOf(err))
	})

	t.Run("uploading a photo", func(t *testing.T) {
		dog := e.createDog(t, customerID, dogName)

		_, err := unavailable.putPhoto(t, dog.Id, pngBytes(t))

		require.ErrorIs(t, err, apperr.ErrUpstream)
		require.Equal(t, apperr.ReasonStorageUnavailable, apperr.ReasonOf(err))
		_, found := e.photoKey(t, dog.Id)
		assert.False(t, found)
	})
}

func TestDogPhotoWithoutPhotoPart(t *testing.T) {
	e := newEnv(t)
	dog := e.createDog(t, e.createCustomer(t), dogName)
	var buf bytes.Buffer
	writer := multipart.NewWriter(&buf)
	require.NoError(t, writer.WriteField(otherField, textPayload))
	require.NoError(t, writer.Close())

	_, err := e.handlers.PutDogPhoto(t.Context(), api.PutDogPhotoRequestObject{
		DogId: dog.Id,
		Body:  multipart.NewReader(&buf, writer.Boundary()),
	})

	require.ErrorIs(t, err, apperr.ErrInvalid)
	require.Equal(t, apperr.ReasonInvalidUpload, apperr.ReasonOf(err))
}
