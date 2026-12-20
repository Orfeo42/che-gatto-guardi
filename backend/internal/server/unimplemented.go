package server

import (
	"context"
	"errors"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/customers"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/users"
)

var errNotImplemented = errors.New("operation not implemented")

type unimplemented struct{}

type fallback struct {
	unimplemented
}

type (
	usersHandlers     = users.Handlers
	customersHandlers = customers.Handlers
)

type handlers struct {
	*usersHandlers
	*customersHandlers
	fallback
}

var _ api.StrictServerInterface = handlers{}

func (unimplemented) ListAppointments(context.Context, api.ListAppointmentsRequestObject) (api.ListAppointmentsResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) CreateAppointment(context.Context, api.CreateAppointmentRequestObject) (api.CreateAppointmentResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) GetAppointment(context.Context, api.GetAppointmentRequestObject) (api.GetAppointmentResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) UpdateAppointment(context.Context, api.UpdateAppointmentRequestObject) (api.UpdateAppointmentResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) CancelAppointment(context.Context, api.CancelAppointmentRequestObject) (api.CancelAppointmentResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) MarkAppointmentDone(context.Context, api.MarkAppointmentDoneRequestObject) (api.MarkAppointmentDoneResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) MarkAppointmentNoShow(context.Context, api.MarkAppointmentNoShowRequestObject) (api.MarkAppointmentNoShowResponseObject, error) {
	return nil, errNotImplemented
}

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

func (unimplemented) ListCustomerDogs(context.Context, api.ListCustomerDogsRequestObject) (api.ListCustomerDogsResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) CreateCustomerDog(context.Context, api.CreateCustomerDogRequestObject) (api.CreateCustomerDogResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) DeleteDog(context.Context, api.DeleteDogRequestObject) (api.DeleteDogResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) GetDog(context.Context, api.GetDogRequestObject) (api.GetDogResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) UpdateDog(context.Context, api.UpdateDogRequestObject) (api.UpdateDogResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) DeleteDogPhoto(context.Context, api.DeleteDogPhotoRequestObject) (api.DeleteDogPhotoResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) PutDogPhoto(context.Context, api.PutDogPhotoRequestObject) (api.PutDogPhotoResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) ListDogPrices(context.Context, api.ListDogPricesRequestObject) (api.ListDogPricesResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) CreateDogPrice(context.Context, api.CreateDogPriceRequestObject) (api.CreateDogPriceResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) DeleteDogPrice(context.Context, api.DeleteDogPriceRequestObject) (api.DeleteDogPriceResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) ListInvoices(context.Context, api.ListInvoicesRequestObject) (api.ListInvoicesResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) GenerateInvoice(context.Context, api.GenerateInvoiceRequestObject) (api.GenerateInvoiceResponseObject, error) {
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

func (unimplemented) ListServices(context.Context, api.ListServicesRequestObject) (api.ListServicesResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) CreateService(context.Context, api.CreateServiceRequestObject) (api.CreateServiceResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) DeleteService(context.Context, api.DeleteServiceRequestObject) (api.DeleteServiceResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) UpdateService(context.Context, api.UpdateServiceRequestObject) (api.UpdateServiceResponseObject, error) {
	return nil, errNotImplemented
}

func (unimplemented) ListUsers(context.Context, api.ListUsersRequestObject) (api.ListUsersResponseObject, error) {
	return nil, errNotImplemented
}
