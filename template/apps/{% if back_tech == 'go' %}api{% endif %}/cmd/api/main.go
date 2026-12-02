// Command api is the single entry point of the back: it reads the
// configuration, builds every dependency by constructor, then serves the API
// (`api`, `api serve`) or applies the migrations (`api migrate`). No business
// logic lives here.
package main

import (
	"context"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"net"
	"net/http"
	"os"
	"os/signal"
	"strconv"
	"syscall"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"

	"api/internal/auth"
	"api/internal/platform/config"
	"api/internal/platform/db"
	"api/internal/platform/logging"
	"api/internal/platform/metrics"
	"api/internal/platform/problem"
	"api/internal/platform/web"
	"api/internal/users"
	"api/migrations"

	// example:begin (make remove-example deletes this block)
	"api/internal/notes"
	// example:end
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM, os.Interrupt)
	defer stop()
	if err := run(ctx, os.Args[1:], os.Getenv, os.Stdout); err != nil {
		// Still one JSON event per line, on the standard output like every log.
		logging.New(os.Stdout, "info").Error("api stopped", "error", err.Error())
		os.Exit(1)
	}
}

// run is main without the process: tests call it with their own arguments,
// environment and output.
func run(ctx context.Context, args []string, getenv func(string) string, stdout io.Writer) error {
	command := "serve"
	if len(args) > 0 {
		command = args[0]
	}
	load := config.Load
	if command == "migrate" { // the database only: a deployment migrates first
		load = config.LoadMigration
	}
	cfg, err := load(getenv)
	if err != nil {
		return fmt.Errorf("configuration: %w", err)
	}
	log := logging.New(stdout, cfg.LogLevel)
	pool, err := db.Open(ctx, cfg.DatabaseURL, db.Options{MaxConns: 10})
	if err != nil {
		return err
	}
	defer pool.Close()
	switch command {
	case "serve":
		return serve(ctx, cfg, log, pool)
	case "migrate":
		versions, err := migrations.Up(ctx, pool)
		if err != nil {
			return err
		}
		log.Info("migrations applied", "count", len(versions), "versions", versions)
		return nil
	default:
		return fmt.Errorf("unknown command %q (serve, migrate)", command)
	}
}

// app is the wired back: its router and its metrics.
type app struct {
	router  *web.Router
	handler http.Handler
	metrics *metrics.Registry
}

// build wires every dependency of the API by constructor (ARC-3): this is the
// only composition point of the back.
func build(cfg config.Config, log *slog.Logger, pool *pgxpool.Pool) *app {
	client := &http.Client{Timeout: 10 * time.Second}
	provider := auth.NewProvider(cfg.OIDCIssuer, cfg.OIDCDiscoveryURL, client)
	jwksURL := provider.JWKSURL
	if cfg.OIDCJWKSURL != "" {
		jwksURL = func(context.Context) (string, error) { return cfg.OIDCJWKSURL, nil }
	}
	verifier := auth.NewVerifier(cfg.OIDCIssuer, auth.NewKeySet(jwksURL, client))
	sessions := auth.NewSessions(auth.SessionConfig{
		ClientID: cfg.OIDCClientID, Audience: cfg.OIDCAudience, PublicBaseURL: cfg.PublicBaseURL,
		WebAppURL: cfg.WebAppURL, TTL: cfg.SessionTTL, IdleTTL: cfg.SessionIdleTTL,
	}, provider, verifier, auth.NewPostgres(pool), client, log)

	userService := users.NewService(users.NewPostgres(pool))
	userHandler := users.NewHandler(userService, log)

	// Rate limits per client and per minute: the sign-in endpoints (AUT-7) and
	// the other public routes; 150 sign-ins a minute leave room for a whole
	// conformance pass (about 90 sign-ins) and stop an automated client.
	limits := auth.Limits{
		Login:    web.NewLimiter(150, time.Minute, cfg.ClientIPHeader),
		Callback: web.NewLimiter(150, time.Minute, cfg.ClientIPHeader),
		Public:   web.NewLimiter(300, time.Minute, cfg.ClientIPHeader),
	}
	router := web.NewRouter(auth.NewGuard(verifier, cfg.OIDCAudience, sessions, log))
	router.Handle(healthRoutes(pool, limits.Public)...)
	router.Handle(userHandler.Routes()...)
	router.Handle(auth.NewHandler(sessions, userHandler, limits, log).Routes()...)
	// example:begin (make remove-example deletes this block)
	router.Handle(notes.NewHandler(notes.NewService(notes.NewPostgres(pool)), userService, log).Routes()...)
	// example:end

	a := &app{router: router}
	var observer web.Observer
	if cfg.MetricsEnabled {
		a.metrics = metrics.New()
		observer = a.metrics
	}
	a.handler = web.Chain(web.ChainConfig{Log: log, AllowedOrigins: cfg.AllowedOrigins, Metrics: observer}, router)
	return a
}

// healthRoutes: liveness never depends on the database; readiness does.
func healthRoutes(pool *pgxpool.Pool, limit *web.Limiter) []web.Route {
	type health struct {
		Status string `json:"status"`
	}
	return []web.Route{
		{Method: http.MethodGet, Path: "/healthz", Access: web.Public(), Handler: limit.Wrap(func(w http.ResponseWriter, _ *http.Request) {
			web.JSON(w, http.StatusOK, health{Status: "ok"})
		})},
		{Method: http.MethodGet, Path: "/readyz", Access: web.Public(), Handler: limit.Wrap(func(w http.ResponseWriter, r *http.Request) {
			if err := db.Ping(r.Context(), pool); err != nil {
				problem.Write(w, problem.Unavailable)
				return
			}
			web.JSON(w, http.StatusOK, health{Status: "ok"})
		})},
	}
}

// serve runs the API (and the metrics listener when enabled) until ctx ends,
// then stops gracefully within the configured grace period.
func serve(ctx context.Context, cfg config.Config, log *slog.Logger, pool *pgxpool.Pool) error {
	a := build(cfg, log, pool)
	if cfg.RoutesFile != "" {
		if err := a.router.WriteInventory(cfg.RoutesFile); err != nil {
			return fmt.Errorf("routes file: %w", err)
		}
	}
	var lc net.ListenConfig
	ln, err := lc.Listen(ctx, "tcp", net.JoinHostPort(cfg.ListenHost, strconv.Itoa(cfg.Port)))
	if err != nil {
		return fmt.Errorf("listen: %w", err)
	}
	ctx, cancel := context.WithCancel(ctx) // the first server to fail stops the other
	defer cancel()
	errs := make(chan error, 2)
	if a.metrics != nil {
		mln, err := lc.Listen(ctx, "tcp", cfg.MetricsAddr)
		if err != nil {
			_ = ln.Close()
			return fmt.Errorf("metrics listen: %w", err)
		}
		go func() { errs <- web.NewServer(a.metrics.Handler(), log, cfg.ShutdownGrace).Serve(ctx, mln) }()
	}
	log.Info("api listening", "port", cfg.Port, "metrics", cfg.MetricsEnabled)
	go func() { errs <- web.NewServer(a.handler, log, cfg.ShutdownGrace).Serve(ctx, ln) }()
	err = <-errs
	cancel()
	if a.metrics != nil {
		err = errors.Join(err, <-errs)
	}
	log.Info("api stopped")
	return err
}
