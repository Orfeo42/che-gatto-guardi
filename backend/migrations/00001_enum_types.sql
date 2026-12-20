-- +goose Up
-- +goose StatementBegin
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'user_role') THEN
        CREATE TYPE user_role AS ENUM ('admin', 'sitter', 'customer');
    END IF;
END
$$;
-- +goose StatementEnd
-- +goose StatementBegin
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'service_unit') THEN
        CREATE TYPE service_unit AS ENUM ('visit', 'hour', 'night');
    END IF;
END
$$;
-- +goose StatementEnd
-- +goose StatementBegin
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'appointment_status') THEN
        CREATE TYPE appointment_status AS ENUM ('scheduled', 'done', 'cancelled', 'no_show');
    END IF;
END
$$;
-- +goose StatementEnd
-- +goose StatementBegin
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'calendar_sync_status') THEN
        CREATE TYPE calendar_sync_status AS ENUM ('pending', 'synced', 'error');
    END IF;
END
$$;
-- +goose StatementEnd
-- +goose StatementBegin
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'invoice_status') THEN
        CREATE TYPE invoice_status AS ENUM ('draft', 'sent', 'paid');
    END IF;
END
$$;
-- +goose StatementEnd
-- +goose StatementBegin
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'discount_kind') THEN
        CREATE TYPE discount_kind AS ENUM ('percent', 'amount');
    END IF;
END
$$;
-- +goose StatementEnd
-- +goose StatementBegin
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'price_source') THEN
        CREATE TYPE price_source AS ENUM ('override', 'list');
    END IF;
END
$$;
-- +goose StatementEnd

-- +goose Down
DROP TYPE IF EXISTS price_source;
DROP TYPE IF EXISTS discount_kind;
DROP TYPE IF EXISTS invoice_status;
DROP TYPE IF EXISTS calendar_sync_status;
DROP TYPE IF EXISTS appointment_status;
DROP TYPE IF EXISTS service_unit;
DROP TYPE IF EXISTS user_role;
