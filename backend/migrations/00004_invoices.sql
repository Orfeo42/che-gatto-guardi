-- +goose Up
CREATE TABLE IF NOT EXISTS invoices (
    id uuid PRIMARY KEY DEFAULT uuidv7(),
    customer_id uuid NOT NULL REFERENCES customers (id) ON DELETE RESTRICT,
    period_from date NOT NULL,
    period_to date NOT NULL,
    subtotal bigint NOT NULL,
    discount_kind discount_kind NULL,
    discount_value bigint NULL,
    discount_reason text NULL,
    total bigint NOT NULL,
    currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
    status invoice_status NOT NULL DEFAULT 'draft',
    created_at timestamptz NOT NULL DEFAULT now(),
    sent_at timestamptz NULL,
    paid_at timestamptz NULL,
    CHECK (period_to >= period_from),
    CHECK ((discount_kind IS NULL) = (discount_value IS NULL)),
    CHECK (discount_kind IS DISTINCT FROM 'percent' OR discount_value BETWEEN 0 AND 10000)
);

CREATE INDEX IF NOT EXISTS invoices_customer_id_period_from_idx ON invoices (customer_id, period_from);

CREATE TABLE IF NOT EXISTS invoice_rows (
    id uuid PRIMARY KEY DEFAULT uuidv7(),
    invoice_id uuid NOT NULL REFERENCES invoices (id) ON DELETE CASCADE,
    appointment_id uuid NOT NULL,
    dog_id uuid NOT NULL,
    service_date date NOT NULL,
    service_name text NOT NULL,
    unit service_unit NOT NULL,
    qty numeric(8, 2) NOT NULL CHECK (qty > 0),
    unit_price bigint NOT NULL,
    price_source price_source NOT NULL,
    discount bigint NULL CHECK (discount >= 0),
    amount bigint NOT NULL,
    currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
    FOREIGN KEY (appointment_id, dog_id) REFERENCES appointment_dogs (appointment_id, dog_id) ON DELETE RESTRICT,
    UNIQUE (appointment_id, dog_id)
);

CREATE INDEX IF NOT EXISTS invoice_rows_invoice_id_idx ON invoice_rows (invoice_id);

-- +goose Down
DROP TABLE IF EXISTS invoice_rows;
DROP TABLE IF EXISTS invoices;
