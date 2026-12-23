package notify_test

import (
	"bytes"
	"context"
	"crypto/rand"
	"crypto/rsa"
	"crypto/x509"
	"encoding/json"
	"encoding/pem"
	"errors"
	"fmt"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgtype"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/notify"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/notify/notifymock"
)

const (
	projectID    = "test-project"
	sendPath     = "/v1/projects/test-project/messages:send"
	timezone     = "Europe/Rome"
	serviceName  = "Passeggiata"
	fido         = "Fido"
	luna         = "Luna"
	argo         = "Argo"
	sendTimeout  = 5 * time.Second
	shortTimeout = 50 * time.Millisecond

	firstToken  = "first-secret-token"
	secondToken = "second-secret-token"
	accessToken = "access-secret-token"

	keyBits          = 2048
	maxMessageBytes  = 4096
	longestNameRunes = 200
	manyDogs         = 40

	fcmErrorBody = `{"error":{"code":%d,"message":"rejected","status":%q,"details":[{"@type":"type.googleapis.com/google.firebase.fcm.v1.FcmError","errorCode":%q}%s]}}`
	badField     = `,{"@type":"type.googleapis.com/google.rpc.BadRequest","fieldViolations":[{"field":%q,"description":"invalid"}]}`
)

var (
	appointmentID = uuid.MustParse("0190a5a0-0000-7000-8000-000000000001")
	errStore      = errors.New("store failed")

	accepted     = answer{status: http.StatusOK, body: `{"name":"projects/test-project/messages/1"}`}
	unregistered = fcmAnswer(http.StatusNotFound, "NOT_FOUND", "UNREGISTERED", "")
	unavailable  = fcmAnswer(http.StatusServiceUnavailable, "UNAVAILABLE", "UNAVAILABLE", "")
)

type answer struct {
	status int
	body   string
	hang   bool
}

func fcmAnswer(httpStatus int, status, code, details string) answer {
	return answer{status: httpStatus, body: fmt.Sprintf(fcmErrorBody, httpStatus, status, code, details)}
}

type sentRequest struct {
	method string
	path   string
	header http.Header
	raw    []byte
	body   struct {
		Message map[string]json.RawMessage `json:"message"`
	}
}

type fakeFCM struct {
	*httptest.Server
	mu       sync.Mutex
	requests []sentRequest
}

func newFakeFCM(t *testing.T, answers map[string]answer) *fakeFCM {
	t.Helper()
	fake := &fakeFCM{}
	stop := make(chan struct{})
	fake.Server = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		sent := sentRequest{method: r.Method, path: r.URL.Path, header: r.Header.Clone()}
		var buffer bytes.Buffer
		_, err := buffer.ReadFrom(r.Body)
		assert.NoError(t, err)
		sent.raw = buffer.Bytes()
		assert.NoError(t, json.Unmarshal(sent.raw, &sent.body))
		var token string
		assert.NoError(t, json.Unmarshal(sent.body.Message["token"], &token))
		fake.mu.Lock()
		fake.requests = append(fake.requests, sent)
		fake.mu.Unlock()

		reply := answers[token]
		if reply.hang {
			<-stop

			return
		}
		w.WriteHeader(reply.status)
		_, err = w.Write([]byte(reply.body))
		assert.NoError(t, err)
	}))
	t.Cleanup(fake.Close)
	t.Cleanup(func() { close(stop) })

	return fake
}

func device(token string, locale db.DeviceLocale) db.Device {
	return db.Device{ID: uuid.New(), Token: token, Platform: db.DevicePlatformAndroid, Locale: locale}
}

func instant(value time.Time) pgtype.Timestamptz {
	return pgtype.Timestamptz{Time: value, Valid: true}
}

func overdueAppointment(dogs ...string) db.GetOverdueAppointmentRow {
	return db.GetOverdueAppointmentRow{
		ID:          appointmentID,
		StartAt:     instant(time.Date(2026, time.December, 23, 9, 0, 0, 0, time.UTC)),
		EndAt:       instant(time.Date(2026, time.December, 23, 10, 0, 0, 0, time.UTC)),
		ServiceName: serviceName,
		DogNames:    dogs,
	}
}

func newStore(appointment db.GetOverdueAppointmentRow, devices ...db.Device) *notifymock.MockStore {
	return &notifymock.MockStore{
		ListUserDevicesFunc: func(context.Context, uuid.UUID) ([]db.Device, error) { return devices, nil },
		GetOverdueAppointmentFunc: func(context.Context, db.GetOverdueAppointmentParams) (db.GetOverdueAppointmentRow, error) {
			return appointment, nil
		},
		DeleteDeviceFunc: func(context.Context, uuid.UUID) error { return nil },
	}
}

type sender struct {
	*notify.Firebase
	logs *bytes.Buffer
}

func newSender(t *testing.T, store notify.Store, baseURL string, client *http.Client, timeout time.Duration) sender {
	t.Helper()
	location, err := time.LoadLocation(timezone)
	require.NoError(t, err)
	logs := &bytes.Buffer{}

	return sender{logs: logs, Firebase: notify.NewFirebase(notify.FirebaseParams{
		Store:     store,
		Client:    client,
		BaseURL:   baseURL,
		ProjectID: projectID,
		Location:  location,
		Timeout:   timeout,
		Logger:    slog.New(slog.NewJSONHandler(logs, nil)),
	})}
}

func notification(kind notify.Kind) notify.Notification {
	return notify.Notification{Kind: kind, UserID: uuid.New(), AppointmentID: appointmentID}
}

func sendOne(t *testing.T, kind notify.Kind, appointment db.GetOverdueAppointmentRow, locale db.DeviceLocale) sentRequest {
	t.Helper()
	fake := newFakeFCM(t, map[string]answer{firstToken: accepted})
	firebase := newSender(t, newStore(appointment, device(firstToken, locale)), fake.URL, fake.Client(), sendTimeout)
	require.NoError(t, firebase.Send(t.Context(), notification(kind)))
	require.Len(t, fake.requests, 1)

	return fake.requests[0]
}

func sentData(t *testing.T, request sentRequest) map[string]string {
	t.Helper()
	var data map[string]string
	require.NoError(t, json.Unmarshal(request.body.Message["data"], &data))

	return data
}

func TestFirebaseRequest(t *testing.T) {
	request := sendOne(t, notify.KindAppointmentOverdue, overdueAppointment(fido), db.DeviceLocaleIt)

	assert.Equal(t, http.MethodPost, request.method)
	assert.Equal(t, sendPath, request.path)
	assert.Equal(t, "application/json", request.header.Get("Content-Type"))
	assert.JSONEq(t, `"first-secret-token"`, string(request.body.Message["token"]))
	assert.JSONEq(t, `{"priority":"HIGH","ttl":"86400s"}`, string(request.body.Message["android"]))
	assert.JSONEq(t, `{"headers":{"Urgency":"high","TTL":"86400"}}`, string(request.body.Message["webpush"]))
	assert.NotContains(t, request.body.Message, "notification")
}

func TestFirebaseTexts(t *testing.T) {
	t.Run("italian overdue message", func(t *testing.T) {
		data := sentData(t, sendOne(t, notify.KindAppointmentOverdue, overdueAppointment(fido, luna), db.DeviceLocaleIt))

		assert.Equal(t, map[string]string{
			"kind":            "appointment_overdue",
			"appointment_id":  appointmentID.String(),
			"title":           "Appuntamento terminato",
			"body":            "Passeggiata con Fido e Luna, 23/12 10:00–11:00. È stato fatto?",
			"done_label":      "Fatto",
			"no_show_label":   "Non presentato",
			"done_message":    "Appuntamento segnato come completato.",
			"no_show_message": "Appuntamento segnato come non presentato.",
			"changed_message": "Lo stato era già stato cambiato: non è stato modificato nulla.",
			"failed_message":  "Operazione non riuscita. Apri l'appuntamento per riprovare.",
		}, data)
	})

	t.Run("english reminder message", func(t *testing.T) {
		data := sentData(t, sendOne(t, notify.KindAppointmentReminder, overdueAppointment(fido, luna, argo), db.DeviceLocaleEn))

		assert.Equal(t, map[string]string{
			"kind":            "appointment_reminder",
			"appointment_id":  appointmentID.String(),
			"title":           "Reminder: appointment still open",
			"body":            "Passeggiata with Fido, Luna and Argo, 23 Dec 10:00–11:00. Was it done?",
			"done_label":      "Done",
			"no_show_label":   "No-show",
			"done_message":    "Appointment marked as done.",
			"no_show_message": "Appointment marked as no-show.",
			"changed_message": "The status had already been changed: nothing was modified.",
			"failed_message":  "Something went wrong. Open the appointment to try again.",
		}, data)
	})

	t.Run("the reminder and the first notification have different titles", func(t *testing.T) {
		italian := sentData(t, sendOne(t, notify.KindAppointmentReminder, overdueAppointment(fido), db.DeviceLocaleIt))
		english := sentData(t, sendOne(t, notify.KindAppointmentOverdue, overdueAppointment(fido), db.DeviceLocaleEn))

		assert.Equal(t, "Promemoria: appuntamento da chiudere", italian["title"])
		assert.Equal(t, "Appointment ended", english["title"])
	})

	t.Run("an appointment over several days shows both dates", func(t *testing.T) {
		appointment := overdueAppointment(fido)
		appointment.StartAt = instant(time.Date(2026, time.December, 21, 23, 30, 0, 0, time.UTC))

		data := sentData(t, sendOne(t, notify.KindAppointmentOverdue, appointment, db.DeviceLocaleIt))

		assert.Equal(t, "Passeggiata con Fido, 22/12 00:30 – 23/12 11:00. È stato fatto?", data["body"])
	})

	t.Run("the longest names stay under the FCM size limit", func(t *testing.T) {
		appointment := overdueAppointment()
		appointment.ServiceName = strings.Repeat("🐕", longestNameRunes)
		for range manyDogs {
			appointment.DogNames = append(appointment.DogNames, strings.Repeat("🐶", longestNameRunes))
		}

		request := sendOne(t, notify.KindAppointmentReminder, appointment, db.DeviceLocaleIt)

		assert.Less(t, len(request.raw), maxMessageBytes)
		assert.Contains(t, sentData(t, request)["body"], "…, 23/12 10:00–11:00.")
	})
}

func TestFirebaseSendingRules(t *testing.T) {
	first, second := device(firstToken, db.DeviceLocaleIt), device(secondToken, db.DeviceLocaleEn)

	tests := []struct {
		name        string
		devices     []db.Device
		answers     map[string]answer
		wantDeleted []uuid.UUID
		wantErr     bool
	}{
		{name: "no devices is not an error"},
		{
			name:    "every device accepts",
			devices: []db.Device{first, second},
			answers: map[string]answer{firstToken: accepted, secondToken: accepted},
		},
		{
			name:    "one accepting device is enough",
			devices: []db.Device{first, second},
			answers: map[string]answer{firstToken: unavailable, secondToken: accepted},
		},
		{
			name:        "a dead token is deleted and the other device still gets the message",
			devices:     []db.Device{first, second},
			answers:     map[string]answer{firstToken: unregistered, secondToken: accepted},
			wantDeleted: []uuid.UUID{first.ID},
		},
		{
			name:        "only dead tokens is not an error",
			devices:     []db.Device{first, second},
			answers:     map[string]answer{firstToken: unregistered, secondToken: unregistered},
			wantDeleted: []uuid.UUID{first.ID, second.ID},
		},
		{
			name:    "all transient failures return an error",
			devices: []db.Device{first, second},
			answers: map[string]answer{firstToken: unavailable, secondToken: fcmAnswer(http.StatusTooManyRequests, "RESOURCE_EXHAUSTED", "QUOTA_EXCEEDED", "")},
			wantErr: true,
		},
		{
			name:        "a dead token next to a transient failure is deleted and the send is retried",
			devices:     []db.Device{first, second},
			answers:     map[string]answer{firstToken: unregistered, secondToken: unavailable},
			wantDeleted: []uuid.UUID{first.ID},
			wantErr:     true,
		},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			fake := newFakeFCM(t, test.answers)
			store := newStore(overdueAppointment(fido), test.devices...)
			firebase := newSender(t, store, fake.URL, fake.Client(), sendTimeout)

			err := firebase.Send(t.Context(), notification(notify.KindAppointmentOverdue))

			assert.Equal(t, test.wantErr, err != nil)
			assert.Len(t, fake.requests, len(test.devices))
			var deleted []uuid.UUID
			for _, call := range store.DeleteDeviceCalls() {
				deleted = append(deleted, call.ID)
			}
			assert.ElementsMatch(t, test.wantDeleted, deleted)
			assert.NotContains(t, firebase.logs.String()+fmt.Sprint(err), "secret")
		})
	}
}

func TestFirebaseTokenErrors(t *testing.T) {
	const invalidArgument = "INVALID_ARGUMENT"
	tests := []struct {
		name     string
		answer   answer
		wantDead bool
	}{
		{name: "unregistered", answer: unregistered, wantDead: true},
		{name: "token of another sender", answer: fcmAnswer(http.StatusForbidden, "PERMISSION_DENIED", "SENDER_ID_MISMATCH", ""), wantDead: true},
		{name: "malformed token", answer: fcmAnswer(http.StatusBadRequest, invalidArgument, invalidArgument, ""), wantDead: true},
		{name: "malformed token named as the bad field", answer: fcmAnswer(http.StatusBadRequest, invalidArgument, invalidArgument, fmt.Sprintf(badField, "message.token")), wantDead: true},
		{name: "invalid payload", answer: fcmAnswer(http.StatusBadRequest, invalidArgument, invalidArgument, fmt.Sprintf(badField, "message.data[0].value"))},
		{name: "invalid web push key", answer: fcmAnswer(http.StatusUnauthorized, "UNAUTHENTICATED", "THIRD_PARTY_AUTH_ERROR", "")},
		{name: "internal error", answer: fcmAnswer(http.StatusInternalServerError, "INTERNAL", "INTERNAL", "")},
		{name: "unknown project", answer: answer{status: http.StatusNotFound, body: `{"error":{"code":404,"status":"NOT_FOUND"}}`}},
		{name: "body that is not json", answer: answer{status: http.StatusBadGateway, body: "<html>"}},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			fake := newFakeFCM(t, map[string]answer{firstToken: test.answer})
			store := newStore(overdueAppointment(fido), device(firstToken, db.DeviceLocaleIt))
			firebase := newSender(t, store, fake.URL, fake.Client(), sendTimeout)

			err := firebase.Send(t.Context(), notification(notify.KindAppointmentOverdue))

			if test.wantDead {
				require.NoError(t, err)
				assert.Len(t, store.DeleteDeviceCalls(), 1)

				return
			}
			require.Error(t, err)
			assert.Empty(t, store.DeleteDeviceCalls())
		})
	}
}

func TestFirebaseSlowDevice(t *testing.T) {
	first, second := device(firstToken, db.DeviceLocaleIt), device(secondToken, db.DeviceLocaleIt)

	t.Run("does not stop the other devices", func(t *testing.T) {
		fake := newFakeFCM(t, map[string]answer{firstToken: {hang: true}, secondToken: accepted})
		firebase := newSender(t, newStore(overdueAppointment(fido), first, second), fake.URL, fake.Client(), shortTimeout)

		require.NoError(t, firebase.Send(t.Context(), notification(notify.KindAppointmentOverdue)))
	})

	t.Run("alone is a transient failure", func(t *testing.T) {
		fake := newFakeFCM(t, map[string]answer{firstToken: {hang: true}})
		store := newStore(overdueAppointment(fido), first)
		firebase := newSender(t, store, fake.URL, fake.Client(), shortTimeout)

		err := firebase.Send(t.Context(), notification(notify.KindAppointmentOverdue))

		require.ErrorIs(t, err, context.DeadlineExceeded)
		assert.Empty(t, store.DeleteDeviceCalls())
	})
}

func TestFirebaseStore(t *testing.T) {
	newFailing := func(t *testing.T, change func(store *notifymock.MockStore)) (sender, *fakeFCM) {
		t.Helper()
		fake := newFakeFCM(t, map[string]answer{firstToken: unregistered})
		store := newStore(overdueAppointment(fido), device(firstToken, db.DeviceLocaleIt))
		change(store)

		return newSender(t, store, fake.URL, fake.Client(), sendTimeout), fake
	}
	failAppointment := func(failure error) func(*notifymock.MockStore) {
		return func(store *notifymock.MockStore) {
			store.GetOverdueAppointmentFunc = func(context.Context, db.GetOverdueAppointmentParams) (db.GetOverdueAppointmentRow, error) {
				return db.GetOverdueAppointmentRow{}, failure
			}
		}
	}

	t.Run("skips silently when the status changed in the meantime", func(t *testing.T) {
		firebase, fake := newFailing(t, failAppointment(pgx.ErrNoRows))

		require.NoError(t, firebase.Send(t.Context(), notification(notify.KindAppointmentOverdue)))
		assert.Empty(t, fake.requests)
		assert.Empty(t, firebase.logs.String())
	})

	t.Run("returns the error of reading the appointment", func(t *testing.T) {
		firebase, fake := newFailing(t, failAppointment(errStore))

		require.ErrorIs(t, firebase.Send(t.Context(), notification(notify.KindAppointmentOverdue)), errStore)
		assert.Empty(t, fake.requests)
	})

	t.Run("returns the error of reading the devices", func(t *testing.T) {
		firebase, _ := newFailing(t, func(store *notifymock.MockStore) {
			store.ListUserDevicesFunc = func(context.Context, uuid.UUID) ([]db.Device, error) { return nil, errStore }
		})

		require.ErrorIs(t, firebase.Send(t.Context(), notification(notify.KindAppointmentOverdue)), errStore)
	})

	t.Run("a dead token that cannot be deleted is logged", func(t *testing.T) {
		firebase, _ := newFailing(t, func(store *notifymock.MockStore) {
			store.DeleteDeviceFunc = func(context.Context, uuid.UUID) error { return errStore }
		})

		require.NoError(t, firebase.Send(t.Context(), notification(notify.KindAppointmentOverdue)))
		assert.Contains(t, firebase.logs.String(), errStore.Error())
	})
}

func newServiceAccount(t *testing.T, tokenURL string) config.ServiceAccount {
	t.Helper()
	key, err := rsa.GenerateKey(rand.Reader, keyBits)
	require.NoError(t, err)
	encoded := pem.EncodeToMemory(&pem.Block{Type: "RSA PRIVATE KEY", Bytes: x509.MarshalPKCS1PrivateKey(key)})

	return config.ServiceAccount{ClientEmail: "push@example.com", PrivateKeyID: "key-id", PrivateKey: string(encoded), TokenURI: tokenURL}
}

func newTokenServer(t *testing.T, reply answer) *httptest.Server {
	t.Helper()
	tokens := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(reply.status)
		_, err := w.Write([]byte(reply.body))
		assert.NoError(t, err)
	}))
	t.Cleanup(tokens.Close)

	return tokens
}

func TestFirebaseClient(t *testing.T) {
	t.Run("sends the access token obtained with the service account", func(t *testing.T) {
		tokens := newTokenServer(t, answer{status: http.StatusOK, body: `{"access_token":"` + accessToken + `","token_type":"Bearer","expires_in":3600}`})
		fake := newFakeFCM(t, map[string]answer{firstToken: accepted})
		client := notify.NewFirebaseClient(t.Context(), newServiceAccount(t, tokens.URL), sendTimeout)
		firebase := newSender(t, newStore(overdueAppointment(fido), device(firstToken, db.DeviceLocaleIt)), fake.URL, client, sendTimeout)

		require.NoError(t, firebase.Send(t.Context(), notification(notify.KindAppointmentOverdue)))

		require.Len(t, fake.requests, 1)
		assert.Equal(t, "Bearer "+accessToken, fake.requests[0].header.Get("Authorization"))
	})

	t.Run("a refused service account is a retryable error that keeps the devices", func(t *testing.T) {
		tokens := newTokenServer(t, answer{status: http.StatusUnauthorized, body: `{"error":"invalid_grant"}`})
		fake := newFakeFCM(t, nil)
		account := newServiceAccount(t, tokens.URL)
		store := newStore(overdueAppointment(fido), device(firstToken, db.DeviceLocaleIt))
		firebase := newSender(t, store, fake.URL, notify.NewFirebaseClient(t.Context(), account, sendTimeout), sendTimeout)

		err := firebase.Send(t.Context(), notification(notify.KindAppointmentOverdue))

		require.Error(t, err)
		assert.NotContains(t, err.Error(), account.PrivateKey)
		assert.NotContains(t, err.Error(), firstToken)
		assert.Empty(t, fake.requests)
		assert.Empty(t, store.DeleteDeviceCalls())
	})
}
