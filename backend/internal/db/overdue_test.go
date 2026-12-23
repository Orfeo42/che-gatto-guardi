package db_test

import (
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
)

const (
	overdueServiceName = "test-overdue-walk"
	overdueFirstDog    = "Zara"
	overdueSecondDog   = "Argo"

	insertOverdueAppointment = `
WITH service AS (
  INSERT INTO services (name, pricing, default_price, currency) VALUES (@service, 'unit', 500, 'EUR') RETURNING id
), customer AS (
  INSERT INTO customers (name) VALUES ('Customer') RETURNING id
), address AS (
  INSERT INTO customer_addresses (customer_id, label, street, city, zip) SELECT id, 'Home', 'Street', 'City', '00000' FROM customer RETURNING id
), pack AS (
  INSERT INTO dogs (customer_id, name) SELECT customer.id, names.name FROM customer, (VALUES (@second_dog), (@first_dog)) AS names (name) RETURNING id, name
), appointment AS (
  INSERT INTO appointments (start_at, end_at, service_id, user_id, status)
  SELECT @start_at, @end_at, service.id, @user_id, @status::appointment_status FROM service RETURNING id
), stops AS (
  INSERT INTO appointment_dogs (appointment_id, customer_id, dog_id, address_id, stop_order, price, price_source, pricing, billing_step_minutes, currency)
  SELECT appointment.id, customer.id, pack.id, address.id, CASE WHEN pack.name = @first_dog THEN 1 ELSE 2 END, 500, 'default', 'unit', 15, 'EUR'
  FROM appointment, customer, address, pack
)
SELECT id FROM appointment`
)

func createOverdueAppointment(t *testing.T, tx pgx.Tx, userID uuid.UUID, end time.Time, status db.AppointmentStatus) uuid.UUID {
	t.Helper()
	var id uuid.UUID
	require.NoError(t, tx.QueryRow(t.Context(), insertOverdueAppointment, pgx.NamedArgs{
		"service": overdueServiceName, "first_dog": overdueFirstDog, "second_dog": overdueSecondDog,
		"start_at": end.Add(-time.Hour), "end_at": end, "user_id": userID, "status": status,
	}).Scan(&id))

	return id
}

func TestGetOverdueAppointment(t *testing.T) {
	ended := time.Now().Add(-time.Hour).Truncate(time.Second)

	t.Run("returns the service, the times and the dogs in stop order", func(t *testing.T) {
		tx := newTx(t)
		q := db.New(tx)
		user := upsert(t, q, uniqueSubject(subjectAda), nameAda, emailAda, db.UserRoleSitter)
		id := createOverdueAppointment(t, tx, user.ID, ended, db.AppointmentStatusScheduled)

		row, err := q.GetOverdueAppointment(t.Context(), db.GetOverdueAppointmentParams{ID: id, UserID: user.ID})

		require.NoError(t, err)
		assert.Equal(t, id, row.ID)
		assert.Equal(t, overdueServiceName, row.ServiceName)
		assert.Equal(t, []string{overdueFirstDog, overdueSecondDog}, row.DogNames)
		assert.True(t, ended.Equal(row.EndAt.Time))
	})

	skipped := []struct {
		name     string
		end      time.Time
		status   db.AppointmentStatus
		reassign bool
	}{
		{name: "already done or cancelled", end: ended, status: db.AppointmentStatusCancelled},
		{name: "moved to the future", end: time.Now().Add(time.Hour), status: db.AppointmentStatusScheduled},
		{name: "assigned to someone else", end: ended, status: db.AppointmentStatusScheduled, reassign: true},
	}
	for _, test := range skipped {
		t.Run("finds nothing when "+test.name, func(t *testing.T) {
			tx := newTx(t)
			q := db.New(tx)
			user := upsert(t, q, uniqueSubject(subjectAda), nameAda, emailAda, db.UserRoleSitter)
			id := createOverdueAppointment(t, tx, user.ID, test.end, test.status)
			notified := user.ID
			if test.reassign {
				notified = uuid.New()
			}

			_, err := q.GetOverdueAppointment(t.Context(), db.GetOverdueAppointmentParams{ID: id, UserID: notified})

			require.ErrorIs(t, err, pgx.ErrNoRows)
		})
	}
}
