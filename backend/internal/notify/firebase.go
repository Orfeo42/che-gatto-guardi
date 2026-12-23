package notify

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"net/http"
	"sync"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
)

//go:generate go tool moq -rm -out notifymock/store_mock.go -pkg notifymock . Store:MockStore
type Store interface {
	ListUserDevices(ctx context.Context, userID uuid.UUID) ([]db.Device, error)
	GetOverdueAppointment(ctx context.Context, arg db.GetOverdueAppointmentParams) (db.GetOverdueAppointmentRow, error)
	DeleteDevice(ctx context.Context, id uuid.UUID) error
}

type FirebaseParams struct {
	Store     Store
	Client    *http.Client
	Tokens    AccessTokens
	BaseURL   string
	ProjectID string
	Location  *time.Location
	Timeout   time.Duration
	Logger    *slog.Logger
}

type Firebase struct {
	store    Store
	client   *http.Client
	tokens   AccessTokens
	endpoint string
	location *time.Location
	timeout  time.Duration
	logger   *slog.Logger
}

var _ Notifier = (*Firebase)(nil)

func NewFirebase(params FirebaseParams) *Firebase {
	return &Firebase{
		store:    params.Store,
		client:   params.Client,
		tokens:   params.Tokens,
		endpoint: sendURL(params.BaseURL, params.ProjectID),
		location: params.Location,
		timeout:  params.Timeout,
		logger:   params.Logger,
	}
}

func (f *Firebase) Send(ctx context.Context, n Notification) error {
	devices, err := f.store.ListUserDevices(ctx, n.UserID)
	if err != nil {
		return fmt.Errorf("list user devices: %w", err)
	}
	if len(devices) == 0 {
		return nil
	}

	accessToken, err := f.tokens.AccessToken(ctx)
	if err != nil {
		return fmt.Errorf("get access token: %w", err)
	}
	appointment, err := f.store.GetOverdueAppointment(ctx, db.GetOverdueAppointmentParams{ID: n.AppointmentID, UserID: n.UserID})
	if errors.Is(err, pgx.ErrNoRows) {
		return nil
	}
	if err != nil {
		return fmt.Errorf("get overdue appointment: %w", err)
	}

	results := f.sendAll(ctx, devices, func(sendCtx context.Context, device db.Device) error {
		message := newFCMRequest(device.Token, render(n.Kind, appointment, device.Locale, f.location))

		return postMessage(sendCtx, f.client, f.endpoint, accessToken, message)
	})

	return f.settle(ctx, devices, results)
}

func (f *Firebase) sendAll(ctx context.Context, devices []db.Device, send func(context.Context, db.Device) error) []error {
	results := make([]error, len(devices))
	var wg sync.WaitGroup
	for i, device := range devices {
		wg.Go(func() {
			sendCtx, cancel := context.WithTimeout(ctx, f.timeout)
			defer cancel()
			results[i] = send(sendCtx, device)
		})
	}
	wg.Wait()

	return results
}

func (f *Firebase) settle(ctx context.Context, devices []db.Device, results []error) error {
	accepted := false
	var failures []error
	for i, err := range results {
		var rejection *fcmError
		switch {
		case err == nil:
			accepted = true
		case errors.As(err, &rejection) && rejection.deadDevice:
			f.forget(ctx, devices[i].ID, rejection)
		default:
			failures = append(failures, fmt.Errorf("send to device %s: %w", devices[i].ID, err))
		}
	}
	if !accepted {
		return errors.Join(failures...)
	}

	if len(failures) > 0 {
		f.logger.WarnContext(ctx, "notification not delivered to every device", slog.Any("error", errors.Join(failures...)))
	}

	return nil
}

func (f *Firebase) forget(ctx context.Context, deviceID uuid.UUID, rejection *fcmError) {
	attrs := []slog.Attr{slog.String("device_id", deviceID.String()), slog.String("code", rejection.code)}
	if err := f.store.DeleteDevice(ctx, deviceID); err != nil {
		f.logger.LogAttrs(ctx, slog.LevelWarn, "delete unreachable device failed", append(attrs, slog.Any("error", err))...)

		return
	}

	f.logger.LogAttrs(ctx, slog.LevelInfo, "unreachable device deleted", attrs...)
}
