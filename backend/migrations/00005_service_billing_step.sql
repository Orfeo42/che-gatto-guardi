-- +goose Up
ALTER TABLE services
    ADD COLUMN IF NOT EXISTS billing_step_minutes integer NOT NULL DEFAULT 15
        CONSTRAINT services_billing_step_minutes_check CHECK (billing_step_minutes BETWEEN 1 AND 1440);

-- +goose Down
ALTER TABLE services DROP COLUMN IF EXISTS billing_step_minutes;
