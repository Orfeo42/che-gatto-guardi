-- +goose Up
ALTER TABLE services
    ADD COLUMN IF NOT EXISTS default_price bigint CONSTRAINT services_default_price_check CHECK (default_price >= 0),
    ADD COLUMN IF NOT EXISTS currency char(3) CONSTRAINT services_currency_check CHECK (currency ~ '^[A-Z]{3}$');

UPDATE services
SET default_price = CASE pricing WHEN 'unit' THEN 1000 WHEN 'hourly' THEN 500 WHEN 'daily' THEN 3000 END,
    currency = 'EUR'
WHERE default_price IS NULL;

ALTER TABLE services
    ALTER COLUMN default_price SET NOT NULL,
    ALTER COLUMN currency SET NOT NULL;

ALTER TABLE appointment_dogs
    ADD COLUMN IF NOT EXISTS price bigint CONSTRAINT appointment_dogs_price_check CHECK (price >= 0),
    ADD COLUMN IF NOT EXISTS price_source price_source,
    ADD COLUMN IF NOT EXISTS pricing service_pricing,
    ADD COLUMN IF NOT EXISTS billing_step_minutes integer CONSTRAINT appointment_dogs_billing_step_minutes_check CHECK (billing_step_minutes BETWEEN 1 AND 1440);

UPDATE appointment_dogs
SET price = invoice_rows.unit_price, price_source = invoice_rows.price_source
FROM invoice_rows
WHERE invoice_rows.appointment_id = appointment_dogs.appointment_id
  AND invoice_rows.dog_id = appointment_dogs.dog_id
  AND appointment_dogs.price IS NULL;

-- +goose StatementBegin
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = current_schema() AND table_name = 'appointment_dogs' AND column_name = 'price_override') THEN
        UPDATE appointment_dogs
        SET price = price_override, price_source = 'override'
        WHERE price IS NULL AND price_override IS NOT NULL;
    END IF;
END
$$;
-- +goose StatementEnd

UPDATE appointment_dogs
SET price = listed.amount, price_source = 'list'
FROM (
    SELECT DISTINCT ON (candidates.appointment_id, candidates.dog_id)
        candidates.appointment_id, candidates.dog_id, dog_prices.amount, dog_prices.currency
    FROM appointment_dogs AS candidates
    JOIN appointments ON appointments.id = candidates.appointment_id
    JOIN dog_prices ON dog_prices.dog_id = candidates.dog_id
        AND dog_prices.service_id = appointments.service_id
        AND dog_prices.valid_from <= (appointments.start_at AT TIME ZONE 'Europe/Rome')::date
    ORDER BY candidates.appointment_id, candidates.dog_id, dog_prices.valid_from DESC
) AS listed
WHERE appointment_dogs.appointment_id = listed.appointment_id
  AND appointment_dogs.dog_id = listed.dog_id
  AND appointment_dogs.currency = listed.currency
  AND appointment_dogs.price IS NULL;

UPDATE appointment_dogs
SET price = services.default_price, price_source = 'default'
FROM appointments
JOIN services ON services.id = appointments.service_id
WHERE appointments.id = appointment_dogs.appointment_id
  AND appointment_dogs.price IS NULL;

UPDATE appointment_dogs
SET pricing = invoice_rows.pricing
FROM invoice_rows
WHERE invoice_rows.appointment_id = appointment_dogs.appointment_id
  AND invoice_rows.dog_id = appointment_dogs.dog_id
  AND appointment_dogs.pricing IS NULL;

UPDATE appointment_dogs
SET pricing = COALESCE(appointment_dogs.pricing, services.pricing),
    billing_step_minutes = services.billing_step_minutes
FROM appointments
JOIN services ON services.id = appointments.service_id
WHERE appointments.id = appointment_dogs.appointment_id
  AND appointment_dogs.billing_step_minutes IS NULL;

ALTER TABLE appointment_dogs
    ALTER COLUMN price SET NOT NULL,
    ALTER COLUMN price_source SET NOT NULL,
    ALTER COLUMN pricing SET NOT NULL,
    ALTER COLUMN billing_step_minutes SET NOT NULL;

ALTER TABLE appointment_dogs DROP COLUMN IF EXISTS price_override;

-- +goose Down
ALTER TABLE appointment_dogs
    ADD COLUMN IF NOT EXISTS price_override bigint CONSTRAINT appointment_dogs_price_override_check CHECK (price_override >= 0);

-- +goose StatementBegin
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = current_schema() AND table_name = 'appointment_dogs' AND column_name = 'price_source') THEN
        UPDATE appointment_dogs SET price_override = price WHERE price_source = 'override';
    END IF;
END
$$;
-- +goose StatementEnd

ALTER TABLE appointment_dogs
    DROP COLUMN IF EXISTS billing_step_minutes,
    DROP COLUMN IF EXISTS pricing,
    DROP COLUMN IF EXISTS price_source,
    DROP COLUMN IF EXISTS price;

ALTER TABLE services
    DROP COLUMN IF EXISTS currency,
    DROP COLUMN IF EXISTS default_price;
