package server

import (
	"context"
	"errors"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/appointments"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/customers"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/dogs"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/prices"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/services"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/settings"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/users"
)

var errNotImplemented = errors.New("operation not implemented")

type unimplemented struct{}

type fallback struct {
	unimplemented
}

type (
	usersHandlers        = users.Handlers
	settingsHandlers     = settings.Handlers
	customersHandlers    = customers.Handlers
	servicesHandlers     = services.Handlers
	pricesHandlers       = prices.Handlers
	dogsHandlers         = dogs.Handlers
	appointmentsHandlers = appointments.Handlers
)

type handlers struct {
	*usersHandlers
	*settingsHandlers
	*customersHandlers
	*servicesHandlers
	*pricesHandlers
	*dogsHandlers
	*appointmentsHandlers
	fallback
}

var _ api.StrictServerInterface = handlers{}

func (unimplemented) ListCustomers(context.Context, api.ListCustomersRequestObject) (api.ListCustomersResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) CreateCustomer(context.Context, api.CreateCustomerRequestObject) (api.CreateCustomerResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) DeleteCustomer(context.Context, api.DeleteCustomerRequestObject) (api.DeleteCustomerResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) GetCustomer(context.Context, api.GetCustomerRequestObject) (api.GetCustomerResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) UpdateCustomer(context.Context, api.UpdateCustomerRequestObject) (api.UpdateCustomerResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) ListCustomerAddresses(context.Context, api.ListCustomerAddressesRequestObject) (api.ListCustomerAddressesResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) CreateCustomerAddress(context.Context, api.CreateCustomerAddressRequestObject) (api.CreateCustomerAddressResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) DeleteCustomerAddress(context.Context, api.DeleteCustomerAddressRequestObject) (api.DeleteCustomerAddressResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) UpdateCustomerAddress(context.Context, api.UpdateCustomerAddressRequestObject) (api.UpdateCustomerAddressResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) ListInvoices(context.Context, api.ListInvoicesRequestObject) (api.ListInvoicesResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) GenerateInvoice(context.Context, api.GenerateInvoiceRequestObject) (api.GenerateInvoiceResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) DeleteInvoice(context.Context, api.DeleteInvoiceRequestObject) (api.DeleteInvoiceResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) DeleteInvoiceRow(context.Context, api.DeleteInvoiceRowRequestObject) (api.DeleteInvoiceRowResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) GetInvoice(context.Context, api.GetInvoiceRequestObject) (api.GetInvoiceResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) UpdateInvoice(context.Context, api.UpdateInvoiceRequestObject) (api.UpdateInvoiceResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) PayInvoice(context.Context, api.PayInvoiceRequestObject) (api.PayInvoiceResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) SendInvoice(context.Context, api.SendInvoiceRequestObject) (api.SendInvoiceResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) GetMe(context.Context, api.GetMeRequestObject) (api.GetMeResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) ListUsers(context.Context, api.ListUsersRequestObject) (api.ListUsersResponseObject, error) {
	return nil, errNotImplemented
}
