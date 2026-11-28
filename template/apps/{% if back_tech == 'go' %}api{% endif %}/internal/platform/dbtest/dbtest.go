// Package dbtest gives each integration test its own PostgreSQL schema,
// migrated from scratch and dropped at the end (DAT-2: real database,
// isolated, replayable). The database is TEST_DATABASE_URL; without it the
// tests are skipped, unless REQUIRE_DB=1 (set by `make test`) makes them fail.
package dbtest

import (
	"context"
	"crypto/rand"
	"encoding/hex"
	"net/url"
	"os"
	"testing"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"api/internal/platform/db"
	"api/migrations"
)

// URL returns a database URL whose search_path is a new, migrated schema,
// dropped when the test ends.
func URL(t testing.TB) string {
	t.Helper()
	base := os.Getenv("TEST_DATABASE_URL")
	if base == "" {
		if os.Getenv("REQUIRE_DB") == "1" {
			t.Fatal("TEST_DATABASE_URL is required (REQUIRE_DB=1): start the database with `make infra-db`")
		}
		t.Skip("TEST_DATABASE_URL not set: integration test skipped")
	}
	ctx := context.Background()
	admin, err := pgx.Connect(ctx, base)
	if err != nil {
		t.Fatalf("connect to TEST_DATABASE_URL: %v", err)
	}
	defer func() { _ = admin.Close(ctx) }()
	b := make([]byte, 6)
	_, _ = rand.Read(b)
	schema := "test_" + hex.EncodeToString(b)
	if _, err := admin.Exec(ctx, "CREATE SCHEMA "+pgx.Identifier{schema}.Sanitize()); err != nil { // sql: sanitized identifier
		t.Fatalf("create schema: %v", err)
	}
	t.Cleanup(func() {
		c, err := pgx.Connect(context.Background(), base)
		if err != nil {
			return
		}
		defer func() { _ = c.Close(context.Background()) }()
		_, _ = c.Exec(context.Background(), "DROP SCHEMA "+pgx.Identifier{schema}.Sanitize()+" CASCADE") // sql: sanitized identifier
	})
	u, err := url.Parse(base)
	if err != nil {
		t.Fatal(err)
	}
	q := u.Query()
	q.Set("search_path", schema)
	u.RawQuery = q.Encode()
	pool := Open(t, u.String(), db.Options{})
	if _, err := migrations.Up(ctx, pool); err != nil {
		t.Fatalf("migrate the test schema: %v", err)
	}
	return u.String()
}

// Pool returns a pool on a new migrated schema.
func Pool(t testing.TB) *pgxpool.Pool {
	t.Helper()
	return Open(t, URL(t), db.Options{})
}

// Open opens a pool on url, closed when the test ends.
func Open(t testing.TB, url string, opts db.Options) *pgxpool.Pool {
	t.Helper()
	pool, err := db.Open(context.Background(), url, opts)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(pool.Close)
	return pool
}
