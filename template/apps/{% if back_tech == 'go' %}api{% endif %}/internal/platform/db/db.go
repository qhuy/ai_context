// Package db owns the PostgreSQL pool of the back, its single transaction
// helper and the translation of driver errors into errors of internal/platform/apperr.
package db

import (
	"context"
	"errors"
	"fmt"
	"net"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"

	"api/internal/platform/apperr"
)

// Options tune the pool; zero values keep the defaults.
type Options struct {
	MaxConns int32
	Tracer   pgx.QueryTracer // counts or traces queries (tests)
}

// Open builds a bounded pool without connecting: the back starts even when
// the database is down, and /readyz reports it. pool_max_conns in the URL wins.
func Open(ctx context.Context, url string, opts Options) (*pgxpool.Pool, error) {
	cfg, err := pgxpool.ParseConfig(url)
	if err != nil {
		return nil, errors.New("DATABASE_URL cannot be parsed") // never echo the URL: it holds the password
	}
	if opts.MaxConns > 0 && !strings.Contains(url, "pool_max_conns") {
		cfg.MaxConns = opts.MaxConns
	}
	if cfg.ConnConfig.ConnectTimeout == 0 {
		cfg.ConnConfig.ConnectTimeout = 3 * time.Second
	}
	cfg.ConnConfig.Tracer = opts.Tracer
	cfg.MaxConnIdleTime = 5 * time.Minute
	return pgxpool.NewWithConfig(ctx, cfg)
}

// Ping tells whether the database answers within one second.
func Ping(ctx context.Context, pool *pgxpool.Pool) error {
	ctx, cancel := context.WithTimeout(ctx, time.Second)
	defer cancel()
	return Err(pool.Ping(ctx))
}

// WithTx runs fn in one transaction, committed when fn returns nil and rolled
// back otherwise. It is the only way the back opens a transaction.
func WithTx(ctx context.Context, pool *pgxpool.Pool, fn func(pgx.Tx) error) error {
	tx, err := pool.Begin(ctx)
	if err != nil {
		return Err(err)
	}
	defer func() { _ = tx.Rollback(ctx) }() // no-op after a commit
	if err := fn(tx); err != nil {
		return err
	}
	return Err(tx.Commit(ctx))
}

// Err translates a driver error: no row is apperr.ErrNotFound, a database that
// cannot be reached is apperr.ErrUnavailable, anything else is kept wrapped.
func Err(err error) error {
	if err == nil {
		return nil
	}
	if errors.Is(err, pgx.ErrNoRows) {
		return apperr.ErrNotFound
	}
	var connect *pgconn.ConnectError
	var netErr net.Error
	if errors.As(err, &connect) || errors.As(err, &netErr) || pgconn.Timeout(err) ||
		errors.Is(err, context.DeadlineExceeded) {
		return fmt.Errorf("%w: %w", apperr.ErrUnavailable, err)
	}
	return fmt.Errorf("database: %w", err)
}
