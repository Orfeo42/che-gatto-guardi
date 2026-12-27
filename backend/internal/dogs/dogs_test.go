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
	"net/http/httptest"
	"path"
	"slices"
	"strings"
	"testing"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgtype"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config/configtest"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/dogs"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/storage"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/storage/storagemock"
)

const (
	serviceDefaultPrice = 500
	serviceCurrency     = "EUR"
	servicePriceSource  = "default"
	serviceStepMinutes  = 15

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

	storedBytes    = "stored photo bytes"
	contentPNG     = "image/png"
	contentJPEG    = "image/jpeg"
	storedVersion  = "stored"
	staleVersion   = "replaced"
	newPhotoKey    = "dogs/test/newer"
	newVersion     = "newer"
	thirdPhotoKey  = "dogs/test/newest"
	thirdVersion   = "newest"
	changingPrefix = "dogs/test/"

	photoReadAttempts = 3
	immutableCache    = "private, max-age=31536000, immutable"
	revalidate        = "no-cache"
	photoPathStart    = "/api/v1/dogs/"
	photoPathEnd      = "/photo?v="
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
	configtest.ClearFirebaseEnv(t)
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
	return e.createNamedCustomer(t, namePrefix+"-"+uuid.NewString())
}

func (e env) createNamedCustomer(t *testing.T, name string) uuid.UUID {
	t.Helper()
	id := uuid.New()
	e.exec(t, "INSERT INTO customers (id, name) VALUES (@id, @name)", pgx.NamedArgs{"id": id, "name": name})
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

func (e env) searchDogs(t *testing.T, q *string, limit, offset int) api.DogSearchList {
	t.Helper()
	resp, err := e.handlers.ListDogs(t.Context(), api.ListDogsRequestObject{
		Params: api.ListDogsParams{Q: q, Limit: &limit, Offset: &offset},
	})
	require.NoError(t, err)
	list, ok := resp.(api.ListDogs200JSONResponse)
	require.True(t, ok)

	return api.DogSearchList(list)
}

func dogIDs(list api.DogSearchList) []uuid.UUID {
	ids := make([]uuid.UUID, 0, len(list.Items))
	for _, item := range list.Items {
		ids = append(ids, item.Dog.Id)
	}

	return ids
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

func (e env) getPhoto(t *testing.T, dogID uuid.UUID) (*httptest.ResponseRecorder, error) {
	t.Helper()
	resp, err := e.handlers.GetDogPhoto(t.Context(), api.GetDogPhotoRequestObject{DogId: dogID})
	if err != nil {
		return nil, err
	}
	rec := httptest.NewRecorder()
	require.NoError(t, resp.VisitGetDogPhotoResponse(rec))

	return rec, nil
}

func (e env) photoURL(t *testing.T, dogID uuid.UUID) string {
	t.Helper()
	key, found := e.photoKey(t, dogID)
	require.True(t, found)

	return photoPathStart + dogID.String() + photoPathEnd + path.Base(key)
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

func (e env) createDogWithPhotoKey(t *testing.T, customerID uuid.UUID) api.Dog {
	t.Helper()
	dog := e.createDog(t, customerID, dogName)
	e.exec(t, "UPDATE dogs SET photo_key = @key WHERE id = @id", pgx.NamedArgs{"key": storedPhotoKey, "id": dog.Id})

	return dog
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

	t.Run("photo_url is a relative path versioned by the stored object", func(t *testing.T) {
		dog := e.createDogWithPhotoKey(t, customerID)

		resp, err := e.handlers.GetDog(t.Context(), api.GetDogRequestObject{DogId: dog.Id})

		require.NoError(t, err)
		got, ok := resp.(api.GetDog200JSONResponse)
		require.True(t, ok)
		require.NotNil(t, got.PhotoUrl)
		assert.Equal(t, photoPathStart+dog.Id.String()+photoPathEnd+storedVersion, *got.PhotoUrl)
	})

	t.Run("photo_url is absent without a photo", func(t *testing.T) {
		dog := e.createDog(t, customerID, dogName)

		resp, err := e.handlers.GetDog(t.Context(), api.GetDogRequestObject{DogId: dog.Id})

		require.NoError(t, err)
		got, ok := resp.(api.GetDog200JSONResponse)
		require.True(t, ok)
		assert.Nil(t, got.PhotoUrl)
	})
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
	assert.Equal(t, e.photoURL(t, withPhoto.Id), *list.Items[1].PhotoUrl)

	paged := e.listDogs(t, customerID, smallPage, smallPage)
	require.Len(t, paged.Items, smallPage)
	assert.Equal(t, "Bruno", paged.Items[0].Name)
	assert.Equal(t, dogRows, paged.Total)
}

func TestListDogsOfAllCustomers(t *testing.T) {
	e := newEnv(t)
	token := uuid.NewString()
	firstName, secondName := token+" Bianchi", token+" Ferrari"
	firstID := e.createNamedCustomer(t, firstName)
	secondID := e.createNamedCustomer(t, secondName)
	second := e.createDog(t, secondID, token+" Luna")
	first := e.createDog(t, firstID, token+" Luna")
	accented := e.createDog(t, secondID, token+" Lulù")

	t.Run("same dog name lists both, told apart by customer, ordered by dog then customer", func(t *testing.T) {
		query := token + " Luna"
		list := e.searchDogs(t, &query, pageLimit, 0)

		assert.Equal(t, 2, list.Total)
		assert.Equal(t, []api.DogSearchResult{
			{Dog: first, CustomerName: firstName},
			{Dog: second, CustomerName: secondName},
		}, list.Items)
	})

	t.Run("the customer name finds the customer's dogs", func(t *testing.T) {
		query := strings.ToUpper(secondName)
		list := e.searchDogs(t, &query, pageLimit, 0)

		assert.Equal(t, 2, list.Total)
		assert.Equal(t, []uuid.UUID{accented.Id, second.Id}, dogIDs(list))
	})

	t.Run("case is ignored and accents are not, as for customers", func(t *testing.T) {
		upper, unaccented := strings.ToUpper(token+" Lulù"), token+" Lulu"

		assert.Equal(t, []uuid.UUID{accented.Id}, dogIDs(e.searchDogs(t, &upper, pageLimit, 0)))
		assert.Empty(t, e.searchDogs(t, &unaccented, pageLimit, 0).Items)
	})

	t.Run("paging walks every dog once and keeps the total", func(t *testing.T) {
		var walked []uuid.UUID
		for offset := range dogRows {
			page := e.searchDogs(t, &token, smallPage, offset)
			assert.Equal(t, dogRows, page.Total)
			walked = append(walked, dogIDs(page)...)
		}

		assert.Equal(t, dogIDs(e.searchDogs(t, &token, pageLimit, 0)), walked)
		assert.ElementsMatch(t, []uuid.UUID{first.Id, second.Id, accented.Id}, walked)
		assert.Empty(t, e.searchDogs(t, &token, smallPage, dogRows).Items)
	})

	t.Run("without a search every dog is counted", func(t *testing.T) {
		list := e.searchDogs(t, nil, pageLimit, 0)

		assert.GreaterOrEqual(t, list.Total, dogRows)
		assert.NotEmpty(t, list.Items)
	})

	t.Run("search without match is empty", func(t *testing.T) {
		query := uuid.NewString()
		list := e.searchDogs(t, &query, pageLimit, 0)

		assert.Equal(t, 0, list.Total)
		assert.Empty(t, list.Items)
	})

	t.Run("a result carries the photo path", func(t *testing.T) {
		e.exec(t, "UPDATE dogs SET photo_key = @key WHERE id = @id", pgx.NamedArgs{"key": storedPhotoKey, "id": first.Id})
		query := token + " Luna"
		list := e.searchDogs(t, &query, smallPage, 0)

		require.Len(t, list.Items, smallPage)
		require.NotNil(t, list.Items[0].Dog.PhotoUrl)
		assert.Equal(t, photoPathStart+first.Id.String()+photoPathEnd+storedVersion, *list.Items[0].Dog.PhotoUrl)
	})

	t.Run("percent and underscore are literal", func(t *testing.T) {
		percent := e.createDog(t, firstID, token+" 100%")
		underscore := e.createDog(t, firstID, token+" a_b")
		e.createDog(t, firstID, token+" axb")
		percentQuery, underscoreQuery, wildcard := token+" 100%", token+" a_b", token+"%Luna"

		assert.Equal(t, []uuid.UUID{percent.Id}, dogIDs(e.searchDogs(t, &percentQuery, pageLimit, 0)))
		assert.Equal(t, []uuid.UUID{underscore.Id}, dogIDs(e.searchDogs(t, &underscoreQuery, pageLimit, 0)))
		assert.Empty(t, e.searchDogs(t, &wildcard, pageLimit, 0).Items)
	})
}

func TestListDogsNamesakesOfOneCustomer(t *testing.T) {
	e := newEnv(t)
	token := uuid.NewString()
	customerID := e.createNamedCustomer(t, token)
	ids := []uuid.UUID{uuid.New(), uuid.New(), uuid.New()}
	slices.SortFunc(ids, func(a, b uuid.UUID) int { return bytes.Compare(a[:], b[:]) })
	for _, id := range slices.Backward(ids) {
		e.exec(t, "INSERT INTO dogs (id, customer_id, name) VALUES (@id, @customer_id, @name)", pgx.NamedArgs{"id": id, "customer_id": customerID, "name": token})
		t.Cleanup(func() { e.exec(t, "DELETE FROM dogs WHERE id = @id", pgx.NamedArgs{"id": id}) })
	}

	var walked []uuid.UUID
	for offset := range len(ids) {
		walked = append(walked, dogIDs(e.searchDogs(t, &token, smallPage, offset))...)
	}

	assert.Equal(t, ids, walked)
}

func TestDeleteDogReferencedByAppointment(t *testing.T) {
	e := newEnv(t)
	customerID := e.createCustomer(t)
	dog := e.createDog(t, customerID, dogName)
	serviceID, userID, appointmentID, addressID := uuid.New(), uuid.New(), uuid.New(), uuid.New()

	e.exec(t, "INSERT INTO customer_addresses (id, customer_id, label, street, city, zip, is_default) VALUES (@id, @customer_id, @label, @street, @city, @zip, true)",
		pgx.NamedArgs{"id": addressID, "customer_id": customerID, "label": "Home", "street": "Via Roma 1", "city": "Milano", "zip": "20100"})
	e.exec(t, "INSERT INTO services (id, name, pricing, default_price, currency) VALUES (@id, @name, @pricing, @default_price, @currency)",
		pgx.NamedArgs{"id": serviceID, "name": "service-" + serviceID.String(), "pricing": pricingValue, "default_price": serviceDefaultPrice, "currency": serviceCurrency})
	t.Cleanup(func() { e.exec(t, "DELETE FROM services WHERE id = @id", pgx.NamedArgs{"id": serviceID}) })
	e.exec(t, "INSERT INTO users (id, oidc_subject, name, email, role) VALUES (@id, @subject, @name, @email, @role)",
		pgx.NamedArgs{"id": userID, "subject": "subject-" + userID.String(), "name": namePrefix, "email": emailValue, "role": roleValue})
	t.Cleanup(func() { e.exec(t, "DELETE FROM users WHERE id = @id", pgx.NamedArgs{"id": userID}) })
	e.exec(t, "INSERT INTO appointments (id, start_at, end_at, service_id, user_id) VALUES (@id, now(), now() + interval '1 hour', @service_id, @user_id)",
		pgx.NamedArgs{"id": appointmentID, "service_id": serviceID, "user_id": userID})
	t.Cleanup(func() { e.exec(t, "DELETE FROM appointments WHERE id = @id", pgx.NamedArgs{"id": appointmentID}) })
	e.exec(t, "INSERT INTO appointment_dogs (appointment_id, customer_id, dog_id, address_id, stop_order, price, price_source, pricing, billing_step_minutes, currency) VALUES (@appointment_id, @customer_id, @dog_id, @address_id, @stop_order, @price, @price_source, @pricing, @billing_step_minutes, @currency)",
		pgx.NamedArgs{"appointment_id": appointmentID, "customer_id": customerID, "dog_id": dog.Id, "address_id": addressID, "stop_order": firstStop, "price": serviceDefaultPrice, "price_source": servicePriceSource, "pricing": pricingValue, "billing_step_minutes": serviceStepMinutes, "currency": currencyEUR})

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
		assert.Equal(t, e.photoURL(t, dog.Id), *uploaded.PhotoUrl)
		served, err := e.getPhoto(t, dog.Id)
		require.NoError(t, err)
		assert.Equal(t, http.StatusOK, served.Code)
		assert.Equal(t, contentPNG, served.Header().Get("Content-Type"))
		assert.Equal(t, revalidate, served.Header().Get("Cache-Control"))
		assert.Equal(t, original, served.Body.Bytes())
		firstKey, found := e.photoKey(t, dog.Id)
		require.True(t, found)

		replacement := jpegBytes(t)
		replaced, err := e.putPhoto(t, dog.Id, replacement)
		require.NoError(t, err)
		require.NotNil(t, replaced.PhotoUrl)
		assert.Equal(t, e.photoURL(t, dog.Id), *replaced.PhotoUrl)
		assert.NotEqual(t, *uploaded.PhotoUrl, *replaced.PhotoUrl)
		served, err = e.getPhoto(t, dog.Id)
		require.NoError(t, err)
		assert.Equal(t, contentJPEG, served.Header().Get("Content-Type"))
		assert.Equal(t, replacement, served.Body.Bytes())
		_, err = e.store.Get(t.Context(), firstKey)
		require.ErrorIs(t, err, apperr.ErrNotFound)
		secondKey, found := e.photoKey(t, dog.Id)
		require.True(t, found)
		assert.NotEqual(t, firstKey, secondKey)

		_, err = e.handlers.DeleteDogPhoto(t.Context(), api.DeleteDogPhotoRequestObject{DogId: dog.Id})
		require.NoError(t, err)
		_, err = e.store.Get(t.Context(), secondKey)
		require.ErrorIs(t, err, apperr.ErrNotFound)
		_, err = e.getPhoto(t, dog.Id)
		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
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
		key, found := e.photoKey(t, dog.Id)
		require.True(t, found)

		_, err = e.handlers.DeleteDog(t.Context(), api.DeleteDogRequestObject{DogId: dog.Id})

		require.NoError(t, err)
		_, err = e.store.Get(t.Context(), key)
		require.ErrorIs(t, err, apperr.ErrNotFound)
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
	}

	return env{pool: e.pool, store: e.store, handlers: dogs.NewHandlers(e.pool, store)}
}

func TestStorageUnavailable(t *testing.T) {
	e := newEnv(t)
	customerID := e.createCustomer(t)
	unavailable := e.withUnavailableStorage()

	t.Run("uploading a photo", func(t *testing.T) {
		dog := e.createDog(t, customerID, dogName)

		_, err := unavailable.putPhoto(t, dog.Id, pngBytes(t))

		require.ErrorIs(t, err, apperr.ErrUpstream)
		require.Equal(t, apperr.ReasonStorageUnavailable, apperr.ReasonOf(err))
		_, found := e.photoKey(t, dog.Id)
		assert.False(t, found)
	})
}

type trackedBody struct {
	io.Reader
	closed bool
}

func (b *trackedBody) Close() error {
	b.closed = true

	return nil
}

func TestGetDogPhoto(t *testing.T) {
	e := newEnv(t)
	customerID := e.createCustomer(t)
	withPhoto := api.GetDogPhotoRequestObject{DogId: e.createDogWithPhotoKey(t, customerID).Id}
	matching, stale := storedVersion, staleVersion

	t.Run("streams the object with its type and cache header, then closes it", func(t *testing.T) {
		body := &trackedBody{Reader: strings.NewReader(storedBytes)}
		store := &storagemock.MockStorage{GetFunc: func(context.Context, string) (storage.Object, error) {
			return storage.Object{Body: body, ContentType: contentPNG, Size: int64(len(storedBytes))}, nil
		}}

		resp, err := dogs.NewHandlers(e.pool, store).GetDogPhoto(t.Context(), api.GetDogPhotoRequestObject{DogId: withPhoto.DogId, Params: api.GetDogPhotoParams{V: &matching}})

		require.NoError(t, err)
		rec := httptest.NewRecorder()
		require.NoError(t, resp.VisitGetDogPhotoResponse(rec))
		assert.Equal(t, http.StatusOK, rec.Code)
		assert.Equal(t, contentPNG, rec.Header().Get("Content-Type"))
		assert.Equal(t, immutableCache, rec.Header().Get("Cache-Control"))
		assert.Equal(t, storedBytes, rec.Body.String())
		assert.True(t, body.closed)
		require.Len(t, store.GetCalls(), 1)
		assert.Equal(t, storedPhotoKey, store.GetCalls()[0].Key)
	})

	t.Run("a stale version gets the current photo, to be revalidated", func(t *testing.T) {
		store := &storagemock.MockStorage{GetFunc: func(context.Context, string) (storage.Object, error) {
			return storage.Object{Body: &trackedBody{Reader: strings.NewReader(storedBytes)}, ContentType: contentPNG}, nil
		}}

		resp, err := dogs.NewHandlers(e.pool, store).GetDogPhoto(t.Context(), api.GetDogPhotoRequestObject{DogId: withPhoto.DogId, Params: api.GetDogPhotoParams{V: &stale}})

		require.NoError(t, err)
		rec := httptest.NewRecorder()
		require.NoError(t, resp.VisitGetDogPhotoResponse(rec))
		assert.Equal(t, revalidate, rec.Header().Get("Cache-Control"))
		assert.Equal(t, storedBytes, rec.Body.String())
	})

	t.Run("a missing version gets the current photo, to be revalidated", func(t *testing.T) {
		store := &storagemock.MockStorage{GetFunc: func(context.Context, string) (storage.Object, error) {
			return storage.Object{Body: &trackedBody{Reader: strings.NewReader(storedBytes)}, ContentType: contentPNG}, nil
		}}

		resp, err := dogs.NewHandlers(e.pool, store).GetDogPhoto(t.Context(), withPhoto)

		require.NoError(t, err)
		rec := httptest.NewRecorder()
		require.NoError(t, resp.VisitGetDogPhotoResponse(rec))
		assert.Equal(t, revalidate, rec.Header().Get("Cache-Control"))
		assert.Equal(t, storedBytes, rec.Body.String())
	})

	replacedDuringRead := func(t *testing.T, dogID uuid.UUID, key pgtype.Text) *storagemock.MockStorage {
		t.Helper()

		return &storagemock.MockStorage{GetFunc: func(_ context.Context, requested string) (storage.Object, error) {
			if requested == storedPhotoKey {
				e.exec(t, "UPDATE dogs SET photo_key = @key WHERE id = @id", pgx.NamedArgs{"key": key, "id": dogID})

				return storage.Object{}, apperr.With(apperr.ReasonNotFound, apperr.ErrNotFound)
			}

			return storage.Object{Body: &trackedBody{Reader: strings.NewReader(storedBytes)}, ContentType: contentPNG}, nil
		}}
	}

	t.Run("a photo replaced during the read serves the new one, cacheable under its version", func(t *testing.T) {
		dog := e.createDogWithPhotoKey(t, customerID)
		store := replacedDuringRead(t, dog.Id, pgtype.Text{String: newPhotoKey, Valid: true})
		version := newVersion

		resp, err := dogs.NewHandlers(e.pool, store).GetDogPhoto(t.Context(), api.GetDogPhotoRequestObject{DogId: dog.Id, Params: api.GetDogPhotoParams{V: &version}})

		require.NoError(t, err)
		rec := httptest.NewRecorder()
		require.NoError(t, resp.VisitGetDogPhotoResponse(rec))
		assert.Equal(t, http.StatusOK, rec.Code)
		assert.Equal(t, storedBytes, rec.Body.String())
		assert.Equal(t, immutableCache, rec.Header().Get("Cache-Control"))
		require.Len(t, store.GetCalls(), 2)
		assert.Equal(t, newPhotoKey, store.GetCalls()[1].Key)
		e.exec(t, "UPDATE dogs SET photo_key = NULL WHERE id = @id", pgx.NamedArgs{"id": dog.Id})
	})

	t.Run("a photo replaced during the read is not cacheable under the old version", func(t *testing.T) {
		dog := e.createDogWithPhotoKey(t, customerID)
		store := replacedDuringRead(t, dog.Id, pgtype.Text{String: newPhotoKey, Valid: true})

		resp, err := dogs.NewHandlers(e.pool, store).GetDogPhoto(t.Context(), api.GetDogPhotoRequestObject{DogId: dog.Id, Params: api.GetDogPhotoParams{V: &matching}})

		require.NoError(t, err)
		rec := httptest.NewRecorder()
		require.NoError(t, resp.VisitGetDogPhotoResponse(rec))
		assert.Equal(t, revalidate, rec.Header().Get("Cache-Control"))
		e.exec(t, "UPDATE dogs SET photo_key = NULL WHERE id = @id", pgx.NamedArgs{"id": dog.Id})
	})

	t.Run("the replacement object missing too is an internal fault", func(t *testing.T) {
		dog := e.createDogWithPhotoKey(t, customerID)
		store := &storagemock.MockStorage{GetFunc: func(context.Context, string) (storage.Object, error) {
			e.exec(t, "UPDATE dogs SET photo_key = @key WHERE id = @id", pgx.NamedArgs{"key": newPhotoKey, "id": dog.Id})

			return storage.Object{}, apperr.With(apperr.ReasonNotFound, apperr.ErrNotFound)
		}}

		_, err := dogs.NewHandlers(e.pool, store).GetDogPhoto(t.Context(), api.GetDogPhotoRequestObject{DogId: dog.Id})

		var missing *dogs.MissingPhotoObjectError
		require.ErrorAs(t, err, &missing)
		assert.Equal(t, newPhotoKey, missing.Key)
		require.NotErrorIs(t, err, apperr.ErrNotFound)
		assert.Empty(t, apperr.ReasonOf(err))
		assert.Len(t, store.GetCalls(), 2)
		e.exec(t, "UPDATE dogs SET photo_key = NULL WHERE id = @id", pgx.NamedArgs{"id": dog.Id})
	})

	t.Run("a photo replaced twice during the read serves the latest one", func(t *testing.T) {
		dog := e.createDogWithPhotoKey(t, customerID)
		replacements := map[string]string{storedPhotoKey: newPhotoKey, newPhotoKey: thirdPhotoKey}
		store := &storagemock.MockStorage{GetFunc: func(_ context.Context, requested string) (storage.Object, error) {
			if replacement, replaced := replacements[requested]; replaced {
				e.exec(t, "UPDATE dogs SET photo_key = @key WHERE id = @id", pgx.NamedArgs{"key": replacement, "id": dog.Id})

				return storage.Object{}, apperr.With(apperr.ReasonNotFound, apperr.ErrNotFound)
			}

			return storage.Object{Body: &trackedBody{Reader: strings.NewReader(storedBytes)}, ContentType: contentPNG}, nil
		}}
		version := thirdVersion

		resp, err := dogs.NewHandlers(e.pool, store).GetDogPhoto(t.Context(), api.GetDogPhotoRequestObject{DogId: dog.Id, Params: api.GetDogPhotoParams{V: &version}})

		require.NoError(t, err)
		rec := httptest.NewRecorder()
		require.NoError(t, resp.VisitGetDogPhotoResponse(rec))
		assert.Equal(t, http.StatusOK, rec.Code)
		assert.Equal(t, storedBytes, rec.Body.String())
		assert.Equal(t, immutableCache, rec.Header().Get("Cache-Control"))
		require.Len(t, store.GetCalls(), photoReadAttempts)
		assert.Equal(t, thirdPhotoKey, store.GetCalls()[photoReadAttempts-1].Key)
		e.exec(t, "UPDATE dogs SET photo_key = NULL WHERE id = @id", pgx.NamedArgs{"id": dog.Id})
	})

	t.Run("a photo that keeps changing past the attempts is a conflict", func(t *testing.T) {
		dog := e.createDogWithPhotoKey(t, customerID)
		store := &storagemock.MockStorage{GetFunc: func(context.Context, string) (storage.Object, error) {
			e.exec(t, "UPDATE dogs SET photo_key = @key WHERE id = @id", pgx.NamedArgs{"key": changingPrefix + uuid.NewString(), "id": dog.Id})

			return storage.Object{}, apperr.With(apperr.ReasonNotFound, apperr.ErrNotFound)
		}}

		_, err := dogs.NewHandlers(e.pool, store).GetDogPhoto(t.Context(), api.GetDogPhotoRequestObject{DogId: dog.Id})

		require.ErrorIs(t, err, apperr.ErrConflict)
		require.Equal(t, apperr.ReasonPhotoChanging, apperr.ReasonOf(err))
		require.NotErrorIs(t, err, apperr.ErrNotFound)
		var missing *dogs.MissingPhotoObjectError
		assert.NotErrorAs(t, err, &missing)
		assert.Len(t, store.GetCalls(), photoReadAttempts)
		e.exec(t, "UPDATE dogs SET photo_key = NULL WHERE id = @id", pgx.NamedArgs{"id": dog.Id})
	})

	t.Run("a photo removed during the read is not found", func(t *testing.T) {
		dog := e.createDogWithPhotoKey(t, customerID)
		store := replacedDuringRead(t, dog.Id, pgtype.Text{})

		_, err := dogs.NewHandlers(e.pool, store).GetDogPhoto(t.Context(), api.GetDogPhotoRequestObject{DogId: dog.Id})

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
		assert.Len(t, store.GetCalls(), 1)
	})

	t.Run("dog does not exist", func(t *testing.T) {
		store := &storagemock.MockStorage{}

		_, err := dogs.NewHandlers(e.pool, store).GetDogPhoto(t.Context(), api.GetDogPhotoRequestObject{DogId: uuid.New()})

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
		assert.Empty(t, store.GetCalls())
	})

	t.Run("dog has no photo", func(t *testing.T) {
		store := &storagemock.MockStorage{}

		dog := e.createDog(t, customerID, dogName)

		_, err := dogs.NewHandlers(e.pool, store).GetDogPhoto(t.Context(), api.GetDogPhotoRequestObject{DogId: dog.Id})

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
		assert.Empty(t, store.GetCalls())
	})

	t.Run("object missing while the key is unchanged is an internal fault", func(t *testing.T) {
		cause := apperr.With(apperr.ReasonNotFound, apperr.ErrNotFound)
		store := &storagemock.MockStorage{GetFunc: func(context.Context, string) (storage.Object, error) {
			return storage.Object{}, cause
		}}

		_, err := dogs.NewHandlers(e.pool, store).GetDogPhoto(t.Context(), withPhoto)

		var missing *dogs.MissingPhotoObjectError
		require.ErrorAs(t, err, &missing)
		assert.Equal(t, withPhoto.DogId, missing.DogID)
		assert.Equal(t, storedPhotoKey, missing.Key)
		assert.Equal(t, cause, missing.Cause)
		require.NotErrorIs(t, err, apperr.ErrNotFound)
		assert.Empty(t, apperr.ReasonOf(err))
		assert.Len(t, store.GetCalls(), 1)
	})

	t.Run("storage fails", func(t *testing.T) {
		store := &storagemock.MockStorage{GetFunc: func(context.Context, string) (storage.Object, error) {
			return storage.Object{}, apperr.With(apperr.ReasonStorageUnavailable, errors.Join(apperr.ErrUpstream, errStorageDown))
		}}

		_, err := dogs.NewHandlers(e.pool, store).GetDogPhoto(t.Context(), withPhoto)

		require.ErrorIs(t, err, apperr.ErrUpstream)
		require.Equal(t, apperr.ReasonStorageUnavailable, apperr.ReasonOf(err))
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
