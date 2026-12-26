package db_test

import (
	"context"
	"database/sql"
	"fmt"
	"testing"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/stdlib"
	"github.com/pressly/goose/v3"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db/dbtest"
	"github.com/Orfeo42/che-gatto-guardi/backend/migrations"
)

const (
	versionBeforePricing = 5
	versionPricing       = 6
	versionDefaultPrice  = 8
	versionPushDevices   = 9

	seedPriceRows = `
INSERT INTO users (id, oidc_subject, name, email, role) VALUES ('00000000-0000-0000-0000-000000000001', 'migration-subject', 'Sitter', 'sitter@example.com', 'sitter');
INSERT INTO customers (id, name) VALUES ('00000000-0000-0000-0000-000000000002', 'Customer');
INSERT INTO customer_addresses (id, customer_id, label, street, city, zip) VALUES ('00000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-000000000002', 'Home', 'Street', 'City', '00000');
INSERT INTO dogs (id, customer_id, name) VALUES ('00000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-000000000002', 'Dog');
INSERT INTO services (id, name, pricing) VALUES
  ('00000000-0000-0000-0000-000000000011', 'service-1', 'unit'),
  ('00000000-0000-0000-0000-000000000012', 'service-2', 'hourly'),
  ('00000000-0000-0000-0000-000000000013', 'service-3', 'daily');
UPDATE services SET billing_step_minutes = 30 WHERE id = '00000000-0000-0000-0000-000000000012';
INSERT INTO dog_prices (dog_id, service_id, amount, currency, valid_from) VALUES
  ('00000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-000000000011', 111, 'EUR', '2026-03-01'),
  ('00000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-000000000011', 222, 'EUR', '2026-03-10'),
  ('00000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-000000000012', 333, 'USD', '2026-03-01'),
  ('00000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-000000000013', 444, 'EUR', '2026-04-01');
INSERT INTO appointments (id, start_at, end_at, service_id, user_id) VALUES
  ('00000000-0000-0000-0000-0000000000a1', '2026-03-05 10:00+00', '2026-03-05 11:00+00', '00000000-0000-0000-0000-000000000011', '00000000-0000-0000-0000-000000000001'),
  ('00000000-0000-0000-0000-0000000000a2', '2026-03-05 10:00+00', '2026-03-05 11:00+00', '00000000-0000-0000-0000-000000000011', '00000000-0000-0000-0000-000000000001'),
  ('00000000-0000-0000-0000-0000000000a3', '2026-03-09 23:30+00', '2026-03-10 11:00+00', '00000000-0000-0000-0000-000000000011', '00000000-0000-0000-0000-000000000001'),
  ('00000000-0000-0000-0000-0000000000a4', '2026-03-05 10:00+00', '2026-03-05 11:00+00', '00000000-0000-0000-0000-000000000012', '00000000-0000-0000-0000-000000000001'),
  ('00000000-0000-0000-0000-0000000000a5', '2026-03-05 10:00+00', '2026-03-05 11:00+00', '00000000-0000-0000-0000-000000000013', '00000000-0000-0000-0000-000000000001');
INSERT INTO appointment_dogs (appointment_id, customer_id, dog_id, address_id, stop_order, price_override, currency)
SELECT id, '00000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-000000000003', 1,
  CASE WHEN id IN ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a2') THEN 999 END, 'EUR'
FROM appointments;
INSERT INTO invoices (id, customer_id, period_from, period_to, subtotal, total, currency) VALUES ('00000000-0000-0000-0000-000000000006', '00000000-0000-0000-0000-000000000002', '2026-03-01', '2026-03-31', 100, 100, 'EUR');
INSERT INTO invoice_rows (invoice_id, customer_id, appointment_id, dog_id, service_date, service_name, pricing, qty, unit_price, price_source, amount, currency) VALUES ('00000000-0000-0000-0000-000000000006', '00000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-000000000004', '2026-03-05', 'service-1', 'daily', 1, 100, 'list', 100, 'EUR');`

	selectDefaultPrices   = "SELECT name, default_price::text || ' ' || currency FROM services ORDER BY name"
	selectSavedPrices     = "SELECT right(appointment_id::text, 2), price::text || ' ' || price_source::text FROM appointment_dogs ORDER BY appointment_id"
	selectSavedTerms      = "SELECT right(appointment_id::text, 2), pricing::text || ' ' || billing_step_minutes::text FROM appointment_dogs ORDER BY appointment_id"
	selectOverrides       = "SELECT right(appointment_id::text, 2), COALESCE(price_override::text, 'none') FROM appointment_dogs ORDER BY appointment_id"
	selectInvoiceSources  = "SELECT service_name, price_source::text FROM invoice_rows ORDER BY service_name"
	selectSourceLabels    = "SELECT pg_type.typname, pg_enum.enumlabel FROM pg_enum JOIN pg_type ON pg_type.oid = pg_enum.enumtypid WHERE pg_type.typname = 'price_source' ORDER BY pg_enum.enumsortorder"
	selectPriceColumns    = "SELECT table_name::text, column_name::text FROM information_schema.columns WHERE (table_name = 'services' AND column_name = 'default_price') OR (table_name = 'appointment_dogs' AND column_name IN ('price', 'price_source', 'price_override', 'pricing', 'billing_step_minutes')) ORDER BY table_name, column_name"
	markInvoiceRowDefault = "UPDATE invoice_rows SET price_source = 'default'"

	markFirstNotified   = "UPDATE appointments SET overdue_notified_at = '2026-03-06 10:00+00' WHERE id = '00000000-0000-0000-0000-0000000000a1'"
	selectNotified      = "SELECT right(appointment_id::text, 2), kind::text || ' ' || (delivered_at = '2026-03-06 10:00+00' AND closed_at IS NOT NULL)::text FROM appointment_notifications ORDER BY appointment_id, kind"
	selectNotifiedAt    = "SELECT right(id::text, 2), (overdue_notified_at = '2026-03-06 10:00+00')::text FROM appointments WHERE overdue_notified_at IS NOT NULL ORDER BY id"
	insertGivenUp       = "INSERT INTO appointment_notifications (appointment_id, kind, attempts, next_attempt_at, closed_at) VALUES ('00000000-0000-0000-0000-0000000000a2', 'appointment_overdue', 10, now(), '2026-03-06 10:00+00')"
	selectPushStructure = "SELECT 'table', table_name::text FROM information_schema.tables WHERE table_name IN ('devices', 'appointment_notifications', 'notification_deliveries') UNION ALL SELECT 'column', column_name::text FROM information_schema.columns WHERE column_name = 'overdue_notified_at' UNION ALL SELECT 'type', typname::text FROM pg_type WHERE typname IN ('device_platform', 'device_locale', 'notification_kind') AND typtype = 'e' ORDER BY 1, 2"

	seedPricingRows = `
INSERT INTO users (id, oidc_subject, name, email, role) VALUES ('00000000-0000-0000-0000-000000000001', 'migration-subject', 'Sitter', 'sitter@example.com', 'sitter');
INSERT INTO customers (id, name) VALUES ('00000000-0000-0000-0000-000000000002', 'Customer');
INSERT INTO customer_addresses (id, customer_id, label, street, city, zip) VALUES ('00000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-000000000002', 'Home', 'Street', 'City', '00000');
INSERT INTO dogs (id, customer_id, name) VALUES ('00000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-000000000002', 'Dog');
INSERT INTO services (id, name, unit) VALUES
  ('00000000-0000-0000-0000-000000000011', 'service-1', 'visit'),
  ('00000000-0000-0000-0000-000000000012', 'service-2', 'hour'),
  ('00000000-0000-0000-0000-000000000013', 'service-3', 'night');
INSERT INTO appointments (id, start_at, end_at, service_id, user_id) VALUES ('00000000-0000-0000-0000-000000000005', now(), now() + interval '2 days', '00000000-0000-0000-0000-000000000013', '00000000-0000-0000-0000-000000000001');
INSERT INTO appointment_dogs (appointment_id, customer_id, dog_id, address_id, stop_order, currency) VALUES ('00000000-0000-0000-0000-000000000005', '00000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-000000000003', 1, 'EUR');
INSERT INTO invoices (id, customer_id, period_from, period_to, subtotal, total, currency) VALUES ('00000000-0000-0000-0000-000000000006', '00000000-0000-0000-0000-000000000002', current_date, current_date, 100, 100, 'EUR');
INSERT INTO invoice_rows (invoice_id, customer_id, appointment_id, dog_id, service_date, service_name, unit, qty, unit_price, price_source, amount, currency) VALUES ('00000000-0000-0000-0000-000000000006', '00000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000005', '00000000-0000-0000-0000-000000000004', current_date, 'service-3', 'night', 2, 50, 'list', 100, 'EUR');`

	selectServiceValues    = "SELECT name, %s::text FROM services ORDER BY name"
	selectInvoiceRowValues = "SELECT service_name, %s::text FROM invoice_rows ORDER BY service_name"
	selectEnumLabels       = "SELECT pg_type.typname, pg_enum.enumlabel FROM pg_enum JOIN pg_type ON pg_type.oid = pg_enum.enumtypid WHERE pg_type.typname IN ('service_unit', 'service_pricing') ORDER BY pg_enum.enumsortorder"
	columnBeforePricing    = "unit"
	columnPricing          = "pricing"
)

type scratchDatabase struct {
	conn     *sql.DB
	provider *goose.Provider
}

func newScratchDatabase(t *testing.T) scratchDatabase {
	t.Helper()
	config, err := pgx.ParseConfig(db.ConnString(dbtest.NewScratchDatabase(t)))
	require.NoError(t, err)
	conn := stdlib.OpenDB(*config)
	t.Cleanup(func() { require.NoError(t, conn.Close()) })

	provider, err := goose.NewProvider(goose.DialectPostgres, conn, migrations.Files)
	require.NoError(t, err)

	return scratchDatabase{conn: conn, provider: provider}
}

func (d scratchDatabase) pairs(t *testing.T, query string) []string {
	t.Helper()
	found, err := d.conn.QueryContext(context.WithoutCancel(t.Context()), query)
	require.NoError(t, err)
	defer func() { require.NoError(t, found.Close()) }()

	var result []string
	for found.Next() {
		var first, second string
		require.NoError(t, found.Scan(&first, &second))
		result = append(result, first+"="+second)
	}
	require.NoError(t, found.Err())

	return result
}

func (d scratchDatabase) assertPricing(t *testing.T, column string, enumLabels, serviceValues, rowValues []string) {
	t.Helper()
	assert.Equal(t, enumLabels, d.pairs(t, selectEnumLabels))
	assert.Equal(t, serviceValues, d.pairs(t, fmt.Sprintf(selectServiceValues, column)))
	assert.Equal(t, rowValues, d.pairs(t, fmt.Sprintf(selectInvoiceRowValues, column)))
}

func TestServicePricingMigration(t *testing.T) {
	d := newScratchDatabase(t)
	ctx := context.WithoutCancel(t.Context())

	unitLabels := []string{"service_unit=visit", "service_unit=hour", "service_unit=night"}
	pricingLabels := []string{"service_pricing=unit", "service_pricing=hourly", "service_pricing=daily"}
	unitServices := []string{"service-1=visit", "service-2=hour", "service-3=night"}
	pricingServices := []string{"service-1=unit", "service-2=hourly", "service-3=daily"}
	unitRows := []string{"service-3=night"}
	pricingRows := []string{"service-3=daily"}

	_, err := d.provider.UpTo(ctx, versionBeforePricing)
	require.NoError(t, err)
	_, err = d.conn.ExecContext(ctx, seedPricingRows)
	require.NoError(t, err)
	d.assertPricing(t, columnBeforePricing, unitLabels, unitServices, unitRows)

	t.Run("up renames the type, the values and the columns and keeps the data", func(t *testing.T) {
		_, upErr := d.provider.UpTo(ctx, versionPricing)
		require.NoError(t, upErr)

		d.assertPricing(t, columnPricing, pricingLabels, pricingServices, pricingRows)
	})

	t.Run("down restores the previous names and values", func(t *testing.T) {
		_, downErr := d.provider.DownTo(ctx, versionBeforePricing)
		require.NoError(t, downErr)

		d.assertPricing(t, columnBeforePricing, unitLabels, unitServices, unitRows)
	})

	t.Run("up again maps the data the same way", func(t *testing.T) {
		_, upErr := d.provider.UpTo(ctx, versionPricing)
		require.NoError(t, upErr)

		d.assertPricing(t, columnPricing, pricingLabels, pricingServices, pricingRows)
	})
}

func TestDefaultPriceMigration(t *testing.T) {
	d := newScratchDatabase(t)
	ctx := context.WithoutCancel(t.Context())

	_, err := d.provider.UpTo(ctx, versionPricing)
	require.NoError(t, err)
	_, err = d.conn.ExecContext(ctx, seedPriceRows)
	require.NoError(t, err)

	defaults := []string{"service-1=1000 EUR", "service-2=500 EUR", "service-3=3000 EUR"}
	saved := []string{"a1=100 list", "a2=999 override", "a3=222 list", "a4=500 default", "a5=3000 default"}
	terms := []string{"a1=daily 15", "a2=unit 15", "a3=unit 15", "a4=hourly 30", "a5=daily 15"}
	upColumns := []string{"appointment_dogs=billing_step_minutes", "appointment_dogs=price", "appointment_dogs=price_source", "appointment_dogs=pricing", "services=default_price"}

	t.Run("up saves a price for each service and appointment dog", func(t *testing.T) {
		_, upErr := d.provider.UpTo(ctx, versionDefaultPrice)
		require.NoError(t, upErr)

		assert.Equal(t, defaults, d.pairs(t, selectDefaultPrices))
		assert.Equal(t, saved, d.pairs(t, selectSavedPrices))
		assert.Equal(t, terms, d.pairs(t, selectSavedTerms))
		assert.Equal(t, upColumns, d.pairs(t, selectPriceColumns))
	})

	t.Run("down restores the overrides and removes the default source", func(t *testing.T) {
		_, execErr := d.conn.ExecContext(ctx, markInvoiceRowDefault)
		require.NoError(t, execErr)

		_, downErr := d.provider.DownTo(ctx, versionPricing)
		require.NoError(t, downErr)

		assert.Equal(t, []string{"a1=none", "a2=999", "a3=none", "a4=none", "a5=none"}, d.pairs(t, selectOverrides))
		assert.Equal(t, []string{"service-1=list"}, d.pairs(t, selectInvoiceSources))
		assert.Equal(t, []string{"price_source=override", "price_source=list"}, d.pairs(t, selectSourceLabels))
		assert.Equal(t, []string{"appointment_dogs=price_override"}, d.pairs(t, selectPriceColumns))
	})

	t.Run("up again saves the same prices", func(t *testing.T) {
		_, upErr := d.provider.UpTo(ctx, versionDefaultPrice)
		require.NoError(t, upErr)

		assert.Equal(t, defaults, d.pairs(t, selectDefaultPrices))
		assert.Equal(t, saved, d.pairs(t, selectSavedPrices))
		assert.Equal(t, terms, d.pairs(t, selectSavedTerms))
		assert.Equal(t, upColumns, d.pairs(t, selectPriceColumns))
	})
}

func TestPushDevicesMigration(t *testing.T) {
	d := newScratchDatabase(t)
	ctx := context.WithoutCancel(t.Context())

	_, err := d.provider.UpTo(ctx, versionPricing)
	require.NoError(t, err)
	_, err = d.conn.ExecContext(ctx, seedPriceRows+markFirstNotified)
	require.NoError(t, err)
	_, err = d.provider.UpTo(ctx, versionDefaultPrice)
	require.NoError(t, err)

	structure := []string{
		"table=appointment_notifications", "table=devices", "table=notification_deliveries",
		"type=device_locale", "type=device_platform", "type=notification_kind",
	}

	t.Run("up closes both notifications of the appointments already notified", func(t *testing.T) {
		_, upErr := d.provider.UpTo(ctx, versionPushDevices)
		require.NoError(t, upErr)

		assert.Equal(t, []string{"a1=appointment_overdue true", "a1=appointment_reminder true"}, d.pairs(t, selectNotified))
		assert.Equal(t, structure, d.pairs(t, selectPushStructure))
	})

	t.Run("down restores the column, also for a notification given up", func(t *testing.T) {
		_, execErr := d.conn.ExecContext(ctx, insertGivenUp)
		require.NoError(t, execErr)

		_, downErr := d.provider.DownTo(ctx, versionDefaultPrice)
		require.NoError(t, downErr)

		assert.Equal(t, []string{"column=overdue_notified_at"}, d.pairs(t, selectPushStructure))
		assert.Equal(t, []string{"a1=true", "a2=true"}, d.pairs(t, selectNotifiedAt))
	})

	t.Run("up again works the same way", func(t *testing.T) {
		_, upErr := d.provider.UpTo(ctx, versionPushDevices)
		require.NoError(t, upErr)

		assert.Equal(t, []string{
			"a1=appointment_overdue true", "a1=appointment_reminder true",
			"a2=appointment_overdue true", "a2=appointment_reminder true",
		}, d.pairs(t, selectNotified))
		assert.Equal(t, structure, d.pairs(t, selectPushStructure))
	})
}
