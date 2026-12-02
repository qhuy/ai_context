package db_test

import (
	"context"
	"errors"
	"testing"

	"github.com/jackc/pgx/v5"

	"api/internal/platform/apperr"
	"api/internal/platform/db"
	"api/internal/platform/dbtest"
)

func TestWithTxCommitsOrRollsBack(t *testing.T) {
	pool := dbtest.Pool(t)
	ctx := context.Background()
	failed := errors.New("abort")
	err := db.WithTx(ctx, pool, func(tx pgx.Tx) error {
		_, err := tx.Exec(ctx, "INSERT INTO users (issuer, subject) VALUES ('i', 'rolled-back')")
		if err != nil {
			return err
		}
		return failed
	})
	if !errors.Is(err, failed) {
		t.Fatal(err)
	}
	if err := db.WithTx(ctx, pool, func(tx pgx.Tx) error {
		_, err := tx.Exec(ctx, "INSERT INTO users (issuer, subject) VALUES ('i', 'committed')")
		return err
	}); err != nil {
		t.Fatal(err)
	}
	var n int
	if err := pool.QueryRow(ctx, "SELECT count(*) FROM users WHERE issuer = 'i'").Scan(&n); err != nil || n != 1 {
		t.Fatalf("one committed row expected: %d %v", n, err)
	}
	if err := db.Ping(ctx, pool); err != nil {
		t.Fatal(err)
	}
	var id string
	if err := db.Err(pool.QueryRow(ctx, "SELECT id::text FROM users WHERE subject = 'nobody'").Scan(&id)); !errors.Is(err, apperr.ErrNotFound) {
		t.Fatalf("no row: %v", err)
	}
	if err := db.Err(errors.New("syntax")); errors.Is(err, apperr.ErrUnavailable) || err == nil {
		t.Fatalf("other errors stay errors: %v", err)
	}
}

func TestUnreachableDatabase(t *testing.T) {
	pool := dbtest.Open(t, "postgres://app:x@127.0.0.1:1/app?connect_timeout=1", db.Options{MaxConns: 2})
	ctx := context.Background()
	if err := db.Ping(ctx, pool); !errors.Is(err, apperr.ErrUnavailable) {
		t.Fatalf("ping: %v", err)
	}
	if err := db.WithTx(ctx, pool, func(pgx.Tx) error { return nil }); !errors.Is(err, apperr.ErrUnavailable) {
		t.Fatalf("begin: %v", err)
	}
	if _, err := db.Open(ctx, "postgres://app:secret@db:notaport/app", db.Options{}); err == nil || errors.Is(err, apperr.ErrUnavailable) {
		t.Fatalf("invalid URL: %v", err)
	}
}
