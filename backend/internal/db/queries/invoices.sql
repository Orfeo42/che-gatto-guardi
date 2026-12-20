-- name: LockBillableAppointments :many
SELECT appointments.id
FROM appointments
WHERE appointments.status = 'done'
  AND appointments.start_at >= @from_at
  AND appointments.start_at < @to_at
  AND appointments.id IN (SELECT appointment_dogs.appointment_id FROM appointment_dogs WHERE appointment_dogs.customer_id = @customer_id)
ORDER BY appointments.id
FOR UPDATE;

-- name: ListBillableRows :many
SELECT appointments.id AS appointment_id, appointments.start_at, appointments.end_at, appointments.service_id,
  appointment_dogs.dog_id, appointment_dogs.price_override, appointment_dogs.discount, appointment_dogs.currency,
  services.name AS service_name, services.pricing, services.billing_step_minutes
FROM appointments
JOIN appointment_dogs ON appointment_dogs.appointment_id = appointments.id
JOIN services ON services.id = appointments.service_id
WHERE appointments.status = 'done'
  AND appointment_dogs.customer_id = @customer_id
  AND appointments.start_at >= @from_at
  AND appointments.start_at < @to_at
  AND NOT EXISTS (
    SELECT 1 FROM invoice_rows
    WHERE invoice_rows.appointment_id = appointment_dogs.appointment_id AND invoice_rows.dog_id = appointment_dogs.dog_id
  )
ORDER BY appointments.start_at, appointments.id, appointment_dogs.stop_order;

-- name: GetDogPriceOn :one
SELECT amount, currency FROM dog_prices
WHERE dog_id = @dog_id AND service_id = @service_id AND valid_from <= @on_date
ORDER BY valid_from DESC
LIMIT 1;

-- name: CreateInvoice :one
INSERT INTO invoices (customer_id, period_from, period_to, subtotal, total, currency)
VALUES (@customer_id, @period_from, @period_to, @subtotal, @total, @currency)
RETURNING *;

-- name: CreateInvoiceRow :exec
INSERT INTO invoice_rows (invoice_id, customer_id, appointment_id, dog_id, service_date, service_name, pricing, qty, unit_price, price_source, discount, amount, currency)
VALUES (@invoice_id, @customer_id, @appointment_id, @dog_id, @service_date, @service_name, @pricing, @qty, @unit_price, @price_source, @discount, @amount, @currency);

-- name: GetInvoice :one
SELECT * FROM invoices WHERE id = @id;

-- name: LockInvoice :one
SELECT * FROM invoices WHERE id = @id FOR UPDATE;

-- name: ListInvoiceRows :many
SELECT id, invoice_id, customer_id, appointment_id, dog_id, service_date, service_name, pricing,
  qty::text AS qty, unit_price, price_source, discount, amount, currency
FROM invoice_rows
WHERE invoice_id = ANY(@invoice_ids::uuid[])
ORDER BY invoice_id, service_date, appointment_id, id;

-- name: UpdateInvoiceRowDiscount :exec
UPDATE invoice_rows SET discount = @discount, amount = @amount
WHERE id = @id AND invoice_id = @invoice_id;

-- name: DeleteInvoiceRow :exec
DELETE FROM invoice_rows WHERE id = @id AND invoice_id = @invoice_id;

-- name: UpdateInvoiceTotals :one
UPDATE invoices
SET subtotal = @subtotal,
  discount_kind = sqlc.narg(discount_kind)::discount_kind,
  discount_value = sqlc.narg(discount_value)::bigint,
  discount_reason = sqlc.narg(discount_reason)::text,
  total = @total
WHERE id = @id
RETURNING *;

-- name: SendDraftInvoice :one
UPDATE invoices SET status = 'sent', sent_at = now()
WHERE id = @id AND status = 'draft'
RETURNING *;

-- name: PaySentInvoice :one
UPDATE invoices SET status = 'paid', paid_at = now()
WHERE id = @id AND status = 'sent'
RETURNING *;

-- name: DeleteDraftInvoice :execrows
DELETE FROM invoices WHERE id = @id AND status = 'draft';

-- name: ListInvoices :many
SELECT * FROM invoices
WHERE (sqlc.narg(customer_id)::uuid IS NULL OR customer_id = sqlc.narg(customer_id)::uuid)
  AND (sqlc.narg(status)::invoice_status IS NULL OR status = sqlc.narg(status)::invoice_status)
ORDER BY created_at DESC, id DESC
LIMIT @page_limit OFFSET @page_offset;

-- name: CountInvoices :one
SELECT count(*) FROM invoices
WHERE (sqlc.narg(customer_id)::uuid IS NULL OR customer_id = sqlc.narg(customer_id)::uuid)
  AND (sqlc.narg(status)::invoice_status IS NULL OR status = sqlc.narg(status)::invoice_status);
