-- +goose Up
ALTER TYPE service_unit RENAME TO service_pricing;
ALTER TYPE service_pricing RENAME VALUE 'visit' TO 'unit';
ALTER TYPE service_pricing RENAME VALUE 'hour' TO 'hourly';
ALTER TYPE service_pricing RENAME VALUE 'night' TO 'daily';
ALTER TABLE services RENAME COLUMN unit TO pricing;
ALTER TABLE invoice_rows RENAME COLUMN unit TO pricing;

-- +goose Down
ALTER TABLE invoice_rows RENAME COLUMN pricing TO unit;
ALTER TABLE services RENAME COLUMN pricing TO unit;
ALTER TYPE service_pricing RENAME VALUE 'daily' TO 'night';
ALTER TYPE service_pricing RENAME VALUE 'hourly' TO 'hour';
ALTER TYPE service_pricing RENAME VALUE 'unit' TO 'visit';
ALTER TYPE service_pricing RENAME TO service_unit;
