package seed

import (
	"time"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
)

const (
	demoCity = "Bologna"
	demoZip  = "40100"

	walkStepMinutes    = 15
	defaultStepMinutes = 15

	hourEarly     = 8
	hourMorning   = 10
	hourNoon      = 12
	hourAfternoon = 15
	hourOverdue   = 17
	hourEvening   = 18
	hourLate      = 19

	hoursPerDay    = 24
	boardingNights = 3
	checkoutEarly  = 9

	shortWalk    = 50 * time.Minute
	fullWalk     = 60 * time.Minute
	longWalk     = 70 * time.Minute
	homeVisit    = 30 * time.Minute
	boardingStay = (boardingNights*hoursPerDay - checkoutEarly) * time.Hour

	noShowDayOfLastMonth    = 8
	cancelledDayOfLastMonth = 20

	tomorrow       = 1
	inTwoDays      = 2
	inThreeDays    = 3
	inFourDays     = 4
	inSixDays      = 6
	inSevenDays    = 7
	overdueDaysAgo = 1

	walkDefaultPrice     = 500
	visitDefaultPrice    = 1000
	boardingDefaultPrice = 3000

	walkPriceBriciola = 1200
	walkPricePongo    = 1400
	walkPriceLuna     = 1500
	walkPriceArgo     = 1600
	walkPriceBirba    = 1300
	visitPriceNina    = 1100
	boardingPriceLuna = 3500
	overridePrice     = 2000
)

const (
	serviceWalk = iota
	serviceVisit
	serviceBoarding
)

const (
	customerGiulia = iota
	customerMarco
	customerElena
	customerDavide
)

const (
	addressGiulia = iota
	addressMarco
	addressElenaHome
	addressElenaOffice
	addressDavide
)

const (
	dogBriciola = iota
	dogPongo
	dogLuna
	dogArgo
	dogNina
	dogBirba
)

type customer struct {
	name  string
	phone string
	email string
}

type address struct {
	customer  int
	label     string
	street    string
	isDefault bool
}

type dog struct {
	customer int
	name     string
	breed    string
}

type service struct {
	name         string
	pricing      db.ServicePricing
	stepMinutes  int32
	defaultCents int64
}

type price struct {
	dog     int
	service int
	cents   int64
}

type stop struct {
	dog      int
	address  int
	override int64
}

type visit struct {
	hour    int
	length  time.Duration
	service int
	stops   []stop
}

type upcomingVisit struct {
	daysAhead int
	visit     visit
}

var demoCustomers = []customer{
	customerGiulia: {name: "Giulia Ferrari", phone: "+39 333 000 0001", email: "giulia.ferrari@example.com"},
	customerMarco:  {name: "Marco Bianchi", phone: "+39 333 000 0002", email: "marco.bianchi@example.com"},
	customerElena:  {name: "Elena Russo", phone: "+39 333 000 0003", email: "elena.russo@example.com"},
	customerDavide: {name: "Davide Conti", phone: "+39 333 000 0004", email: "davide.conti@example.com"},
}

var demoAddresses = []address{
	addressGiulia:      {customer: customerGiulia, label: "Casa", street: "Via dei Tigli Inventati 12", isDefault: true},
	addressMarco:       {customer: customerMarco, label: "Casa", street: "Via delle Nuvole Gentili 4", isDefault: true},
	addressElenaHome:   {customer: customerElena, label: "Casa", street: "Viale del Gatto Sognante 27", isDefault: true},
	addressElenaOffice: {customer: customerElena, label: "Ufficio", street: "Piazza della Fontana Immaginaria 3"},
	addressDavide:      {customer: customerDavide, label: "Casa", street: "Vicolo delle Zampe Allegre 8", isDefault: true},
}

var demoDogs = []dog{
	dogBriciola: {customer: customerGiulia, name: "Briciola", breed: "Bassotto"},
	dogPongo:    {customer: customerGiulia, name: "Pongo", breed: "Dalmata"},
	dogLuna:     {customer: customerMarco, name: "Luna", breed: "Labrador"},
	dogArgo:     {customer: customerElena, name: "Argo", breed: "Border collie"},
	dogNina:     {customer: customerElena, name: "Nina", breed: "Meticcio"},
	dogBirba:    {customer: customerDavide, name: "Birba", breed: "Beagle"},
}

var demoServices = []service{
	serviceWalk:     {name: "Passeggiata", pricing: db.ServicePricingHourly, stepMinutes: walkStepMinutes, defaultCents: walkDefaultPrice},
	serviceVisit:    {name: "Visita a domicilio", pricing: db.ServicePricingUnit, stepMinutes: defaultStepMinutes, defaultCents: visitDefaultPrice},
	serviceBoarding: {name: "Pensione", pricing: db.ServicePricingDaily, stepMinutes: defaultStepMinutes, defaultCents: boardingDefaultPrice},
}

var demoPrices = []price{
	{dog: dogBriciola, service: serviceWalk, cents: walkPriceBriciola},
	{dog: dogPongo, service: serviceWalk, cents: walkPricePongo},
	{dog: dogLuna, service: serviceWalk, cents: walkPriceLuna},
	{dog: dogArgo, service: serviceWalk, cents: walkPriceArgo},
	{dog: dogBirba, service: serviceWalk, cents: walkPriceBirba},
	{dog: dogNina, service: serviceVisit, cents: visitPriceNina},
	{dog: dogLuna, service: serviceBoarding, cents: boardingPriceLuna},
}

var (
	briciola         = stop{dog: dogBriciola, address: addressGiulia}
	pongo            = stop{dog: dogPongo, address: addressGiulia}
	luna             = stop{dog: dogLuna, address: addressMarco}
	argo             = stop{dog: dogArgo, address: addressElenaHome}
	argoAtOffice     = stop{dog: dogArgo, address: addressElenaOffice}
	nina             = stop{dog: dogNina, address: addressElenaHome}
	birba            = stop{dog: dogBirba, address: addressDavide}
	birbaAtSetPrice  = stop{dog: dogBirba, address: addressDavide, override: overridePrice}
	lunaThenArgoWalk = visit{hour: hourMorning, length: fullWalk, service: serviceWalk, stops: []stop{luna, argo}}
)

var doneVisits = []visit{
	{hour: hourEarly, length: shortWalk, service: serviceWalk, stops: []stop{briciola}},
	{hour: hourMorning, length: longWalk, service: serviceWalk, stops: []stop{luna}},
	{hour: hourNoon, length: homeVisit, service: serviceVisit, stops: []stop{nina}},
	lunaThenArgoWalk,
	{hour: hourAfternoon, length: fullWalk, service: serviceWalk, stops: []stop{birba}},
	{hour: hourEvening, length: boardingStay, service: serviceBoarding, stops: []stop{pongo}},
	{hour: hourEarly, length: longWalk, service: serviceWalk, stops: []stop{argoAtOffice}},
	{hour: hourNoon, length: homeVisit, service: serviceVisit, stops: []stop{briciola}},
	{hour: hourAfternoon, length: shortWalk, service: serviceWalk, stops: []stop{birbaAtSetPrice}},
	{hour: hourMorning, length: fullWalk, service: serviceWalk, stops: []stop{pongo}},
	{hour: hourEarly, length: shortWalk, service: serviceWalk, stops: []stop{luna}},
	{hour: hourNoon, length: homeVisit, service: serviceVisit, stops: []stop{nina}},
	{hour: hourAfternoon, length: longWalk, service: serviceWalk, stops: []stop{briciola}},
	{hour: hourMorning, length: fullWalk, service: serviceWalk, stops: []stop{argo}},
	{hour: hourEarly, length: shortWalk, service: serviceWalk, stops: []stop{birba}},
	{hour: hourNoon, length: homeVisit, service: serviceVisit, stops: []stop{briciola}},
	{hour: hourAfternoon, length: longWalk, service: serviceWalk, stops: []stop{pongo}},
	{hour: hourMorning, length: shortWalk, service: serviceWalk, stops: []stop{luna}},
	{hour: hourNoon, length: homeVisit, service: serviceVisit, stops: []stop{nina}},
	{hour: hourEarly, length: fullWalk, service: serviceWalk, stops: []stop{argoAtOffice}},
}

var (
	noShowVisit    = visit{hour: hourLate, length: fullWalk, service: serviceWalk, stops: []stop{birba}}
	cancelledVisit = visit{hour: hourLate, length: homeVisit, service: serviceVisit, stops: []stop{nina}}
	overdueVisit   = visit{hour: hourOverdue, length: fullWalk, service: serviceWalk, stops: []stop{luna}}
)

var upcomingVisits = []upcomingVisit{
	{daysAhead: tomorrow, visit: lunaThenArgoWalk},
	{daysAhead: inTwoDays, visit: visit{hour: hourNoon, length: homeVisit, service: serviceVisit, stops: []stop{nina}}},
	{daysAhead: inThreeDays, visit: visit{hour: hourEarly, length: shortWalk, service: serviceWalk, stops: []stop{briciola}}},
	{daysAhead: inFourDays, visit: visit{hour: hourAfternoon, length: fullWalk, service: serviceWalk, stops: []stop{birba}}},
	{daysAhead: inSixDays, visit: visit{hour: hourEvening, length: boardingStay, service: serviceBoarding, stops: []stop{luna}}},
	{daysAhead: inSevenDays, visit: visit{hour: hourMorning, length: longWalk, service: serviceWalk, stops: []stop{pongo}}},
}
