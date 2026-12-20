-- +goose Up
CREATE TYPE user_role AS ENUM ('admin', 'sitter', 'customer');

CREATE TYPE service_unit AS ENUM ('visit', 'hour', 'night');

CREATE TYPE appointment_status AS ENUM ('scheduled', 'done', 'cancelled', 'no_show');

CREATE TYPE calendar_sync_status AS ENUM ('pending', 'synced', 'error');

CREATE TYPE invoice_status AS ENUM ('draft', 'sent', 'paid');

CREATE TYPE discount_kind AS ENUM ('percent', 'amount');

CREATE TYPE price_source AS ENUM ('override', 'list');

-- +goose Down
DROP TYPE IF EXISTS price_source;
DROP TYPE IF EXISTS discount_kind;
DROP TYPE IF EXISTS invoice_status;
DROP TYPE IF EXISTS calendar_sync_status;
DROP TYPE IF EXISTS appointment_status;
DROP TYPE IF EXISTS service_unit;
DROP TYPE IF EXISTS user_role;
