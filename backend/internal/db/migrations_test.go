package db_test

import (
	"context"
	"database/sql"
	"fmt"
	"os"
	"strings"
	"testing"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/stdlib"
	"github.com/pressly/goose/v3"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
)

const (
	migrationsDir         = "../../migrations"
	versionBeforePricing  = 5
	versionPricing        = 6
	scratchDatabasePrefix = "migration_test_"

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
	if testing.Short() {
		t.Skip("integration test needs Postgres")
	}

	ctx := context.WithoutCancel(t.Context())
	config, err := pgx.ParseConfig("")
	require.NoError(t, err)

	admin := stdlib.OpenDB(*config)
	t.Cleanup(func() { require.NoError(t, admin.Close()) })

	name := scratchDatabasePrefix + strings.ReplaceAll(uuid.NewString(), "-", "")
	_, err = admin.ExecContext(ctx, "CREATE DATABASE "+name)
	require.NoError(t, err)
	t.Cleanup(func() {
		_, dropErr := admin.ExecContext(ctx, "DROP DATABASE IF EXISTS "+name+" WITH (FORCE)")
		require.NoError(t, dropErr)
	})

	scratchConfig := config.Copy()
	scratchConfig.Database = name
	conn := stdlib.OpenDB(*scratchConfig)
	t.Cleanup(func() { require.NoError(t, conn.Close()) })

	provider, err := goose.NewProvider(goose.DialectPostgres, conn, os.DirFS(migrationsDir))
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
