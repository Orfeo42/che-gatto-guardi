package customers_test

import (
	"testing"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
)

func addressInput(label string, isDefault bool) *api.CustomerAddressInput {
	return &api.CustomerAddressInput{Label: label, Street: streetValue, City: cityValue, Zip: zipValue, IsDefault: &isDefault}
}

func (e env) createAddress(t *testing.T, customerID uuid.UUID, label string, isDefault bool) api.CustomerAddress {
	t.Helper()
	resp, err := e.handlers.CreateCustomerAddress(t.Context(), api.CreateCustomerAddressRequestObject{
		CustomerId: customerID,
		Body:       addressInput(label, isDefault),
	})
	require.NoError(t, err)
	created, ok := resp.(api.CreateCustomerAddress201JSONResponse)
	require.True(t, ok)

	return api.CustomerAddress(created)
}

func (e env) listAddresses(t *testing.T, customerID uuid.UUID, limit, offset int) api.CustomerAddressList {
	t.Helper()
	limitPtr, offsetPtr := page(limit, offset)
	resp, err := e.handlers.ListCustomerAddresses(t.Context(), api.ListCustomerAddressesRequestObject{
		CustomerId: customerID,
		Params:     api.ListCustomerAddressesParams{Limit: limitPtr, Offset: offsetPtr},
	})
	require.NoError(t, err)
	list, ok := resp.(api.ListCustomerAddresses200JSONResponse)
	require.True(t, ok)

	return api.CustomerAddressList(list)
}

func (e env) updateAddress(t *testing.T, customerID, addressID uuid.UUID, label string, isDefault bool) (api.UpdateCustomerAddressResponseObject, error) {
	t.Helper()

	return e.handlers.UpdateCustomerAddress(t.Context(), api.UpdateCustomerAddressRequestObject{
		CustomerId: customerID,
		AddressId:  addressID,
		Body:       addressInput(label, isDefault),
	})
}

func defaultLabels(list api.CustomerAddressList) []string {
	var labels []string
	for _, item := range list.Items {
		if item.IsDefault {
			labels = append(labels, item.Label)
		}
	}

	return labels
}

func TestCreateCustomerAddress(t *testing.T) {
	e := newEnv(t)

	t.Run("first address becomes default whatever is_default says", func(t *testing.T) {
		customer := e.createCustomer(t, uniqueName())

		first := e.createAddress(t, customer.Id, labelHome, false)

		assert.True(t, first.IsDefault)
		assert.Equal(t, customer.Id, first.CustomerId)
		assert.Equal(t, labelHome, first.Label)
		assert.Equal(t, streetValue, first.Street)
	})

	t.Run("second address without default keeps the first default", func(t *testing.T) {
		customer := e.createCustomer(t, uniqueName())
		e.createAddress(t, customer.Id, labelHome, false)

		second := e.createAddress(t, customer.Id, labelWork, false)

		assert.False(t, second.IsDefault)
		assert.Equal(t, []string{labelHome}, defaultLabels(e.listAddresses(t, customer.Id, pageLimit, 0)))
	})

	t.Run("second address with default clears the previous default", func(t *testing.T) {
		customer := e.createCustomer(t, uniqueName())
		e.createAddress(t, customer.Id, labelHome, false)

		second := e.createAddress(t, customer.Id, labelWork, true)

		assert.True(t, second.IsDefault)
		assert.Equal(t, []string{labelWork}, defaultLabels(e.listAddresses(t, customer.Id, pageLimit, 0)))
	})

	t.Run("unknown customer is not found", func(t *testing.T) {
		_, err := e.handlers.CreateCustomerAddress(t.Context(), api.CreateCustomerAddressRequestObject{
			CustomerId: uuid.New(),
			Body:       addressInput(labelHome, false),
		})

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})
}

func TestListCustomerAddresses(t *testing.T) {
	e := newEnv(t)
	customer := e.createCustomer(t, uniqueName())
	e.createAddress(t, customer.Id, labelWork, false)
	e.createAddress(t, customer.Id, labelHoliday, false)
	e.createAddress(t, customer.Id, labelHome, true)

	t.Run("default first then label", func(t *testing.T) {
		list := e.listAddresses(t, customer.Id, pageLimit, 0)

		assert.Equal(t, customerRows, list.Total)
		labels := make([]string, 0, len(list.Items))
		for _, item := range list.Items {
			labels = append(labels, item.Label)
		}
		assert.Equal(t, []string{labelHome, labelHoliday, labelWork}, labels)
	})

	t.Run("paging slices the result and keeps the total", func(t *testing.T) {
		list := e.listAddresses(t, customer.Id, smallPage, smallPage)

		assert.Equal(t, customerRows, list.Total)
		require.Len(t, list.Items, 1)
		assert.Equal(t, labelWork, list.Items[0].Label)
	})

	t.Run("unknown customer is not found", func(t *testing.T) {
		limitPtr, offsetPtr := page(pageLimit, 0)
		_, err := e.handlers.ListCustomerAddresses(t.Context(), api.ListCustomerAddressesRequestObject{
			CustomerId: uuid.New(),
			Params:     api.ListCustomerAddressesParams{Limit: limitPtr, Offset: offsetPtr},
		})

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})
}

func TestUpdateCustomerAddress(t *testing.T) {
	e := newEnv(t)

	t.Run("updates the fields", func(t *testing.T) {
		customer := e.createCustomer(t, uniqueName())
		address := e.createAddress(t, customer.Id, labelHome, true)

		resp, err := e.updateAddress(t, customer.Id, address.Id, labelWork, true)

		require.NoError(t, err)
		updated, ok := resp.(api.UpdateCustomerAddress200JSONResponse)
		require.True(t, ok)
		assert.Equal(t, address.Id, updated.Id)
		assert.Equal(t, labelWork, updated.Label)
		assert.True(t, updated.IsDefault)
	})

	t.Run("setting default clears the previous default", func(t *testing.T) {
		customer := e.createCustomer(t, uniqueName())
		e.createAddress(t, customer.Id, labelHome, false)
		second := e.createAddress(t, customer.Id, labelWork, false)

		resp, err := e.updateAddress(t, customer.Id, second.Id, labelWork, true)

		require.NoError(t, err)
		updated, ok := resp.(api.UpdateCustomerAddress200JSONResponse)
		require.True(t, ok)
		assert.True(t, updated.IsDefault)
		assert.Equal(t, []string{labelWork}, defaultLabels(e.listAddresses(t, customer.Id, pageLimit, 0)))
	})

	t.Run("missing is_default keeps the current default", func(t *testing.T) {
		customer := e.createCustomer(t, uniqueName())
		first := e.createAddress(t, customer.Id, labelHome, false)
		e.createAddress(t, customer.Id, labelWork, false)
		body := addressInput(labelHoliday, false)
		body.IsDefault = nil

		resp, err := e.handlers.UpdateCustomerAddress(t.Context(), api.UpdateCustomerAddressRequestObject{CustomerId: customer.Id, AddressId: first.Id, Body: body})

		require.NoError(t, err)
		updated, ok := resp.(api.UpdateCustomerAddress200JSONResponse)
		require.True(t, ok)
		assert.True(t, updated.IsDefault)
		assert.Equal(t, []string{labelHoliday}, defaultLabels(e.listAddresses(t, customer.Id, pageLimit, 0)))
	})

	t.Run("missing is_default keeps a non-default address non-default", func(t *testing.T) {
		customer := e.createCustomer(t, uniqueName())
		e.createAddress(t, customer.Id, labelHome, false)
		second := e.createAddress(t, customer.Id, labelWork, false)
		body := addressInput(labelHoliday, false)
		body.IsDefault = nil

		resp, err := e.handlers.UpdateCustomerAddress(t.Context(), api.UpdateCustomerAddressRequestObject{CustomerId: customer.Id, AddressId: second.Id, Body: body})

		require.NoError(t, err)
		updated, ok := resp.(api.UpdateCustomerAddress200JSONResponse)
		require.True(t, ok)
		assert.False(t, updated.IsDefault)
		assert.Equal(t, []string{labelHome}, defaultLabels(e.listAddresses(t, customer.Id, pageLimit, 0)))
	})

	t.Run("unsetting the current default is invalid", func(t *testing.T) {
		customer := e.createCustomer(t, uniqueName())
		first := e.createAddress(t, customer.Id, labelHome, false)
		e.createAddress(t, customer.Id, labelWork, false)

		_, err := e.updateAddress(t, customer.Id, first.Id, labelHome, false)

		require.ErrorIs(t, err, apperr.ErrInvalid)
		require.Equal(t, apperr.ReasonDefaultAddressRequired, apperr.ReasonOf(err))
		assert.Equal(t, []string{labelHome}, defaultLabels(e.listAddresses(t, customer.Id, pageLimit, 0)))
	})

	t.Run("address of another customer is not found", func(t *testing.T) {
		owner := e.createCustomer(t, uniqueName())
		other := e.createCustomer(t, uniqueName())
		address := e.createAddress(t, owner.Id, labelHome, false)

		_, err := e.updateAddress(t, other.Id, address.Id, labelWork, false)

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})

	t.Run("unknown customer is not found", func(t *testing.T) {
		_, err := e.updateAddress(t, uuid.New(), uuid.New(), labelWork, false)

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})
}

func TestDeleteCustomerAddress(t *testing.T) {
	e := newEnv(t)

	t.Run("deleting the default while others exist is a conflict", func(t *testing.T) {
		customer := e.createCustomer(t, uniqueName())
		first := e.createAddress(t, customer.Id, labelHome, false)
		e.createAddress(t, customer.Id, labelWork, false)

		_, err := e.handlers.DeleteCustomerAddress(t.Context(), api.DeleteCustomerAddressRequestObject{CustomerId: customer.Id, AddressId: first.Id})

		require.ErrorIs(t, err, apperr.ErrConflict)
		require.Equal(t, apperr.ReasonDefaultAddressInUse, apperr.ReasonOf(err))
		assert.Equal(t, customerRows-1, e.listAddresses(t, customer.Id, pageLimit, 0).Total)
	})

	t.Run("deleting a non-default address keeps the default", func(t *testing.T) {
		customer := e.createCustomer(t, uniqueName())
		e.createAddress(t, customer.Id, labelHome, false)
		second := e.createAddress(t, customer.Id, labelWork, false)

		resp, err := e.handlers.DeleteCustomerAddress(t.Context(), api.DeleteCustomerAddressRequestObject{CustomerId: customer.Id, AddressId: second.Id})

		require.NoError(t, err)
		assert.Equal(t, api.DeleteCustomerAddress204Response{}, resp)
		assert.Equal(t, []string{labelHome}, defaultLabels(e.listAddresses(t, customer.Id, pageLimit, 0)))
	})

	t.Run("deleting the last address is allowed", func(t *testing.T) {
		customer := e.createCustomer(t, uniqueName())
		only := e.createAddress(t, customer.Id, labelHome, false)

		_, err := e.handlers.DeleteCustomerAddress(t.Context(), api.DeleteCustomerAddressRequestObject{CustomerId: customer.Id, AddressId: only.Id})

		require.NoError(t, err)
		assert.Equal(t, 0, e.listAddresses(t, customer.Id, pageLimit, 0).Total)
	})

	t.Run("address of another customer is not found", func(t *testing.T) {
		owner := e.createCustomer(t, uniqueName())
		other := e.createCustomer(t, uniqueName())
		address := e.createAddress(t, owner.Id, labelHome, false)

		_, err := e.handlers.DeleteCustomerAddress(t.Context(), api.DeleteCustomerAddressRequestObject{CustomerId: other.Id, AddressId: address.Id})

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})

	t.Run("unknown customer is not found", func(t *testing.T) {
		_, err := e.handlers.DeleteCustomerAddress(t.Context(), api.DeleteCustomerAddressRequestObject{CustomerId: uuid.New(), AddressId: uuid.New()})

		require.ErrorIs(t, err, apperr.ErrNotFound)
		require.Equal(t, apperr.ReasonNotFound, apperr.ReasonOf(err))
	})

	t.Run("address referenced by an appointment is a foreign key violation", func(t *testing.T) {
		customer := e.createCustomer(t, uniqueName())
		address := e.createAddress(t, customer.Id, labelHome, false)
		e.createAppointmentAt(t, customer.Id, address.Id)

		_, err := e.handlers.DeleteCustomerAddress(t.Context(), api.DeleteCustomerAddressRequestObject{CustomerId: customer.Id, AddressId: address.Id})

		require.ErrorIs(t, err, apperr.ErrForeignKey)
		require.Equal(t, apperr.ReasonStillReferenced, apperr.ReasonOf(err))
		assert.Equal(t, 1, e.listAddresses(t, customer.Id, pageLimit, 0).Total)
	})
}

func (e env) createAppointmentAt(t *testing.T, customerID, addressID uuid.UUID) {
	t.Helper()
	serviceID, userID, dogID, appointmentID := uuid.New(), uuid.New(), uuid.New(), uuid.New()

	e.exec(t, "INSERT INTO services (id, name, pricing, default_price, currency) VALUES (@id, @name, @pricing, @default_price, @currency)",
		pgx.NamedArgs{"id": serviceID, "name": "service-" + serviceID.String(), "pricing": pricingValue, "default_price": serviceDefaultPrice, "currency": serviceCurrency})
	t.Cleanup(func() { e.exec(t, "DELETE FROM services WHERE id = @id", pgx.NamedArgs{"id": serviceID}) })

	e.exec(t, "INSERT INTO users (id, oidc_subject, name, email, role) VALUES (@id, @subject, @name, @email, @role)",
		pgx.NamedArgs{"id": userID, "subject": "subject-" + userID.String(), "name": namePrefix, "email": emailValue, "role": roleValue})
	t.Cleanup(func() { e.exec(t, "DELETE FROM users WHERE id = @id", pgx.NamedArgs{"id": userID}) })

	e.exec(t, "INSERT INTO dogs (id, customer_id, name) VALUES (@id, @customer_id, @name)",
		pgx.NamedArgs{"id": dogID, "customer_id": customerID, "name": dogName})
	t.Cleanup(func() { e.exec(t, "DELETE FROM dogs WHERE id = @id", pgx.NamedArgs{"id": dogID}) })

	e.exec(t, "INSERT INTO appointments (id, start_at, end_at, service_id, user_id) VALUES (@id, now(), now() + interval '1 hour', @service_id, @user_id)",
		pgx.NamedArgs{"id": appointmentID, "service_id": serviceID, "user_id": userID})
	t.Cleanup(func() { e.exec(t, "DELETE FROM appointments WHERE id = @id", pgx.NamedArgs{"id": appointmentID}) })

	e.exec(t, "INSERT INTO appointment_dogs (appointment_id, customer_id, dog_id, address_id, stop_order, price, price_source, pricing, billing_step_minutes, currency) VALUES (@appointment_id, @customer_id, @dog_id, @address_id, @stop_order, @price, @price_source, @pricing, @billing_step_minutes, @currency)",
		pgx.NamedArgs{"appointment_id": appointmentID, "customer_id": customerID, "dog_id": dogID, "address_id": addressID, "stop_order": firstStop, "price": serviceDefaultPrice, "price_source": servicePriceSource, "pricing": pricingValue, "billing_step_minutes": serviceStepMinutes, "currency": currencyEUR})

}
