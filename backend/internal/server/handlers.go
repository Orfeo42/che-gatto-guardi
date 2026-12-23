package server

import (
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/appointments"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/customers"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/devices"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/dogs"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/invoices"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/prices"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/services"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/settings"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/users"
)

type (
	usersHandlers        = users.Handlers
	settingsHandlers     = settings.Handlers
	devicesHandlers      = devices.Handlers
	customersHandlers    = customers.Handlers
	servicesHandlers     = services.Handlers
	pricesHandlers       = prices.Handlers
	dogsHandlers         = dogs.Handlers
	appointmentsHandlers = appointments.Handlers
	invoicesHandlers     = invoices.Handlers
)

type handlers struct {
	*usersHandlers
	*settingsHandlers
	*devicesHandlers
	*customersHandlers
	*servicesHandlers
	*pricesHandlers
	*dogsHandlers
	*appointmentsHandlers
	*invoicesHandlers
}

var _ api.StrictServerInterface = handlers{}
