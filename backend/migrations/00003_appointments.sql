-- +goose Up
CREATE TABLE IF NOT EXISTS appointments (
    id uuid PRIMARY KEY DEFAULT uuidv7(),
    start_at timestamptz NOT NULL,
    end_at timestamptz NOT NULL,
    service_id uuid NOT NULL REFERENCES services (id) ON DELETE RESTRICT,
    user_id uuid NOT NULL REFERENCES users (id) ON DELETE RESTRICT,
    status appointment_status NOT NULL DEFAULT 'scheduled',
    done_at timestamptz NULL,
    done_by uuid NULL REFERENCES users (id) ON DELETE RESTRICT,
    calendar_id text NULL,
    calendar_event_id text NULL,
    calendar_sync_status calendar_sync_status NOT NULL DEFAULT 'pending',
    overdue_notified_at timestamptz NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    CHECK (end_at > start_at),
    CHECK ((status = 'done') = (done_at IS NOT NULL AND done_by IS NOT NULL))
);

CREATE INDEX IF NOT EXISTS appointments_user_id_start_at_idx ON appointments (user_id, start_at);

CREATE INDEX IF NOT EXISTS appointments_start_at_idx ON appointments (start_at);

CREATE INDEX IF NOT EXISTS appointments_service_id_idx ON appointments (service_id);

CREATE INDEX IF NOT EXISTS appointments_done_by_idx ON appointments (done_by);

CREATE TABLE IF NOT EXISTS appointment_dogs (
    appointment_id uuid NOT NULL REFERENCES appointments (id) ON DELETE CASCADE,
    customer_id uuid NOT NULL,
    dog_id uuid NOT NULL,
    address_id uuid NOT NULL,
    stop_order integer NOT NULL CHECK (stop_order >= 1),
    price_override bigint NULL CHECK (price_override >= 0),
    discount bigint NOT NULL DEFAULT 0 CHECK (discount >= 0),
    currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
    PRIMARY KEY (appointment_id, dog_id),
    UNIQUE (appointment_id, stop_order) DEFERRABLE INITIALLY IMMEDIATE,
    UNIQUE (appointment_id, dog_id, customer_id, currency),
    FOREIGN KEY (dog_id, customer_id) REFERENCES dogs (id, customer_id) ON DELETE RESTRICT,
    FOREIGN KEY (address_id, customer_id) REFERENCES customer_addresses (id, customer_id) ON DELETE RESTRICT
);

CREATE INDEX IF NOT EXISTS appointment_dogs_dog_id_idx ON appointment_dogs (dog_id);

CREATE INDEX IF NOT EXISTS appointment_dogs_address_id_idx ON appointment_dogs (address_id);

-- +goose Down
DROP TABLE IF EXISTS appointment_dogs;
DROP TABLE IF EXISTS appointments;
