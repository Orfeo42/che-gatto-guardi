package main

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"net"
	"net/http"
	"os"
	"os/signal"
	"strconv"
	"sync"
	"syscall"
	"time"
	_ "time/tzdata"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/appointments"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/calendar"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/customers"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/devices"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/dogs"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/health"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/identity"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/invoices"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/migrate"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/notify"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/overdue"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/prices"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/seed"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/server"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/services"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/settings"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/storage"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/users"
)

const (
	shutdownTimeout   = 10 * time.Second
	readHeaderTimeout = 5 * time.Second
	readTimeout       = 30 * time.Second
	idleTimeout       = 60 * time.Second
	pushTimeout       = 10 * time.Second
	serverCount       = 2

	migrateWaitInterval   = 2 * time.Second
	migrateAttemptTimeout = 5 * time.Second
	migrateWaitLimit      = 2 * time.Minute

	commandServe   = ""
	commandMigrate = "migrate"
	commandSeed    = "seed"
)

type unknownCommandError struct {
	arguments     []string
	validCommands []string
}

func (e *unknownCommandError) Error() string {
	return "unknown command"
}

func main() {
	slog.SetDefault(slog.New(slog.NewJSONHandler(os.Stdout, nil)))

	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)

	command, err := dispatch(ctx, os.Args[1:])
	stop()
	if err != nil {
		var commandErr *unknownCommandError
		if errors.As(err, &commandErr) {
			slog.LogAttrs(context.Background(), slog.LevelError, "unknown command",
				slog.Any("arguments", commandErr.arguments),
				slog.Any("valid_commands", commandErr.validCommands),
			)
			os.Exit(1)
		}

		attrs := []slog.Attr{slog.Any("error", err)}
		var valueErr *config.ValueError
		if errors.As(err, &valueErr) {
			attrs = append(attrs, slog.String("variable", valueErr.Variable), slog.String("value", valueErr.Value), slog.Any("reason", valueErr.Err))
		}
		switch command {
		case commandMigrate:
			slog.LogAttrs(context.Background(), slog.LevelError, "migrate failed", attrs...)
		case commandSeed:
			slog.LogAttrs(context.Background(), slog.LevelError, "seed failed", attrs...)
		default:
			slog.LogAttrs(context.Background(), slog.LevelError, "api stopped with error", attrs...)
		}
		os.Exit(1)
	}
}

func dispatch(ctx context.Context, args []string) (string, error) {
	switch {
	case len(args) == 0:
		return commandServe, run(ctx)
	case len(args) == 1 && args[0] == commandMigrate:
		cfg := config.Load()
		if err := cfg.ValidateMigrate(); err != nil {
			return commandMigrate, fmt.Errorf("validate config: %w", err)
		}
		wait := migrate.Wait{
			Interval:       migrateWaitInterval,
			AttemptTimeout: migrateAttemptTimeout,
			Limit:          migrateWaitLimit,
		}
		if err := migrate.Up(ctx, cfg.Postgres(), wait); err != nil {
			return commandMigrate, fmt.Errorf("migrate database: %w", err)
		}

		return commandMigrate, nil
	case len(args) == 1 && args[0] == commandSeed:
		cfg := config.Load()
		if err := cfg.ValidateSeed(); err != nil {
			return commandSeed, fmt.Errorf("validate config: %w", err)
		}
		pool, err := db.NewPool(ctx, cfg.Postgres())
		if err != nil {
			return commandSeed, fmt.Errorf("connect database: %w", err)
		}
		defer pool.Close()
		if err = seed.Run(ctx, pool, seed.Params{
			User:     cfg.LocalUser(),
			Currency: cfg.DefaultCurrency(),
			Location: cfg.TimeZone(),
			Now:      time.Now(),
		}); err != nil {
			return commandSeed, fmt.Errorf("seed database: %w", err)
		}

		return commandSeed, nil
	default:
		return "", &unknownCommandError{arguments: args, validCommands: []string{commandMigrate, commandSeed}}
	}
}

func run(ctx context.Context) error {
	cfg := config.Load()
	if err := cfg.Validate(); err != nil {
		return fmt.Errorf("validate config: %w", err)
	}

	healthServer := &http.Server{
		Addr:              ":" + strconv.Itoa(cfg.HealthPort()),
		Handler:           health.New(),
		ReadHeaderTimeout: readHeaderTimeout,
	}
	healthListener, err := net.Listen("tcp", healthServer.Addr)
	if err != nil {
		return fmt.Errorf("listen health server: %w", err)
	}
	defer func() { _ = healthListener.Close() }()

	apiServer := &http.Server{
		Addr:              ":" + strconv.Itoa(cfg.APIPort()),
		ReadHeaderTimeout: readHeaderTimeout,
		ReadTimeout:       readTimeout,
		IdleTimeout:       idleTimeout,
	}
	apiListener, err := net.Listen("tcp", apiServer.Addr)
	if err != nil {
		return fmt.Errorf("listen api server: %w", err)
	}
	defer func() { _ = apiListener.Close() }()

	pool, err := db.NewPool(ctx, cfg.Postgres())
	if err != nil {
		return fmt.Errorf("connect database: %w", err)
	}
	defer pool.Close()

	queries := db.New(pool)
	local, err := identity.NewLocal(ctx, queries, cfg.LocalUser())
	if err != nil {
		return fmt.Errorf("init local identity: %w", err)
	}
	domain := server.Handlers{
		Users:        users.NewHandlers(queries),
		Settings:     settings.NewHandlers(cfg.DefaultCurrency(), cfg.Firebase()),
		Devices:      devices.NewHandlers(queries),
		Customers:    customers.NewHandlers(pool),
		Services:     services.NewHandlers(pool, cfg.DefaultCurrency()),
		Prices:       prices.NewHandlers(pool, cfg.DefaultCurrency()),
		Dogs:         dogs.NewHandlers(pool, storage.NewS3(cfg.S3())),
		Appointments: appointments.NewHandlers(pool, calendar.Noop{}, cfg.DefaultCurrency(), cfg.TimeZone()),
		Invoices:     invoices.NewHandlers(pool, cfg.DefaultCurrency(), cfg.TimeZone()),
	}
	apiServer.Handler, err = server.New(domain, local, cfg.WebOrigin())
	if err != nil {
		return fmt.Errorf("build api handler: %w", err)
	}

	serveErr := make(chan error, serverCount)
	go func() {
		serveErr <- fmt.Errorf("health server: %w", healthServer.Serve(healthListener))
	}()
	go func() {
		serveErr <- fmt.Errorf("api server: %w", apiServer.Serve(apiListener))
	}()
	jobCtx, cancelJobs := context.WithCancel(ctx)
	var jobs sync.WaitGroup
	defer jobs.Wait()
	defer cancelJobs()
	jobs.Go(func() {
		overdue.NewJob(overdue.JobParams{
			Store:    overdue.NewStore(pool, cfg.OverdueReminderDelay()),
			Notifier: newNotifier(cfg, queries),
			Interval: cfg.OverdueCheckInterval(),
			Logger:   slog.Default(),
		}).Run(jobCtx)
	})
	slog.InfoContext(ctx, "servers listening", slog.Int("health_port", cfg.HealthPort()), slog.Int("api_port", cfg.APIPort()))

	select {
	case err := <-serveErr:
		return err
	case <-ctx.Done():
	}

	slog.InfoContext(ctx, "shutting down")
	shutdownCtx, cancel := context.WithTimeout(context.WithoutCancel(ctx), shutdownTimeout)
	defer cancel()
	if err := healthServer.Shutdown(shutdownCtx); err != nil {
		return fmt.Errorf("shutdown health server: %w", err)
	}
	if err := apiServer.Shutdown(shutdownCtx); err != nil {
		return fmt.Errorf("shutdown api server: %w", err)
	}
	for range serverCount {
		if err := <-serveErr; !errors.Is(err, http.ErrServerClosed) {
			return err
		}
	}

	return nil
}

func newNotifier(cfg config.Config, queries *db.Queries) notify.Notifier {
	firebase := cfg.Firebase()
	if firebase == nil {
		return notify.NewLog(slog.Default())
	}

	client := &http.Client{}

	return notify.NewFirebase(notify.FirebaseParams{
		Store:     queries,
		Client:    client,
		Tokens:    notify.NewServiceAccountTokens(firebase.ServiceAccount, client, pushTimeout),
		BaseURL:   notify.FirebaseBaseURL,
		ProjectID: firebase.ProjectID,
		Location:  cfg.TimeZone(),
		Timeout:   pushTimeout,
		Logger:    slog.Default(),
	})
}
