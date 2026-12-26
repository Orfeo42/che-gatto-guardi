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

ALTER TABLE appointments ADD COLUMN IF NOT EXISTS overdue_reminded_at timestamptz NULL;

UPDATE appointments SET overdue_reminded_at = overdue_notified_at WHERE overdue_notified_at IS NOT NULL;

-- +goose Down
ALTER TABLE appointments DROP COLUMN IF EXISTS overdue_reminded_at;
DROP TABLE IF EXISTS devices;
DROP TYPE IF EXISTS device_locale;
DROP TYPE IF EXISTS device_platform;
