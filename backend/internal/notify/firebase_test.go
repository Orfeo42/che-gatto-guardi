package notify_test

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"testing/synctest"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgtype"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config/configtest"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/notify"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/notify/notifymock"
)

const (
	projectID    = "test-project"
	baseURL      = "https://fcm.example.com"
	retries      = 4
	sendPath     = "/v1/projects/test-project/messages:send"
	timezone     = "Europe/Rome"
	serviceName  = "Passeggiata"
	fido         = "Fido"
	luna         = "Luna"
	argo         = "Argo"
	sendTimeout  = 5 * time.Second
	shortTimeout = 50 * time.Millisecond

	firstFID    = "first-secret-fid"
	secondFID   = "second-secret-fid"
	accessToken = "access-secret-token"

	maxMessageBytes  = 4096
	longestNameRunes = 200
	manyDogs         = 40

	fcmErrorBody = `{"error":{"code":%d,"message":"rejected","status":%q,"details":[{"@type":"type.googleapis.com/google.firebase.fcm.v1.FcmError","errorCode":%q}%s]}}`
	badField     = `,{"@type":"type.googleapis.com/google.rpc.BadRequest","fieldViolations":[{"field":%q,"description":"invalid"}]}`
)

var (
	appointmentID = uuid.MustParse("0190a5a0-0000-7000-8000-000000000001")
	errStore      = errors.New("store failed")
	errToken      = errors.New("token failed")

	accepted     = answer{status: http.StatusOK, body: `{"name":"projects/test-project/messages/1"}`}
	unregistered = fcmAnswer(http.StatusNotFound, "NOT_FOUND", "UNREGISTERED", "")
	unavailable  = fcmAnswer(http.StatusServiceUnavailable, "UNAVAILABLE", "UNAVAILABLE", "")
)

type answer struct {
	status int
	body   string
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
	fake.Server = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		sent := sentRequest{method: r.Method, path: r.URL.Path, header: r.Header.Clone()}
		var buffer bytes.Buffer
		_, err := buffer.ReadFrom(r.Body)
		assert.NoError(t, err)
		sent.raw = buffer.Bytes()
		assert.NoError(t, json.Unmarshal(sent.raw, &sent.body))
		var fid string
		assert.NoError(t, json.Unmarshal(sent.body.Message["fid"], &fid))
		fake.mu.Lock()
		fake.requests = append(fake.requests, sent)
		fake.mu.Unlock()

		reply := answers[fid]
		w.WriteHeader(reply.status)
		_, err = w.Write([]byte(reply.body))
		assert.NoError(t, err)
	}))
	t.Cleanup(fake.Close)

	return fake
}

func device(fid string, locale db.DeviceLocale) db.Device {
	return db.Device{ID: uuid.New(), Token: fid, Platform: db.DevicePlatformAndroid, Locale: locale}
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
		ListPendingDevicesFunc: func(context.Context, db.ListPendingDevicesParams) ([]db.Device, error) { return devices, nil },
		GetOverdueAppointmentFunc: func(context.Context, db.GetOverdueAppointmentParams) (db.GetOverdueAppointmentRow, error) {
			return appointment, nil
		},
		RecordDeliveryFunc: func(context.Context, db.RecordDeliveryParams) error { return nil },
		DeleteDeviceFunc:   func(context.Context, uuid.UUID) error { return nil },
	}
}

type sender struct {
	*notify.Firebase
	tokens *notifymock.MockAccessTokens
	logs   *bytes.Buffer
}

func newSender(t *testing.T, store notify.Store, baseURL string, client *http.Client, timeout time.Duration) sender {
	t.Helper()
	location, err := time.LoadLocation(timezone)
	require.NoError(t, err)
	logs := &bytes.Buffer{}

	tokens := &notifymock.MockAccessTokens{
		AccessTokenFunc: func(context.Context) (string, error) { return accessToken, nil },
	}

	return sender{logs: logs, tokens: tokens, Firebase: notify.NewFirebase(notify.FirebaseParams{
		Store:     store,
		Client:    client,
		Tokens:    tokens,
		BaseURL:   baseURL,
		ProjectID: projectID,
		Location:  location,
		Timeout:   timeout,
		Logger:    slog.New(slog.NewJSONHandler(logs, nil)),
	})}
}

func notification(kind notify.Kind) notify.Notification {
	return notify.Notification{ID: uuid.New(), Kind: kind, UserID: uuid.New(), AppointmentID: appointmentID}
}

func sendOne(t *testing.T, kind notify.Kind, appointment db.GetOverdueAppointmentRow, locale db.DeviceLocale) sentRequest {
	t.Helper()
	fake := newFakeFCM(t, map[string]answer{firstFID: accepted})
	firebase := newSender(t, newStore(appointment, device(firstFID, locale)), fake.URL, fake.Client(), sendTimeout)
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
	assert.JSONEq(t, `"first-secret-fid"`, string(request.body.Message["fid"]))
	assert.NotContains(t, request.body.Message, "token")
	assert.JSONEq(t, `{"priority":"HIGH","ttl":"86400s"}`, string(request.body.Message["android"]))
	assert.JSONEq(t, `{"headers":{"Urgency":"high","TTL":"86400"}}`, string(request.body.Message["webpush"]))
	assert.NotContains(t, request.body.Message, "notification")
}

func TestFirebaseTexts(t *testing.T) {
	t.Run("italian overdue message", func(t *testing.T) {
		data := sentData(t, sendOne(t, notify.KindAppointmentOverdue, overdueAppointment(fido, luna), db.DeviceLocaleIt))

		assert.Equal(t, map[string]string{
			"kind":                "appointment_overdue",
			"appointment_id":      appointmentID.String(),
			"title":               "Appuntamento terminato",
			"body":                "Passeggiata con Fido e Luna, 23/12 10:00–11:00. È stato fatto?",
			"done_label":          "Fatto",
			"no_show_label":       "Non presentato",
			"done_message":        "Appuntamento segnato come completato.",
			"no_show_message":     "Appuntamento segnato come non presentato.",
			"changed_message":     "Lo stato era già stato cambiato: non è stato modificato nulla.",
			"not_started_message": "L'appuntamento è stato spostato e non è ancora iniziato.",
			"failed_message":      "Salvataggio non confermato. Apri l'appuntamento per controllare.",
		}, data)
	})

	t.Run("english reminder message", func(t *testing.T) {
		data := sentData(t, sendOne(t, notify.KindAppointmentReminder, overdueAppointment(fido, luna, argo), db.DeviceLocaleEn))

		assert.Equal(t, map[string]string{
			"kind":                "appointment_reminder",
			"appointment_id":      appointmentID.String(),
			"title":               "Reminder: appointment still open",
			"body":                "Passeggiata with Fido, Luna and Argo, 23 Dec 10:00–11:00. Was it done?",
			"done_label":          "Done",
			"no_show_label":       "No-show",
			"done_message":        "Appointment marked as done.",
			"no_show_message":     "Appointment marked as no-show.",
			"changed_message":     "The status had already been changed: nothing was modified.",
			"not_started_message": "The appointment was moved and has not started yet.",
			"failed_message":      "Saving not confirmed. Open the appointment to check.",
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
	first, second := device(firstFID, db.DeviceLocaleIt), device(secondFID, db.DeviceLocaleEn)

	tests := []struct {
		name        string
		devices     []db.Device
		answers     map[string]answer
		wantSaved   []uuid.UUID
		wantDeleted []uuid.UUID
		wantErr     bool
	}{
		{name: "no devices is not an error"},
		{
			name:      "every device accepts",
			devices:   []db.Device{first, second},
			answers:   map[string]answer{firstFID: accepted, secondFID: accepted},
			wantSaved: []uuid.UUID{first.ID, second.ID},
		},
		{
			name:      "one accepting device is saved and the other one is retried",
			devices:   []db.Device{first, second},
			answers:   map[string]answer{firstFID: unavailable, secondFID: accepted},
			wantSaved: []uuid.UUID{second.ID},
			wantErr:   true,
		},
		{
			name:        "a dead device is deleted and the other device still gets the message",
			devices:     []db.Device{first, second},
			answers:     map[string]answer{firstFID: unregistered, secondFID: accepted},
			wantSaved:   []uuid.UUID{second.ID},
			wantDeleted: []uuid.UUID{first.ID},
		},
		{
			name:        "only dead devices is not an error",
			devices:     []db.Device{first, second},
			answers:     map[string]answer{firstFID: unregistered, secondFID: unregistered},
			wantDeleted: []uuid.UUID{first.ID, second.ID},
		},
		{
			name:    "all transient failures return an error",
			devices: []db.Device{first, second},
			answers: map[string]answer{firstFID: unavailable, secondFID: fcmAnswer(http.StatusTooManyRequests, "RESOURCE_EXHAUSTED", "QUOTA_EXCEEDED", "")},
			wantErr: true,
		},
		{
			name:        "a dead device next to a transient failure is deleted and the send is retried",
			devices:     []db.Device{first, second},
			answers:     map[string]answer{firstFID: unregistered, secondFID: unavailable},
			wantDeleted: []uuid.UUID{first.ID},
			wantErr:     true,
		},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			fake := newFakeFCM(t, test.answers)
			store := newStore(overdueAppointment(fido), test.devices...)
			firebase := newSender(t, store, fake.URL, fake.Client(), sendTimeout)

			sent := notification(notify.KindAppointmentOverdue)
			err := firebase.Send(t.Context(), sent)

			assert.Equal(t, test.wantErr, err != nil)
			assert.Len(t, fake.requests, len(test.devices))
			var deleted []uuid.UUID
			for _, call := range store.DeleteDeviceCalls() {
				deleted = append(deleted, call.ID)
			}
			assert.ElementsMatch(t, test.wantDeleted, deleted)
			var saved []uuid.UUID
			for _, call := range store.RecordDeliveryCalls() {
				assert.Equal(t, sent.ID, call.Arg.NotificationID)
				saved = append(saved, call.Arg.DeviceID)
			}
			assert.ElementsMatch(t, test.wantSaved, saved)
			assert.NotContains(t, firebase.logs.String()+fmt.Sprint(err), "secret")
		})
	}
}

func TestFirebaseDeviceErrors(t *testing.T) {
	const invalidArgument = "INVALID_ARGUMENT"
	tests := []struct {
		name       string
		answer     answer
		wantDead   bool
		wantConfig bool
	}{
		{name: "unregistered", answer: unregistered, wantDead: true},
		{name: "device of another sender", answer: fcmAnswer(http.StatusForbidden, "PERMISSION_DENIED", "SENDER_ID_MISMATCH", "")},
		{name: "invalid argument that names the fid", answer: fcmAnswer(http.StatusBadRequest, invalidArgument, invalidArgument, fmt.Sprintf(badField, "message.fid")), wantDead: true},
		{name: "invalid argument without field details", answer: fcmAnswer(http.StatusBadRequest, invalidArgument, invalidArgument, "")},
		{name: "invalid argument that names the fid and the payload", answer: fcmAnswer(http.StatusBadRequest, invalidArgument, invalidArgument, fmt.Sprintf(badField, "message.fid")+fmt.Sprintf(badField, "message.data[0].value"))},
		{name: "invalid payload", answer: fcmAnswer(http.StatusBadRequest, invalidArgument, invalidArgument, fmt.Sprintf(badField, "message.data[0].value"))},
		{name: "invalid web push key", answer: fcmAnswer(http.StatusUnauthorized, "UNAUTHENTICATED", "THIRD_PARTY_AUTH_ERROR", ""), wantConfig: true},
		{name: "service account without permission", answer: answer{status: http.StatusForbidden, body: `{"error":{"code":403,"status":"PERMISSION_DENIED"}}`}, wantConfig: true},
		{name: "unauthorized with a body that is not json", answer: answer{status: http.StatusUnauthorized, body: "<html>"}, wantConfig: true},
		{name: "internal error", answer: fcmAnswer(http.StatusInternalServerError, "INTERNAL", "INTERNAL", "")},
		{name: "unknown project", answer: answer{status: http.StatusNotFound, body: `{"error":{"code":404,"status":"NOT_FOUND"}}`}},
		{name: "body that is not json", answer: answer{status: http.StatusBadGateway, body: "<html>"}},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			fake := newFakeFCM(t, map[string]answer{firstFID: test.answer})
			store := newStore(overdueAppointment(fido), device(firstFID, db.DeviceLocaleIt))
			firebase := newSender(t, store, fake.URL, fake.Client(), sendTimeout)

			err := firebase.Send(t.Context(), notification(notify.KindAppointmentOverdue))

			if test.wantDead {
				require.NoError(t, err)
				assert.Len(t, store.DeleteDeviceCalls(), 1)

				return
			}
			require.Error(t, err)
			assert.Empty(t, store.DeleteDeviceCalls())
			assert.Equal(t, test.wantConfig, errors.Is(err, notify.ErrConfiguration))
		})
	}
}

type roundTripper func(*http.Request) (*http.Response, error)

func (f roundTripper) RoundTrip(request *http.Request) (*http.Response, error) { return f(request) }

func hangingClient(t *testing.T, hanging ...string) *http.Client {
	t.Helper()

	return &http.Client{Transport: roundTripper(func(request *http.Request) (*http.Response, error) {
		body, err := io.ReadAll(request.Body)
		if err != nil {
			return nil, err
		}
		for _, token := range hanging {
			if strings.Contains(string(body), token) {
				<-request.Context().Done()

				return nil, request.Context().Err()
			}
		}

		return &http.Response{StatusCode: http.StatusOK, Body: http.NoBody}, nil
	})}
}

func TestFirebaseSlowDevice(t *testing.T) {
	first, second := device(firstFID, db.DeviceLocaleIt), device(secondFID, db.DeviceLocaleIt)

	t.Run("does not stop the other devices", func(t *testing.T) {
		synctest.Test(t, func(t *testing.T) {
			store := newStore(overdueAppointment(fido), first, second)
			firebase := newSender(t, store, baseURL, hangingClient(t, firstFID), sendTimeout)

			require.ErrorIs(t, firebase.Send(t.Context(), notification(notify.KindAppointmentOverdue)), context.DeadlineExceeded)
			require.Len(t, store.RecordDeliveryCalls(), 1)
			assert.Equal(t, second.ID, store.RecordDeliveryCalls()[0].Arg.DeviceID)
		})
	})

	t.Run("slow devices time out together with a transient failure", func(t *testing.T) {
		synctest.Test(t, func(t *testing.T) {
			store := newStore(overdueAppointment(fido), first, second)
			firebase := newSender(t, store, baseURL, hangingClient(t, firstFID, secondFID), sendTimeout)
			start := time.Now()

			err := firebase.Send(t.Context(), notification(notify.KindAppointmentOverdue))

			require.ErrorIs(t, err, context.DeadlineExceeded)
			assert.Equal(t, sendTimeout, time.Since(start))
			assert.Empty(t, store.DeleteDeviceCalls())
		})
	})
}

func TestFirebaseStore(t *testing.T) {
	t.Run("reads the devices of the user and the notified appointment", func(t *testing.T) {
		fake := newFakeFCM(t, map[string]answer{firstFID: accepted})
		store := newStore(overdueAppointment(fido), device(firstFID, db.DeviceLocaleIt))
		sent := notification(notify.KindAppointmentOverdue)

		require.NoError(t, newSender(t, store, fake.URL, fake.Client(), sendTimeout).Send(t.Context(), sent))

		require.Len(t, store.ListPendingDevicesCalls(), 1)
		assert.Equal(t, db.ListPendingDevicesParams{NotificationID: sent.ID, UserID: sent.UserID}, store.ListPendingDevicesCalls()[0].Arg)
		require.Len(t, store.GetOverdueAppointmentCalls(), 1)
		assert.Equal(t, db.GetOverdueAppointmentParams{ID: sent.AppointmentID, UserID: sent.UserID}, store.GetOverdueAppointmentCalls()[0].Arg)
	})

	newFailing := func(t *testing.T, change func(store *notifymock.MockStore)) (sender, *fakeFCM) {
		t.Helper()
		fake := newFakeFCM(t, map[string]answer{firstFID: unregistered})
		store := newStore(overdueAppointment(fido), device(firstFID, db.DeviceLocaleIt))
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
			store.ListPendingDevicesFunc = func(context.Context, db.ListPendingDevicesParams) ([]db.Device, error) { return nil, errStore }
		})

		require.ErrorIs(t, firebase.Send(t.Context(), notification(notify.KindAppointmentOverdue)), errStore)
	})

	t.Run("a dead device that cannot be deleted is logged", func(t *testing.T) {
		firebase, _ := newFailing(t, func(store *notifymock.MockStore) {
			store.DeleteDeviceFunc = func(context.Context, uuid.UUID) error { return errStore }
		})

		require.NoError(t, firebase.Send(t.Context(), notification(notify.KindAppointmentOverdue)))
		assert.Contains(t, firebase.logs.String(), errStore.Error())
	})
}

func TestFirebaseRecordsDeliveries(t *testing.T) {
	newRecording := func(t *testing.T, record func(context.Context, db.RecordDeliveryParams) error) sender {
		t.Helper()
		fake := newFakeFCM(t, map[string]answer{firstFID: accepted})
		store := newStore(overdueAppointment(fido), device(firstFID, db.DeviceLocaleIt))
		store.RecordDeliveryFunc = record

		return newSender(t, store, fake.URL, fake.Client(), sendTimeout)
	}

	t.Run("a delivery that cannot be saved is logged and not sent again", func(t *testing.T) {
		firebase := newRecording(t, func(context.Context, db.RecordDeliveryParams) error { return errStore })

		require.NoError(t, firebase.Send(t.Context(), notification(notify.KindAppointmentOverdue)))
		assert.Contains(t, firebase.logs.String(), errStore.Error())
	})

	t.Run("an accepted message is saved during a shutdown", func(t *testing.T) {
		ctx, cancel := context.WithCancel(t.Context())
		defer cancel()
		client := &http.Client{Transport: roundTripper(func(*http.Request) (*http.Response, error) {
			cancel()

			return &http.Response{StatusCode: http.StatusOK, Body: http.NoBody}, nil
		})}
		store := newStore(overdueAppointment(fido), device(firstFID, db.DeviceLocaleIt))
		store.RecordDeliveryFunc = func(ctx context.Context, _ db.RecordDeliveryParams) error { return ctx.Err() }
		firebase := newSender(t, store, baseURL, client, sendTimeout)

		require.NoError(t, firebase.Send(ctx, notification(notify.KindAppointmentOverdue)))
		assert.Len(t, store.RecordDeliveryCalls(), 1)
		assert.Empty(t, firebase.logs.String())
	})
}

func newTokenServer(t *testing.T, requests *atomic.Int32, reply answer) *httptest.Server {
	t.Helper()
	tokens := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		requests.Add(1)
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(reply.status)
		_, err := w.Write([]byte(reply.body))
		assert.NoError(t, err)
	}))
	t.Cleanup(tokens.Close)

	return tokens
}

type hangingTokenServer struct {
	*httptest.Server
	reached chan struct{}
	active  atomic.Int32
}

func newHangingTokenServer(t *testing.T) *hangingTokenServer {
	t.Helper()
	server := &hangingTokenServer{reached: make(chan struct{}, retries)}
	server.Server = httptest.NewServer(http.HandlerFunc(func(_ http.ResponseWriter, r *http.Request) {
		server.active.Add(1)
		defer server.active.Add(-1)
		_, err := io.Copy(io.Discard, r.Body)
		assert.NoError(t, err)
		server.reached <- struct{}{}
		<-r.Context().Done()
	}))
	t.Cleanup(server.Close)

	return server
}

func (s *hangingTokenServer) assertAbandoned(t *testing.T) {
	t.Helper()
	assert.Eventually(t, func() bool { return s.active.Load() == 0 }, sendTimeout, time.Millisecond)
}

func TestServiceAccountTokens(t *testing.T) {
	const goodToken = `{"access_token":"` + accessToken + `","token_type":"Bearer","expires_in":3600}`

	t.Run("fetches a token once and reuses it", func(t *testing.T) {
		var requests atomic.Int32
		server := newTokenServer(t, &requests, answer{status: http.StatusOK, body: goodToken})
		tokens := notify.NewServiceAccountTokens(configtest.NewServiceAccount(t, server.URL), server.Client(), sendTimeout)

		for range retries {
			token, err := tokens.AccessToken(t.Context())
			require.NoError(t, err)
			assert.Equal(t, accessToken, token)
		}

		assert.EqualValues(t, 1, requests.Load())
	})

	t.Run("an expired token is fetched again", func(t *testing.T) {
		const expiredToken = `{"access_token":"` + accessToken + `","token_type":"Bearer","expires_in":1}`
		var requests atomic.Int32
		server := newTokenServer(t, &requests, answer{status: http.StatusOK, body: expiredToken})
		tokens := notify.NewServiceAccountTokens(configtest.NewServiceAccount(t, server.URL), server.Client(), sendTimeout)

		for range retries {
			_, err := tokens.AccessToken(t.Context())
			require.NoError(t, err)
		}

		assert.EqualValues(t, retries, requests.Load())
	})

	t.Run("a refused service account is an error without the key", func(t *testing.T) {
		var requests atomic.Int32
		server := newTokenServer(t, &requests, answer{status: http.StatusUnauthorized, body: `{"error":"invalid_grant"}`})
		account := configtest.NewServiceAccount(t, server.URL)

		_, err := notify.NewServiceAccountTokens(account, server.Client(), sendTimeout).AccessToken(t.Context())

		require.ErrorIs(t, err, notify.ErrConfiguration)
		assert.NotContains(t, err.Error(), account.PrivateKey)
	})

	temporary := map[string]int{
		"a server error":    http.StatusServiceUnavailable,
		"a request timeout": http.StatusRequestTimeout,
		"a rate limit":      http.StatusTooManyRequests,
	}
	for name, status := range temporary {
		t.Run(name+" is not a configuration error", func(t *testing.T) {
			var requests atomic.Int32
			server := newTokenServer(t, &requests, answer{status: status, body: `{}`})

			_, err := notify.NewServiceAccountTokens(configtest.NewServiceAccount(t, server.URL), server.Client(), sendTimeout).AccessToken(t.Context())

			require.Error(t, err)
			assert.NotErrorIs(t, err, notify.ErrConfiguration)
		})
	}

	t.Run("a hanging server is abandoned at the timeout on every retry", func(t *testing.T) {
		server := newHangingTokenServer(t)
		tokens := notify.NewServiceAccountTokens(configtest.NewServiceAccount(t, server.URL), server.Client(), shortTimeout)

		for range retries {
			_, err := tokens.AccessToken(t.Context())
			require.ErrorIs(t, err, context.DeadlineExceeded)
		}

		server.assertAbandoned(t)
	})

	t.Run("a hanging server is abandoned when the context is cancelled", func(t *testing.T) {
		server := newHangingTokenServer(t)
		tokens := notify.NewServiceAccountTokens(configtest.NewServiceAccount(t, server.URL), server.Client(), time.Hour)
		ctx, cancel := context.WithCancel(t.Context())
		defer cancel()
		go func() {
			<-server.reached
			cancel()
		}()

		_, err := tokens.AccessToken(ctx)

		require.ErrorIs(t, err, context.Canceled)
		server.assertAbandoned(t)
	})
}

func TestFirebaseAccessToken(t *testing.T) {
	devices := []db.Device{device(firstFID, db.DeviceLocaleIt), device(secondFID, db.DeviceLocaleIt)}

	t.Run("is requested once and sent for every device", func(t *testing.T) {
		fake := newFakeFCM(t, map[string]answer{firstFID: accepted, secondFID: accepted})
		firebase := newSender(t, newStore(overdueAppointment(fido), devices...), fake.URL, fake.Client(), sendTimeout)

		require.NoError(t, firebase.Send(t.Context(), notification(notify.KindAppointmentOverdue)))

		assert.Len(t, firebase.tokens.AccessTokenCalls(), 1)
		require.Len(t, fake.requests, len(devices))
		for _, request := range fake.requests {
			assert.Equal(t, "Bearer "+accessToken, request.header.Get("Authorization"))
		}
	})

	t.Run("failing to get it is a retryable error that keeps the devices", func(t *testing.T) {
		fake := newFakeFCM(t, nil)
		store := newStore(overdueAppointment(fido), devices...)
		firebase := newSender(t, store, fake.URL, fake.Client(), sendTimeout)
		firebase.tokens.AccessTokenFunc = func(context.Context) (string, error) { return "", errToken }

		require.ErrorIs(t, firebase.Send(t.Context(), notification(notify.KindAppointmentOverdue)), errToken)
		assert.Empty(t, fake.requests)
		assert.Empty(t, store.DeleteDeviceCalls())
	})
}
