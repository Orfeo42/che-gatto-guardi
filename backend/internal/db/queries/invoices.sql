-- name: LockAppointmentsForBilling :many
SELECT id FROM appointments
WHERE id = ANY(@appointment_ids::uuid[])
ORDER BY id
FOR UPDATE;

-- name: ListBillableRows :many
SELECT appointments.id AS appointment_id, appointments.start_at, appointments.end_at,
  appointment_dogs.customer_id, customers.name AS customer_name, appointment_dogs.dog_id, dogs.name AS dog_name,
  dense_rank() OVER (ORDER BY dogs.name, dogs.id) AS dog_name_rank,
  appointment_dogs.price, appointment_dogs.price_source, appointment_dogs.pricing, appointment_dogs.billing_step_minutes,
  appointment_dogs.discount, appointment_dogs.currency, services.name AS service_name
FROM appointments
JOIN appointment_dogs ON appointment_dogs.appointment_id = appointments.id
JOIN customers ON customers.id = appointment_dogs.customer_id
JOIN dogs ON dogs.id = appointment_dogs.dog_id
JOIN services ON services.id = appointments.service_id
WHERE appointments.status = 'done'
  AND (sqlc.narg(customer_id)::uuid IS NULL OR appointment_dogs.customer_id = sqlc.narg(customer_id)::uuid)
  AND (@every_appointment::boolean OR appointments.id = ANY(@appointment_ids::uuid[]))
  AND NOT EXISTS (
    SELECT 1 FROM invoice_rows
    WHERE invoice_rows.appointment_id = appointment_dogs.appointment_id AND invoice_rows.dog_id = appointment_dogs.dog_id
  )
ORDER BY customers.name, customers.id, appointments.start_at, appointments.id, appointment_dogs.stop_order;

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

-- name: UpdateInvoicePeriod :exec
UPDATE invoices SET period_from = @period_from, period_to = @period_to
WHERE id = @id;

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
