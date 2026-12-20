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
    UNIQUE (id, customer_id, currency),
    CHECK (subtotal >= 0),
    CHECK (total >= 0),
    CHECK (discount_kind <> 'amount' OR discount_value >= 0),
    CHECK (period_to >= period_from),
    CHECK ((discount_kind IS NULL) = (discount_value IS NULL)),
    CHECK (discount_kind IS DISTINCT FROM 'percent' OR discount_value BETWEEN 0 AND 10000),
    CHECK ((status = 'draft') = (sent_at IS NULL)),
    CHECK ((status = 'paid') = (paid_at IS NOT NULL))
);

CREATE INDEX IF NOT EXISTS invoices_customer_id_period_from_idx ON invoices (customer_id, period_from);

CREATE TABLE IF NOT EXISTS invoice_rows (
    id uuid PRIMARY KEY DEFAULT uuidv7(),
    invoice_id uuid NOT NULL,
    customer_id uuid NOT NULL,
    appointment_id uuid NOT NULL,
    dog_id uuid NOT NULL,
    service_date date NOT NULL,
    service_name text NOT NULL,
    unit service_unit NOT NULL,
    qty numeric(8, 2) NOT NULL CHECK (qty > 0),
    unit_price bigint NOT NULL CHECK (unit_price >= 0),
    price_source price_source NOT NULL,
    discount bigint NOT NULL DEFAULT 0 CHECK (discount >= 0),
    amount bigint NOT NULL CHECK (amount >= 0),
    currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
    FOREIGN KEY (invoice_id, customer_id, currency) REFERENCES invoices (id, customer_id, currency) ON DELETE CASCADE,
    FOREIGN KEY (appointment_id, dog_id, customer_id, currency) REFERENCES appointment_dogs (appointment_id, dog_id, customer_id, currency) ON DELETE RESTRICT,
    UNIQUE (appointment_id, dog_id)
);

CREATE INDEX IF NOT EXISTS invoice_rows_invoice_id_idx ON invoice_rows (invoice_id);

-- +goose Down
DROP TABLE IF EXISTS invoice_rows;
DROP TABLE IF EXISTS invoices;
