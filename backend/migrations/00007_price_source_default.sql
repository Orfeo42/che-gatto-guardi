-- +goose Up
ALTER TYPE price_source ADD VALUE IF NOT EXISTS 'default';

-- +goose Down
UPDATE invoice_rows SET price_source = 'list' WHERE price_source::text = 'default';
ALTER TYPE price_source RENAME TO price_source_with_default;
CREATE TYPE price_source AS ENUM ('override', 'list');
ALTER TABLE invoice_rows ALTER COLUMN price_source TYPE price_source USING price_source::text::price_source;
DROP TYPE IF EXISTS price_source_with_default;
