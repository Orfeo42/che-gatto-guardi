-- +goose Up
CREATE TYPE device_platform AS ENUM ('web', 'android');

CREATE TYPE device_locale AS ENUM ('it', 'en');

CREATE TABLE IF NOT EXISTS devices (
    id uuid PRIMARY KEY DEFAULT uuidv7(),
    user_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    token text NOT NULL CHECK (char_length(token) <= 4096 AND token ~ '^[!-~]+$'),
    platform device_platform NOT NULL,
    locale device_locale NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

-- A btree entry cannot hold a 4096 character token, so uniqueness is on its hash.
CREATE UNIQUE INDEX IF NOT EXISTS devices_token_idx ON devices (md5(token));

CREATE INDEX IF NOT EXISTS devices_user_id_idx ON devices (user_id);

CREATE TYPE notification_kind AS ENUM ('appointment_overdue', 'appointment_reminder');

-- One row per appointment and kind, from the first attempt on. Moving or reopening the appointment deletes it.
CREATE TABLE IF NOT EXISTS appointment_notifications (
    id uuid PRIMARY KEY DEFAULT uuidv7(),
    appointment_id uuid NOT NULL REFERENCES appointments (id) ON DELETE CASCADE,
    kind notification_kind NOT NULL,
    attempts integer NOT NULL CHECK (attempts >= 0),
    -- During an attempt this is when its claim expires, after a failure when to try again.
    next_attempt_at timestamptz NOT NULL,
    -- When the first device accepted it, or when it ended with no device to reach.
    delivered_at timestamptz NULL,
    -- Set when there is nothing left to try. Without delivered_at it was given up.
    closed_at timestamptz NULL,
    UNIQUE (appointment_id, kind)
);

-- The devices registered at the first attempt. Those without delivered_at are still to be reached.
CREATE TABLE IF NOT EXISTS notification_deliveries (
    notification_id uuid NOT NULL REFERENCES appointment_notifications (id) ON DELETE CASCADE,
    device_id uuid NOT NULL REFERENCES devices (id) ON DELETE CASCADE,
    delivered_at timestamptz NULL,
    PRIMARY KEY (notification_id, device_id)
);

CREATE INDEX IF NOT EXISTS notification_deliveries_device_id_idx ON notification_deliveries (device_id);

-- Appointments already notified get neither a second notification nor a reminder.
INSERT INTO appointment_notifications (appointment_id, kind, attempts, next_attempt_at, delivered_at, closed_at)
SELECT appointments.id, kinds.kind, 1, appointments.overdue_notified_at, appointments.overdue_notified_at, appointments.overdue_notified_at
FROM appointments CROSS JOIN unnest(enum_range(NULL::notification_kind)) AS kinds (kind)
WHERE appointments.overdue_notified_at IS NOT NULL;

ALTER TABLE appointments DROP COLUMN IF EXISTS overdue_notified_at;

-- +goose Down
ALTER TABLE appointments ADD COLUMN IF NOT EXISTS overdue_notified_at timestamptz NULL;

UPDATE appointments
SET overdue_notified_at = COALESCE(appointment_notifications.delivered_at, appointment_notifications.closed_at)
FROM appointment_notifications
WHERE appointment_notifications.appointment_id = appointments.id AND appointment_notifications.kind = 'appointment_overdue';

DROP TABLE IF EXISTS notification_deliveries;
DROP TABLE IF EXISTS appointment_notifications;
DROP TYPE IF EXISTS notification_kind;
DROP TABLE IF EXISTS devices;
DROP TYPE IF EXISTS device_locale;
DROP TYPE IF EXISTS device_platform;
