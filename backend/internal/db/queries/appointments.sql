-- name: CreateAppointment :one
INSERT INTO appointments (start_at, end_at, service_id, user_id)
VALUES (@start_at, @end_at, @service_id, @user_id)
RETURNING *;

-- name: GetAppointment :one
SELECT * FROM appointments WHERE id = @id;

-- name: UpdateScheduledAppointment :one
UPDATE appointments
SET start_at = @start_at, end_at = @end_at, service_id = @service_id, user_id = @user_id,
  overdue_notified_at = NULL, overdue_reminded_at = NULL
WHERE id = @id AND status = 'scheduled'
RETURNING *;

-- name: CancelScheduledAppointment :one
UPDATE appointments
SET status = 'cancelled'
WHERE id = @id AND status = 'scheduled'
RETURNING *;

-- name: MarkScheduledAppointmentDone :one
UPDATE appointments
SET status = 'done', done_at = now(), done_by = @done_by
WHERE id = @id AND status = 'scheduled' AND start_at <= now()
RETURNING *;

-- name: MarkScheduledAppointmentNoShow :one
UPDATE appointments
SET status = 'no_show'
WHERE id = @id AND status = 'scheduled' AND start_at <= now()
RETURNING *;

-- name: LockAppointment :one
SELECT * FROM appointments WHERE id = @id FOR UPDATE;

-- name: ReopenAppointment :one
UPDATE appointments
SET status = 'scheduled', done_at = NULL, done_by = NULL, overdue_notified_at = NULL, overdue_reminded_at = NULL
WHERE appointments.id = @id
  AND appointments.status <> 'scheduled'
  AND NOT EXISTS (SELECT 1 FROM invoice_rows WHERE invoice_rows.appointment_id = appointments.id)
RETURNING *;

-- name: SetCalendarSynced :one
UPDATE appointments
SET calendar_sync_status = 'synced', calendar_event_id = COALESCE(sqlc.narg(calendar_event_id)::text, calendar_event_id)
WHERE id = @id
RETURNING *;

-- name: SetCalendarEventDeleted :one
UPDATE appointments
SET calendar_sync_status = 'synced', calendar_event_id = NULL
WHERE id = @id
RETURNING *;

-- name: SetCalendarError :one
UPDATE appointments
SET calendar_sync_status = 'error'
WHERE id = @id
RETURNING *;

-- name: GetServiceName :one
SELECT name FROM services WHERE id = @id;

-- name: CreateAppointmentDog :exec
INSERT INTO appointment_dogs (appointment_id, customer_id, dog_id, address_id, stop_order, price, price_source, pricing, billing_step_minutes, discount, currency)
VALUES (@appointment_id, @customer_id, @dog_id, @address_id, @stop_order, @price, @price_source, @pricing, @billing_step_minutes, @discount, @currency);

-- name: DeleteAppointmentDogs :exec
DELETE FROM appointment_dogs WHERE appointment_id = @appointment_id;

-- name: GetDefaultCustomerAddress :one
SELECT * FROM customer_addresses WHERE customer_id = @customer_id AND is_default;

-- name: ListAppointmentDogs :many
SELECT sqlc.embed(appointment_dogs), sqlc.embed(customer_addresses),
  dogs.name AS dog_name, customers.name AS customer_name
FROM appointment_dogs
JOIN customer_addresses ON customer_addresses.id = appointment_dogs.address_id
JOIN dogs ON dogs.id = appointment_dogs.dog_id
JOIN customers ON customers.id = appointment_dogs.customer_id
WHERE appointment_dogs.appointment_id = ANY(@appointment_ids::uuid[])
ORDER BY appointment_dogs.appointment_id, appointment_dogs.stop_order;

-- name: ListAppointments :many
SELECT * FROM appointments
WHERE (sqlc.narg(from_at)::timestamptz IS NULL OR end_at >= sqlc.narg(from_at)::timestamptz)
  AND (sqlc.narg(to_at)::timestamptz IS NULL OR start_at <= sqlc.narg(to_at)::timestamptz)
  AND (sqlc.narg(user_id)::uuid IS NULL OR user_id = sqlc.narg(user_id)::uuid)
  AND (sqlc.narg(status)::appointment_status IS NULL OR status = sqlc.narg(status)::appointment_status)
  AND (sqlc.narg(customer_id)::uuid IS NULL OR EXISTS (
    SELECT 1 FROM appointment_dogs
    WHERE appointment_dogs.appointment_id = appointments.id AND appointment_dogs.customer_id = sqlc.narg(customer_id)::uuid
  ))
ORDER BY start_at, id
LIMIT @page_limit OFFSET @page_offset;

-- name: CountAppointments :one
SELECT count(*) FROM appointments
WHERE (sqlc.narg(from_at)::timestamptz IS NULL OR end_at >= sqlc.narg(from_at)::timestamptz)
  AND (sqlc.narg(to_at)::timestamptz IS NULL OR start_at <= sqlc.narg(to_at)::timestamptz)
  AND (sqlc.narg(user_id)::uuid IS NULL OR user_id = sqlc.narg(user_id)::uuid)
  AND (sqlc.narg(status)::appointment_status IS NULL OR status = sqlc.narg(status)::appointment_status)
  AND (sqlc.narg(customer_id)::uuid IS NULL OR EXISTS (
    SELECT 1 FROM appointment_dogs
    WHERE appointment_dogs.appointment_id = appointments.id AND appointment_dogs.customer_id = sqlc.narg(customer_id)::uuid
  ));

-- name: ClaimOverdueAppointments :many
UPDATE appointments
SET overdue_notified_at = now()
WHERE id IN (
  SELECT candidates.id FROM appointments AS candidates
  WHERE candidates.status = 'scheduled' AND candidates.end_at < now() AND candidates.overdue_notified_at IS NULL
  ORDER BY candidates.end_at
  LIMIT @batch_size
  FOR UPDATE SKIP LOCKED
)
AND overdue_notified_at IS NULL
RETURNING id, user_id, overdue_notified_at;

-- name: ReleaseOverdueClaim :execrows
UPDATE appointments
SET overdue_notified_at = NULL
WHERE id = @id AND overdue_notified_at = @claimed_at;

-- name: ClaimOverdueReminders :many
UPDATE appointments
SET overdue_reminded_at = now()
WHERE id IN (
  SELECT candidates.id FROM appointments AS candidates
  WHERE candidates.status = 'scheduled'
    AND candidates.overdue_notified_at <= now() - make_interval(secs => @delay_seconds::float8)
    AND candidates.overdue_reminded_at IS NULL
  ORDER BY candidates.overdue_notified_at
  LIMIT @batch_size
  FOR UPDATE SKIP LOCKED
)
AND overdue_reminded_at IS NULL
RETURNING id, user_id, overdue_reminded_at;

-- name: ReleaseReminderClaim :execrows
UPDATE appointments
SET overdue_reminded_at = NULL
WHERE id = @id AND overdue_reminded_at = @claimed_at;

-- name: GetOverdueAppointment :one
SELECT appointments.id, appointments.start_at, appointments.end_at, services.name AS service_name,
  ARRAY(
    SELECT dogs.name FROM appointment_dogs
    JOIN dogs ON dogs.id = appointment_dogs.dog_id
    WHERE appointment_dogs.appointment_id = appointments.id
    ORDER BY appointment_dogs.stop_order
  )::text[] AS dog_names
FROM appointments
JOIN services ON services.id = appointments.service_id
WHERE appointments.id = @id AND appointments.user_id = @user_id
  AND appointments.status = 'scheduled' AND appointments.end_at < now();
