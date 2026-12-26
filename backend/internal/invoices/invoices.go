package invoices

import (
	"context"
	"errors"
	"fmt"
	"math/big"
	"slices"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgtype"
	"github.com/jackc/pgx/v5/pgxpool"
	openapi_types "github.com/oapi-codegen/runtime/types"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/api"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
)

const quantityExponent = -2

type Handlers struct {
	pool     *pgxpool.Pool
	queries  *db.Queries
	currency string
	location *time.Location
}

func NewHandlers(pool *pgxpool.Pool, currency string, location *time.Location) *Handlers {
	return &Handlers{pool: pool, queries: db.New(pool), currency: currency, location: location}
}

func (h *Handlers) ListInvoices(ctx context.Context, request api.ListInvoicesRequestObject) (api.ListInvoicesResponseObject, error) {
	params := request.Params
	var status db.NullInvoiceStatus
	if params.Status != nil {
		status = db.NullInvoiceStatus{InvoiceStatus: db.InvoiceStatus(*params.Status), Valid: true}
	}
	customerID := db.NullUUIDFromPtr(params.CustomerId)

	invoices, err := h.queries.ListInvoices(ctx, db.ListInvoicesParams{
		CustomerID: customerID,
		Status:     status,
		PageOffset: int32(*params.Offset),
		PageLimit:  int32(*params.Limit),
	})
	if err != nil {
		return nil, fmt.Errorf("list invoices: %w", apperr.FromDB(err))
	}

	total, err := h.queries.CountInvoices(ctx, db.CountInvoicesParams{CustomerID: customerID, Status: status})
	if err != nil {
		return nil, fmt.Errorf("count invoices: %w", apperr.FromDB(err))
	}

	ids := make([]uuid.UUID, 0, len(invoices))
	for _, invoice := range invoices {
		ids = append(ids, invoice.ID)
	}
	rows, err := h.queries.ListInvoiceRows(ctx, ids)
	if err != nil {
		return nil, fmt.Errorf("list invoice rows: %w", apperr.FromDB(err))
	}
	rowsByInvoice := make(map[uuid.UUID][]db.ListInvoiceRowsRow, len(invoices))
	for _, row := range rows {
		rowsByInvoice[row.InvoiceID] = append(rowsByInvoice[row.InvoiceID], row)
	}

	items := make([]api.Invoice, 0, len(invoices))
	for _, invoice := range invoices {
		item, mapErr := toInvoice(invoice, rowsByInvoice[invoice.ID])
		if mapErr != nil {
			return nil, mapErr
		}
		items = append(items, item)
	}

	return api.ListInvoices200JSONResponse(api.InvoiceList{Items: items, Total: int(total)}), nil
}

func (h *Handlers) GenerateInvoice(ctx context.Context, request api.GenerateInvoiceRequestObject) (api.GenerateInvoiceResponseObject, error) {
	body := request.Body

	tx, err := h.pool.Begin(ctx)
	if err != nil {
		return nil, fmt.Errorf("begin transaction: %w", err)
	}
	defer func() { _ = tx.Rollback(ctx) }()
	queries := db.New(tx)

	if _, err = queries.GetCustomer(ctx, body.CustomerId); err != nil {
		return nil, fmt.Errorf("get customer: %w", apperr.FromDB(err))
	}

	billable, err := h.lockSelectedRows(ctx, queries, body.CustomerId, body.AppointmentIds)
	if err != nil {
		return nil, err
	}
	if err = h.requireInvoiceCurrency(billable, body.ExpectedTotal); err != nil {
		return nil, err
	}
	rows, subtotal, err := h.toInvoiceRows(billable)
	if err != nil {
		return nil, err
	}
	if subtotal != body.ExpectedTotal.AmountMinor {
		return nil, fmt.Errorf("the total differs from the expected one: %w", apperr.With(apperr.ReasonInvoiceTotalChanged, apperr.ErrConflict))
	}

	invoice, err := queries.CreateInvoice(ctx, db.CreateInvoiceParams{
		CustomerID: body.CustomerId,
		PeriodFrom: billable[0].serviceDate,
		PeriodTo:   billable[len(billable)-1].serviceDate,
		Subtotal:   subtotal,
		Total:      subtotal,
		Currency:   h.currency,
	})
	if err != nil {
		return nil, fmt.Errorf("create invoice: %w", apperr.FromDB(err))
	}
	for _, row := range rows {
		row.InvoiceID = invoice.ID
		if err = queries.CreateInvoiceRow(ctx, row); err != nil {
			return nil, fmt.Errorf("create invoice row: %w", apperr.FromDB(err))
		}
	}

	response, err := loadInvoice(ctx, queries, invoice)
	if err != nil {
		return nil, err
	}
	if err = tx.Commit(ctx); err != nil {
		return nil, fmt.Errorf("commit transaction: %w", err)
	}

	return api.GenerateInvoice201JSONResponse(response), nil
}

func (h *Handlers) lockSelectedRows(ctx context.Context, queries *db.Queries, customerID uuid.UUID, appointmentIDs []uuid.UUID) ([]billableRow, error) {
	if _, err := queries.LockAppointmentsForBilling(ctx, appointmentIDs); err != nil {
		return nil, fmt.Errorf("lock appointments: %w", apperr.FromDB(err))
	}

	rows, err := h.listBillableRows(ctx, queries, db.ListBillableRowsParams{
		CustomerID:     db.NullUUIDFromPtr(&customerID),
		AppointmentIds: appointmentIDs,
	})
	if err != nil {
		return nil, err
	}

	found := make(map[uuid.UUID]bool, len(rows))
	for _, row := range rows {
		found[row.AppointmentID] = true
	}
	if len(rows) == 0 || slices.ContainsFunc(appointmentIDs, func(id uuid.UUID) bool { return !found[id] }) {
		return nil, fmt.Errorf("a selected appointment is not billable: %w", apperr.With(apperr.ReasonAppointmentNotBillable, apperr.ErrConflict))
	}

	return rows, nil
}

func (h *Handlers) requireInvoiceCurrency(billable []billableRow, expected api.Money) error {
	foreignRow := slices.ContainsFunc(billable, func(row billableRow) bool { return row.Currency != h.currency })
	if foreignRow || expected.Currency != h.currency {
		return fmt.Errorf("a currency differs from the invoice currency: %w", apperr.With(apperr.ReasonCurrencyMismatch, apperr.ErrInvalid))
	}

	return nil
}

func (h *Handlers) toInvoiceRows(billable []billableRow) ([]db.CreateInvoiceRowParams, int64, error) {
	rows := make([]db.CreateInvoiceRowParams, 0, len(billable))
	var subtotal int64
	for _, item := range billable {
		if item.amount < 0 {
			return nil, 0, fmt.Errorf("row discount exceeds the row amount: %w", apperr.With(apperr.ReasonDiscountExceedsAmount, apperr.ErrInvalid))
		}
		subtotal += item.amount

		rows = append(rows, db.CreateInvoiceRowParams{
			CustomerID:    item.CustomerID,
			AppointmentID: item.AppointmentID,
			DogID:         item.DogID,
			ServiceDate:   item.serviceDate,
			ServiceName:   item.ServiceName,
			Pricing:       item.Pricing,
			Qty:           pgtype.Numeric{Int: big.NewInt(item.qtyHundredths), Exp: quantityExponent, Valid: true},
			UnitPrice:     item.Price,
			PriceSource:   item.PriceSource,
			Discount:      item.Discount,
			Amount:        item.amount,
			Currency:      h.currency,
		})
	}

	return rows, subtotal, nil
}

func (h *Handlers) GetInvoice(ctx context.Context, request api.GetInvoiceRequestObject) (api.GetInvoiceResponseObject, error) {
	invoice, err := h.queries.GetInvoice(ctx, request.InvoiceId)
	if err != nil {
		return nil, fmt.Errorf("get invoice: %w", apperr.FromDB(err))
	}

	response, err := loadInvoice(ctx, h.queries, invoice)
	if err != nil {
		return nil, err
	}

	return api.GetInvoice200JSONResponse(response), nil
}

func (h *Handlers) UpdateInvoice(ctx context.Context, request api.UpdateInvoiceRequestObject) (api.UpdateInvoiceResponseObject, error) {
	body := request.Body

	tx, err := h.pool.Begin(ctx)
	if err != nil {
		return nil, fmt.Errorf("begin transaction: %w", err)
	}
	defer func() { _ = tx.Rollback(ctx) }()
	queries := db.New(tx)

	invoice, err := queries.LockInvoice(ctx, request.InvoiceId)
	if err != nil {
		return nil, fmt.Errorf("lock invoice: %w", apperr.FromDB(err))
	}
	if invoice.Status != db.InvoiceStatusDraft {
		return nil, fmt.Errorf("invoice is not a draft: %w", apperr.With(apperr.ReasonInvoiceNotDraft, apperr.ErrConflict))
	}

	rows, err := queries.ListInvoiceRows(ctx, []uuid.UUID{invoice.ID})
	if err != nil {
		return nil, fmt.Errorf("list invoice rows: %w", apperr.FromDB(err))
	}

	if body.RowDiscounts != nil {
		for _, input := range *body.RowDiscounts {
			index := slices.IndexFunc(rows, func(row db.ListInvoiceRowsRow) bool { return row.ID == input.RowId })
			if index < 0 {
				return nil, fmt.Errorf("invoice row not found: %w", apperr.With(apperr.ReasonNotFound, apperr.ErrNotFound))
			}
			if input.Discount.Currency != invoice.Currency {
				return nil, fmt.Errorf("row discount currency: %w", apperr.With(apperr.ReasonCurrencyMismatch, apperr.ErrInvalid))
			}
			gross := rows[index].Amount + rows[index].Discount
			if input.Discount.AmountMinor > gross {
				return nil, fmt.Errorf("row discount exceeds the row amount: %w", apperr.With(apperr.ReasonDiscountExceedsAmount, apperr.ErrInvalid))
			}
			rows[index].Discount = input.Discount.AmountMinor
			rows[index].Amount = gross - input.Discount.AmountMinor
			if err = queries.UpdateInvoiceRowDiscount(ctx, db.UpdateInvoiceRowDiscountParams{
				ID:        rows[index].ID,
				InvoiceID: invoice.ID,
				Discount:  rows[index].Discount,
				Amount:    rows[index].Amount,
			}); err != nil {
				return nil, fmt.Errorf("update invoice row discount: %w", apperr.FromDB(err))
			}
		}
	}

	var subtotal int64
	for _, row := range rows {
		subtotal += row.Amount
	}

	kind := invoice.DiscountKind
	value := invoice.DiscountValue
	reason := invoice.DiscountReason
	if body.Discount != nil {
		kind = db.NullDiscountKind{}
		value = pgtype.Int8{}
		discriminator, discErr := body.Discount.Discriminator()
		if discErr != nil {
			return nil, fmt.Errorf("discount kind: %w", apperr.With(apperr.ReasonInvalid, errors.Join(apperr.ErrInvalid, discErr)))
		}
		switch discriminator {
		case string(api.Percent):
			percent, asErr := body.Discount.AsPercentDiscount()
			if asErr != nil {
				return nil, fmt.Errorf("percent discount: %w", apperr.With(apperr.ReasonInvalid, errors.Join(apperr.ErrInvalid, asErr)))
			}
			if percent.BasisPoints < 0 || int64(percent.BasisPoints) > basisPointsScale {
				return nil, fmt.Errorf("percent discount out of range: %w", apperr.With(apperr.ReasonInvalid, apperr.ErrInvalid))
			}
			if percent.BasisPoints > 0 {
				kind = db.NullDiscountKind{DiscountKind: db.DiscountKindPercent, Valid: true}
				value = pgtype.Int8{Int64: int64(percent.BasisPoints), Valid: true}
			}
		case string(api.Amount):
			amount, asErr := body.Discount.AsAmountDiscount()
			if asErr != nil {
				return nil, fmt.Errorf("amount discount: %w", apperr.With(apperr.ReasonInvalid, errors.Join(apperr.ErrInvalid, asErr)))
			}
			if amount.Amount.Currency != invoice.Currency {
				return nil, fmt.Errorf("amount discount currency: %w", apperr.With(apperr.ReasonCurrencyMismatch, apperr.ErrInvalid))
			}
			if amount.Amount.AmountMinor < 0 {
				return nil, fmt.Errorf("amount discount: %w", apperr.With(apperr.ReasonInvalid, apperr.ErrInvalid))
			}
			if amount.Amount.AmountMinor > 0 {
				kind = db.NullDiscountKind{DiscountKind: db.DiscountKindAmount, Valid: true}
				value = pgtype.Int8{Int64: amount.Amount.AmountMinor, Valid: true}
			}
		default:
			return nil, fmt.Errorf("unknown discount kind: %w", apperr.With(apperr.ReasonInvalid, apperr.ErrInvalid))
		}
	}
	if body.DiscountReason != nil {
		text := strings.TrimSpace(*body.DiscountReason)
		if text != "" && !kind.Valid {
			return nil, fmt.Errorf("discount reason without a discount: %w", apperr.With(apperr.ReasonDiscountReasonWithoutDiscount, apperr.ErrInvalid))
		}
		reason = pgtype.Text{String: text, Valid: text != ""}
	}
	if !kind.Valid {
		reason = pgtype.Text{}
	}

	discount, err := discountAmount(kind, value.Int64, subtotal)
	if err != nil {
		return nil, err
	}

	updated, err := queries.UpdateInvoiceTotals(ctx, db.UpdateInvoiceTotalsParams{
		ID:             invoice.ID,
		Subtotal:       subtotal,
		DiscountKind:   kind,
		DiscountValue:  value,
		DiscountReason: reason,
		Total:          subtotal - discount,
	})
	if err != nil {
		return nil, fmt.Errorf("update invoice totals: %w", apperr.FromDB(err))
	}

	response, err := loadInvoice(ctx, queries, updated)
	if err != nil {
		return nil, err
	}
	if err = tx.Commit(ctx); err != nil {
		return nil, fmt.Errorf("commit transaction: %w", err)
	}

	return api.UpdateInvoice200JSONResponse(response), nil
}

func (h *Handlers) DeleteInvoice(ctx context.Context, request api.DeleteInvoiceRequestObject) (api.DeleteInvoiceResponseObject, error) {
	deleted, err := h.queries.DeleteDraftInvoice(ctx, request.InvoiceId)
	if err != nil {
		return nil, fmt.Errorf("delete draft invoice: %w", apperr.FromDB(err))
	}
	if deleted == 0 {
		return nil, h.missingOrConflict(ctx, request.InvoiceId, apperr.ReasonInvoiceNotDraft)
	}

	return api.DeleteInvoice204Response{}, nil
}

func (h *Handlers) DeleteInvoiceRow(ctx context.Context, request api.DeleteInvoiceRowRequestObject) (api.DeleteInvoiceRowResponseObject, error) {
	tx, err := h.pool.Begin(ctx)
	if err != nil {
		return nil, fmt.Errorf("begin transaction: %w", err)
	}
	defer func() { _ = tx.Rollback(ctx) }()
	queries := db.New(tx)

	invoice, err := queries.LockInvoice(ctx, request.InvoiceId)
	if err != nil {
		return nil, fmt.Errorf("lock invoice: %w", apperr.FromDB(err))
	}
	if invoice.Status != db.InvoiceStatusDraft {
		return nil, fmt.Errorf("invoice is not a draft: %w", apperr.With(apperr.ReasonInvoiceNotDraft, apperr.ErrConflict))
	}

	rows, err := queries.ListInvoiceRows(ctx, []uuid.UUID{invoice.ID})
	if err != nil {
		return nil, fmt.Errorf("list invoice rows: %w", apperr.FromDB(err))
	}
	index := slices.IndexFunc(rows, func(row db.ListInvoiceRowsRow) bool { return row.ID == request.RowId })
	if index < 0 {
		return nil, fmt.Errorf("invoice row not found: %w", apperr.With(apperr.ReasonNotFound, apperr.ErrNotFound))
	}
	if len(rows) == 1 {
		return nil, fmt.Errorf("the last row cannot be removed: %w", apperr.With(apperr.ReasonLastInvoiceRow, apperr.ErrConflict))
	}

	remaining := slices.Delete(rows, index, index+1)
	var subtotal int64
	for _, row := range remaining {
		subtotal += row.Amount
	}
	discount, err := discountAmount(invoice.DiscountKind, invoice.DiscountValue.Int64, subtotal)
	if err != nil {
		return nil, err
	}

	if err = queries.DeleteInvoiceRow(ctx, db.DeleteInvoiceRowParams{ID: request.RowId, InvoiceID: invoice.ID}); err != nil {
		return nil, fmt.Errorf("delete invoice row: %w", apperr.FromDB(err))
	}
	if err = queries.UpdateInvoicePeriod(ctx, db.UpdateInvoicePeriodParams{
		ID:         invoice.ID,
		PeriodFrom: remaining[0].ServiceDate,
		PeriodTo:   remaining[len(remaining)-1].ServiceDate,
	}); err != nil {
		return nil, fmt.Errorf("update invoice period: %w", apperr.FromDB(err))
	}
	updated, err := queries.UpdateInvoiceTotals(ctx, db.UpdateInvoiceTotalsParams{
		ID:             invoice.ID,
		Subtotal:       subtotal,
		DiscountKind:   invoice.DiscountKind,
		DiscountValue:  invoice.DiscountValue,
		DiscountReason: invoice.DiscountReason,
		Total:          subtotal - discount,
	})
	if err != nil {
		return nil, fmt.Errorf("update invoice totals: %w", apperr.FromDB(err))
	}

	response, err := loadInvoice(ctx, queries, updated)
	if err != nil {
		return nil, err
	}
	if err = tx.Commit(ctx); err != nil {
		return nil, fmt.Errorf("commit transaction: %w", err)
	}

	return api.DeleteInvoiceRow200JSONResponse(response), nil
}

func (h *Handlers) SendInvoice(ctx context.Context, request api.SendInvoiceRequestObject) (api.SendInvoiceResponseObject, error) {
	invoice, err := h.queries.SendDraftInvoice(ctx, request.InvoiceId)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, h.missingOrConflict(ctx, request.InvoiceId, apperr.ReasonInvoiceNotDraft)
	}
	if err != nil {
		return nil, fmt.Errorf("send invoice: %w", apperr.FromDB(err))
	}

	response, err := loadInvoice(ctx, h.queries, invoice)
	if err != nil {
		return nil, err
	}

	return api.SendInvoice200JSONResponse(response), nil
}

func (h *Handlers) PayInvoice(ctx context.Context, request api.PayInvoiceRequestObject) (api.PayInvoiceResponseObject, error) {
	invoice, err := h.queries.PaySentInvoice(ctx, request.InvoiceId)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, h.missingOrConflict(ctx, request.InvoiceId, apperr.ReasonInvoiceNotSent)
	}
	if err != nil {
		return nil, fmt.Errorf("pay invoice: %w", apperr.FromDB(err))
	}

	response, err := loadInvoice(ctx, h.queries, invoice)
	if err != nil {
		return nil, err
	}

	return api.PayInvoice200JSONResponse(response), nil
}

func (h *Handlers) missingOrConflict(ctx context.Context, id uuid.UUID, reason apperr.Reason) error {
	if _, err := h.queries.GetInvoice(ctx, id); err != nil {
		return fmt.Errorf("get invoice: %w", apperr.FromDB(err))
	}

	return fmt.Errorf("invoice state does not allow the change: %w", apperr.With(reason, apperr.ErrConflict))
}

func loadInvoice(ctx context.Context, queries *db.Queries, invoice db.Invoice) (api.Invoice, error) {
	rows, err := queries.ListInvoiceRows(ctx, []uuid.UUID{invoice.ID})
	if err != nil {
		return api.Invoice{}, fmt.Errorf("list invoice rows: %w", apperr.FromDB(err))
	}

	return toInvoice(invoice, rows)
}

func toInvoice(invoice db.Invoice, rows []db.ListInvoiceRowsRow) (api.Invoice, error) {
	items := make([]api.InvoiceRow, 0, len(rows))
	for _, row := range rows {
		item := api.InvoiceRow{
			Id:            row.ID,
			AppointmentId: row.AppointmentID,
			DogId:         row.DogID,
			ServiceDate:   openapi_types.Date{Time: row.ServiceDate.Time},
			ServiceName:   row.ServiceName,
			Pricing:       api.ServicePricing(row.Pricing),
			Qty:           row.Qty,
			UnitPrice:     api.Money{AmountMinor: row.UnitPrice, Currency: row.Currency},
			PriceSource:   api.PriceSource(row.PriceSource),
			Amount:        api.Money{AmountMinor: row.Amount, Currency: row.Currency},
		}
		if row.Discount > 0 {
			item.Discount = &api.Money{AmountMinor: row.Discount, Currency: row.Currency}
		}
		items = append(items, item)
	}

	result := api.Invoice{
		Id:         invoice.ID,
		CustomerId: invoice.CustomerID,
		PeriodFrom: openapi_types.Date{Time: invoice.PeriodFrom.Time},
		PeriodTo:   openapi_types.Date{Time: invoice.PeriodTo.Time},
		Subtotal:   api.Money{AmountMinor: invoice.Subtotal, Currency: invoice.Currency},
		Total:      api.Money{AmountMinor: invoice.Total, Currency: invoice.Currency},
		Status:     api.InvoiceStatus(invoice.Status),
		CreatedAt:  invoice.CreatedAt.Time,
		Rows:       items,
	}
	result.DiscountReason = db.PtrFromText(invoice.DiscountReason)
	if invoice.SentAt.Valid {
		result.SentAt = &invoice.SentAt.Time
	}
	if invoice.PaidAt.Valid {
		result.PaidAt = &invoice.PaidAt.Time
	}
	if invoice.DiscountKind.Valid {
		var discount api.Discount
		var err error
		if invoice.DiscountKind.DiscountKind == db.DiscountKindPercent {
			err = discount.FromPercentDiscount(api.PercentDiscount{BasisPoints: int(invoice.DiscountValue.Int64), Kind: api.Percent})
		} else {
			err = discount.FromAmountDiscount(api.AmountDiscount{
				Amount: api.Money{AmountMinor: invoice.DiscountValue.Int64, Currency: invoice.Currency},
				Kind:   api.Amount,
			})
		}
		if err != nil {
			return api.Invoice{}, fmt.Errorf("map invoice discount: %w", err)
		}
		result.Discount = &discount
	}

	return result, nil
}
