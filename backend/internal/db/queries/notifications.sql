-- name: LockDueNotification :one
-- Without appointment_id it picks the next appointment: those never tried first, so failing ones cannot hold them back.
SELECT appointments.id AS appointment_id, appointments.user_id, due.kind
FROM appointments
LEFT JOIN appointment_notifications AS overdue
  ON overdue.appointment_id = appointments.id AND overdue.kind = 'appointment_overdue'
CROSS JOIN LATERAL (
  SELECT (CASE
    WHEN overdue.delivered_at <= now() - make_interval(secs => @reminder_delay_seconds::float8) THEN 'appointment_reminder'
    ELSE 'appointment_overdue'
  END)::notification_kind AS kind
) AS due
LEFT JOIN appointment_notifications AS current
  ON current.appointment_id = appointments.id AND current.kind = due.kind
WHERE appointments.status = 'scheduled' AND appointments.end_at < now()
  AND (sqlc.narg(appointment_id)::uuid IS NULL OR appointments.id = sqlc.narg(appointment_id)::uuid)
  AND (current.id IS NULL OR (current.closed_at IS NULL AND current.next_attempt_at <= now()))
ORDER BY current.next_attempt_at NULLS FIRST, appointments.end_at, appointments.id
LIMIT 1
FOR UPDATE OF appointments SKIP LOCKED;

-- name: ClaimNotification :one
WITH claimed AS (
  INSERT INTO appointment_notifications (appointment_id, kind, attempts, next_attempt_at)
  VALUES (@appointment_id, @kind, 1, now() + make_interval(secs => @lease_seconds::float8))
  ON CONFLICT (appointment_id, kind) DO UPDATE
  SET attempts = appointment_notifications.attempts + 1, next_attempt_at = EXCLUDED.next_attempt_at
  RETURNING id, attempts
), recipients AS (
  INSERT INTO notification_deliveries (notification_id, device_id)
  SELECT claimed.id, devices.id FROM claimed JOIN devices ON devices.user_id = @user_id
  WHERE claimed.attempts = 1
  -- A device deleted meanwhile is skipped instead of breaking the foreign key.
  FOR KEY SHARE OF devices
)
SELECT id, attempts FROM claimed;

-- name: ListPendingDevices :many
SELECT devices.* FROM devices
JOIN notification_deliveries ON notification_deliveries.device_id = devices.id
WHERE notification_deliveries.notification_id = @notification_id
  AND notification_deliveries.delivered_at IS NULL
  AND devices.user_id = @user_id
ORDER BY devices.created_at, devices.id;

-- name: RecordDelivery :exec
WITH notification AS (
  UPDATE appointment_notifications
  SET delivered_at = COALESCE(delivered_at, now())
  WHERE id = @notification_id
  RETURNING id
)
UPDATE notification_deliveries
SET delivered_at = now()
FROM notification
WHERE notification_deliveries.notification_id = notification.id AND notification_deliveries.device_id = @device_id;

-- name: CompleteNotification :exec
UPDATE appointment_notifications
SET closed_at = now(), delivered_at = COALESCE(delivered_at, now())
WHERE id = @id AND attempts = @attempt;

-- name: RetryNotification :exec
UPDATE appointment_notifications
SET next_attempt_at = now() + make_interval(secs => @delay_seconds::float8)
WHERE id = @id AND attempts = @attempt;

-- name: GiveUpNotification :execrows
UPDATE appointment_notifications
SET closed_at = now()
WHERE id = @id AND attempts = @attempt;

-- name: ResetMovedNotifications :exec
DELETE FROM appointment_notifications
USING appointments
WHERE appointments.id = @appointment_id AND appointment_notifications.appointment_id = appointments.id
  AND (appointments.end_at <> @end_at OR appointments.user_id <> @user_id);

-- name: ResetNotifications :exec
DELETE FROM appointment_notifications WHERE appointment_id = @appointment_id;
