package invoices

import (
	"cmp"
	"context"
	"fmt"
	"slices"
	"time"

	"github.com/jackc/pgx/v5/pgtype"
	openapi_types "github.com/oapi-codegen/runtime/types"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/billing"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
)

type billableRow struct {
	db.ListBillableRowsRow

	serviceDate   pgtype.Date
	qtyHundredths int64
	amount        int64
}

func toBillableRow(item db.ListBillableRowsRow, location *time.Location) billableRow {
	line := billing.BilledLine(item.Pricing, item.StartAt.Time, item.EndAt.Time, item.BillingStepMinutes, item.Price, location)

	return billableRow{
		ListBillableRowsRow: item,
		serviceDate:         db.LocalDate(item.StartAt.Time, location),
		qtyHundredths:       line.QtyHundredths,
		amount:              line.Gross - item.Discount,
	}
}

func (h *Handlers) listBillableRows(ctx context.Context, queries *db.Queries, params db.ListBillableRowsParams) ([]billableRow, error) {
	items, err := queries.ListBillableRows(ctx, params)
	if err != nil {
		return nil, fmt.Errorf("list billable rows: %w", apperr.FromDB(err))
	}

	rows := make([]billableRow, 0, len(items))
	for _, item := range items {
		rows = append(rows, toBillableRow(item, h.location))
	}

	return rows, nil
}

func (h *Handlers) ListBillableCustomers(ctx context.Context, _ api.ListBillableCustomersRequestObject) (api.ListBillableCustomersResponseObject, error) {
	rows, err := h.listBillableRows(ctx, h.queries, db.ListBillableRowsParams{EveryAppointment: true})
	if err != nil {
		return nil, err
	}

	runs := splitRuns(rows, sameCustomer)
	items := make([]api.BillableCustomer, 0, len(runs))
	for _, run := range runs {
		items = append(items, h.toBillableCustomer(run))
	}

	return api.ListBillableCustomers200JSONResponse(api.BillableCustomerList{Items: items}), nil
}

func (h *Handlers) ListBillableAppointments(ctx context.Context, request api.ListBillableAppointmentsRequestObject) (api.ListBillableAppointmentsResponseObject, error) {
	if _, err := h.queries.GetCustomer(ctx, request.CustomerId); err != nil {
		return nil, fmt.Errorf("get customer: %w", apperr.FromDB(err))
	}

	rows, err := h.listBillableRows(ctx, h.queries, db.ListBillableRowsParams{
		CustomerID:       db.NullUUIDFromPtr(&request.CustomerId),
		EveryAppointment: true,
	})
	if err != nil {
		return nil, err
	}

	runs := splitRuns(rows, sameAppointment)
	items := make([]api.BillableAppointment, 0, len(runs))
	for _, run := range runs {
		items = append(items, h.toBillableAppointment(run))
	}

	return api.ListBillableAppointments200JSONResponse(api.BillableAppointmentList{Items: items}), nil
}

func (h *Handlers) toBillableCustomer(rows []billableRow) api.BillableCustomer {
	first, last := rows[0], rows[len(rows)-1]
	customer := api.BillableCustomer{
		CustomerId:       first.CustomerID,
		CustomerName:     first.CustomerName,
		DogNames:         distinctDogNames(rows),
		AppointmentCount: len(splitRuns(rows, sameAppointment)),
		FirstServiceDate: openapi_types.Date{Time: first.serviceDate.Time},
		LastServiceDate:  openapi_types.Date{Time: last.serviceDate.Time},
	}
	if total := h.shownTotal(rows); total.Currency == h.currency {
		customer.Total = &total
	}

	return customer
}

func (h *Handlers) toBillableAppointment(rows []billableRow) api.BillableAppointment {
	first := rows[0]
	names := make([]string, 0, len(rows))
	for _, row := range rows {
		names = append(names, row.DogName)
	}

	return api.BillableAppointment{
		AppointmentId: first.AppointmentID,
		StartAt:       first.StartAt.Time,
		EndAt:         first.EndAt.Time,
		ServiceDate:   openapi_types.Date{Time: first.serviceDate.Time},
		ServiceName:   first.ServiceName,
		DogNames:      names,
		Amount:        h.shownTotal(rows),
	}
}

func (h *Handlers) shownTotal(rows []billableRow) api.Money {
	total := api.Money{Currency: h.currency}
	for _, row := range rows {
		total.AmountMinor += max(row.amount, 0)
		if row.Currency != h.currency {
			total.Currency = row.Currency
		}
	}

	return total
}

func distinctDogNames(rows []billableRow) []string {
	dogs := slices.Clone(rows)
	slices.SortFunc(dogs, func(a, b billableRow) int { return cmp.Compare(a.DogNameRank, b.DogNameRank) })
	dogs = slices.CompactFunc(dogs, func(a, b billableRow) bool { return a.DogID == b.DogID })

	names := make([]string, 0, len(dogs))
	for _, dog := range dogs {
		names = append(names, dog.DogName)
	}

	return names
}

func sameCustomer(a, b billableRow) bool { return a.CustomerID == b.CustomerID }

func sameAppointment(a, b billableRow) bool { return a.AppointmentID == b.AppointmentID }

func splitRuns(rows []billableRow, same func(a, b billableRow) bool) [][]billableRow {
	var runs [][]billableRow
	start := 0
	for end := 1; end <= len(rows); end++ {
		if end == len(rows) || !same(rows[start], rows[end]) {
			runs = append(runs, rows[start:end])
			start = end
		}
	}

	return runs
}
