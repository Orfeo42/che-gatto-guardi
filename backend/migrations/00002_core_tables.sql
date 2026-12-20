-- +goose Up
CREATE TABLE IF NOT EXISTS users (
    id uuid PRIMARY KEY DEFAULT uuidv7(),
    oidc_subject text NOT NULL UNIQUE,
    name text NOT NULL,
    email text NOT NULL,
    role user_role NOT NULL,
    calendar_id text NULL,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS customers (
    id uuid PRIMARY KEY DEFAULT uuidv7(),
    name text NOT NULL,
    phone text NULL,
    email text NULL,
    notes text NULL,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS customer_addresses (
    id uuid PRIMARY KEY DEFAULT uuidv7(),
    customer_id uuid NOT NULL REFERENCES customers (id) ON DELETE CASCADE,
    label text NOT NULL,
    street text NOT NULL,
    city text NOT NULL,
    zip text NOT NULL,
    notes text NULL,
    is_default boolean NOT NULL DEFAULT false,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (id, customer_id)
);

CREATE INDEX IF NOT EXISTS customer_addresses_customer_id_idx ON customer_addresses (customer_id);

CREATE UNIQUE INDEX IF NOT EXISTS customer_addresses_one_default_idx ON customer_addresses (customer_id) WHERE is_default;

CREATE TABLE IF NOT EXISTS dogs (
    id uuid PRIMARY KEY DEFAULT uuidv7(),
    customer_id uuid NOT NULL REFERENCES customers (id) ON DELETE RESTRICT,
    name text NOT NULL,
    breed text NULL,
    photo_key text NULL,
    notes text NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (id, customer_id)
);

CREATE INDEX IF NOT EXISTS dogs_customer_id_idx ON dogs (customer_id);

CREATE TABLE IF NOT EXISTS services (
    id uuid PRIMARY KEY DEFAULT uuidv7(),
    name text NOT NULL UNIQUE,
    unit service_unit NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS dog_prices (
    id uuid PRIMARY KEY DEFAULT uuidv7(),
    dog_id uuid NOT NULL REFERENCES dogs (id) ON DELETE CASCADE,
    service_id uuid NOT NULL REFERENCES services (id) ON DELETE RESTRICT,
    amount bigint NOT NULL CHECK (amount >= 0),
    currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
    valid_from date NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (dog_id, service_id, valid_from)
);

CREATE INDEX IF NOT EXISTS dog_prices_service_id_idx ON dog_prices (service_id);

-- +goose Down
DROP TABLE IF EXISTS dog_prices;
DROP TABLE IF EXISTS services;
DROP TABLE IF EXISTS dogs;
DROP TABLE IF EXISTS customer_addresses;
DROP TABLE IF EXISTS customers;
DROP TABLE IF EXISTS users;
