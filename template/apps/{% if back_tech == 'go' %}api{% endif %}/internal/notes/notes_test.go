package notes

import (
	"context"
	"encoding/json"
	"fmt"
	"io"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"api/internal/auth"
	"api/internal/platform/db"
	"api/internal/platform/dbtest"
	"api/internal/platform/page"
	"api/internal/platform/web"
)

// owners resolves callers to accounts created directly in the users table
// (a test of notes does not import the users domain).
type owners struct{ pool *pgxpool.Pool }

func (o owners) OwnerID(ctx context.Context, issuer, subject string) (string, error) {
	var id string
	err := o.pool.QueryRow(ctx, `INSERT INTO users (issuer, subject) VALUES ($1, $2)
		ON CONFLICT (issuer, subject) DO UPDATE SET subject = EXCLUDED.subject RETURNING id`, issuer, subject).Scan(&id)
	return id, db.Err(err)
}

// counter counts the queries sent to the database (PRF-2).
type counter struct{ n atomic.Int64 }

func (c *counter) TraceQueryStart(ctx context.Context, _ *pgx.Conn, _ pgx.TraceQueryStartData) context.Context {
	c.n.Add(1)
	return ctx
}
func (c *counter) TraceQueryEnd(context.Context, *pgx.Conn, pgx.TraceQueryEndData) {}

type fixture struct {
	t      *testing.T
	pool   *pgxpool.Pool
	count  *counter
	router http.Handler
}

type allow struct{}

func (allow) Protect(_ web.Access, next http.Handler) http.Handler { return next }

func newFixture(t *testing.T) *fixture {
	t.Helper()
	c := &counter{}
	pool := dbtest.Open(t, dbtest.URL(t), db.Options{Tracer: c})
	router := web.NewRouter(allow{})
	router.Handle(NewHandler(NewService(NewPostgres(pool)), owners{pool}, slog.New(slog.DiscardHandler)).Routes()...)
	return &fixture{t: t, pool: pool, count: c, router: web.Chain(web.ChainConfig{Log: slog.New(slog.DiscardHandler)}, router)}
}

// call sends a request as subject (an identity the guard would have set).
func (f *fixture) call(subject, method, path, body string, contentType ...string) (int, map[string]any, http.Header) {
	f.t.Helper()
	var rd io.Reader
	if body != "" {
		rd = strings.NewReader(body)
	}
	req := httptest.NewRequest(method, path, rd)
	if body != "" {
		req.Header.Set("Content-Type", "application/json")
	}
	if len(contentType) > 0 && contentType[0] != "" {
		req.Header.Set("Content-Type", contentType[0])
	}
	req = req.WithContext(auth.WithIdentity(req.Context(), auth.Identity{Issuer: "https://idp", Subject: subject, Roles: []string{"user"}}))
	rec := httptest.NewRecorder()
	f.router.ServeHTTP(rec, req)
	var out map[string]any
	_ = json.Unmarshal(rec.Body.Bytes(), &out)
	return rec.Code, out, rec.Header()
}

func (f *fixture) create(subject, title string) string {
	f.t.Helper()
	status, n, h := f.call(subject, "POST", "/v1/notes", fmt.Sprintf(`{"title":%q,"body":"b"}`, title))
	if status != http.StatusCreated || h.Get("Location") != "/v1/notes/"+n["id"].(string) {
		f.t.Fatalf("create: %d %v", status, n)
	}
	return n["id"].(string)
}

func TestNoteLifecycle(t *testing.T) {
	f := newFixture(t)
	id := f.create("alice", "first")
	if status, n, _ := f.call("alice", "GET", "/v1/notes/"+id, ""); status != http.StatusOK || n["title"] != "first" || n["body"] != "b" || len(n) != 5 {
		t.Fatalf("read: %d %v", status, n)
	}
	if status, n, _ := f.call("alice", "PATCH", "/v1/notes/"+id, `{"body":"changed"}`); status != http.StatusOK || n["title"] != "first" || n["body"] != "changed" {
		t.Fatalf("partial update: %d %v", status, n)
	}
	if status, _, _ := f.call("alice", "DELETE", "/v1/notes/"+id, ""); status != http.StatusNoContent {
		t.Fatalf("delete: %d", status)
	}
	for _, m := range []string{"GET", "DELETE"} {
		if status, _, _ := f.call("alice", m, "/v1/notes/"+id, ""); status != http.StatusNotFound {
			t.Fatalf("%s after delete: %d", m, status)
		}
	}
	if status, _, _ := f.call("alice", "PATCH", "/v1/notes/"+id, `{"title":"x"}`); status != http.StatusNotFound {
		t.Fatalf("PATCH after delete: %d", status)
	}
}

func TestAnotherOwnersNoteIsNotFound(t *testing.T) {
	f := newFixture(t)
	id := f.create("alice", "private")
	for _, c := range []struct{ method, body string }{{"GET", ""}, {"PATCH", `{"title":"stolen"}`}, {"DELETE", ""}} {
		if status, body, _ := f.call("bob", c.method, "/v1/notes/"+id, c.body); status != http.StatusNotFound || body["code"] != "not_found" {
			t.Fatalf("bob %s alice's note: %d %v", c.method, status, body)
		}
	}
	if _, list, _ := f.call("bob", "GET", "/v1/notes", ""); len(list["items"].([]any)) != 0 {
		t.Fatalf("bob lists alice's notes: %v", list)
	}
	if _, n, _ := f.call("alice", "GET", "/v1/notes/"+id, ""); n["title"] != "private" {
		t.Fatalf("alice's note changed by bob: %v", n)
	}
}

func TestInputValidation(t *testing.T) {
	f := newFixture(t)
	id := f.create("alice", "valid")
	long := strings.Repeat("é", 201)
	cases := []struct {
		name, method, path, body, contentType string
		status                                int
		code                                  string
	}{
		{"unknown field", "POST", "/v1/notes", `{"title":"t","owner":"x"}`, "", 422, "validation_failed"},
		{"missing title", "POST", "/v1/notes", `{"body":"b"}`, "", 422, "validation_failed"},
		{"empty title", "POST", "/v1/notes", `{"title":""}`, "", 422, "validation_failed"},
		{"title too long", "POST", "/v1/notes", `{"title":"` + long + `"}`, "", 422, "validation_failed"},
		{"body too long", "POST", "/v1/notes", `{"title":"t","body":"` + strings.Repeat("b", 10001) + `"}`, "", 422, "validation_failed"},
		{"null title", "POST", "/v1/notes", `{"title":null}`, "", 422, "validation_failed"},
		{"number title", "POST", "/v1/notes", `{"title":7}`, "", 422, "validation_failed"},
		{"array body", "POST", "/v1/notes", `[]`, "", 422, "validation_failed"},
		{"null body", "POST", "/v1/notes", `null`, "", 422, "validation_failed"},
		{"invalid JSON", "POST", "/v1/notes", `{"title":`, "", 400, "bad_request"},
		{"two values", "POST", "/v1/notes", `{"title":"a"}{"title":"b"}`, "", 400, "bad_request"},
		{"wrong media type", "POST", "/v1/notes", `{"title":"t"}`, "text/plain", 415, "unsupported_media_type"},
		{"too large", "POST", "/v1/notes", `{"title":"t","body":"` + strings.Repeat("x", 70000) + `"}`, "", 413, "payload_too_large"},
		{"empty patch", "PATCH", "/v1/notes/" + id, `{}`, "", 422, "validation_failed"},
		{"patch unknown", "PATCH", "/v1/notes/" + id, `{"owner":"x"}`, "", 422, "validation_failed"},
		{"limit zero", "GET", "/v1/notes?limit=0", "", "", 422, "validation_failed"},
		{"limit too big", "GET", "/v1/notes?limit=101", "", "", 422, "validation_failed"},
		{"limit not a number", "GET", "/v1/notes?limit=ten", "", "", 422, "validation_failed"},
		{"invalid cursor", "GET", "/v1/notes?cursor=@@", "", "", 400, "invalid_cursor"},
		{"unknown query parameter", "GET", "/v1/notes?debug=1", "", "", 400, "bad_request"},
		{"repeated limit", "GET", "/v1/notes?limit=1&limit=100", "", "", 400, "bad_request"},
		{"query on a note", "GET", "/v1/notes/" + id + "?fields=all", "", "", 400, "bad_request"},
		{"forged cursor", "GET", "/v1/notes?cursor=" + page.Encode(page.Cursor{ID: "x"}) + "x", "", "", 400, "invalid_cursor"},
		{"not a uuid", "GET", "/v1/notes/42", "", "", 404, "not_found"},
	}
	for _, c := range cases {
		status, body, h := f.call("alice", c.method, c.path, c.body, c.contentType)
		if status != c.status || body["code"] != c.code || h.Get("Content-Type") != "application/problem+json" {
			t.Errorf("%s: %d %v, want %d %s", c.name, status, body, c.status, c.code)
		}
	}
	if _, list, _ := f.call("alice", "GET", "/v1/notes", ""); len(list["items"].([]any)) != 1 {
		t.Fatalf("a refused input must write nothing: %v", list)
	}
}

func TestPaginationIsStableAndBounded(t *testing.T) {
	f := newFixture(t)
	owner, _ := owners{f.pool}.OwnerID(context.Background(), "https://idp", "alice")
	// 45 notes, three of them with the very same creation time: the id breaks ties.
	same := time.Date(2026, 1, 2, 3, 4, 5, 0, time.UTC)
	for i := range 45 {
		at := time.Date(2026, 1, 1, 0, 0, i, 0, time.UTC)
		if i < 3 {
			at = same
		}
		if _, err := f.pool.Exec(context.Background(), `INSERT INTO notes (owner_id, title, created_at) VALUES ($1, $2, $3)`, owner, fmt.Sprint("n", i), at); err != nil {
			t.Fatal(err)
		}
	}
	var seen []string
	cursor := ""
	pages := 0
	for {
		path := "/v1/notes?limit=10"
		if cursor != "" {
			path += "&cursor=" + cursor
		}
		status, body, _ := f.call("alice", "GET", path, "")
		if status != http.StatusOK {
			t.Fatalf("list: %d %v", status, body)
		}
		pages++
		for _, it := range body["items"].([]any) {
			seen = append(seen, it.(map[string]any)["id"].(string)+"|"+it.(map[string]any)["createdAt"].(string))
		}
		next, _ := body["nextCursor"].(string)
		if next == "" {
			if body["nextCursor"] != nil {
				t.Fatalf("last page: nextCursor must be null: %v", body["nextCursor"])
			}
			break
		}
		cursor = next
	}
	if len(seen) != 45 || pages != 5 {
		t.Fatalf("%d notes in %d pages, want 45 in 5", len(seen), pages)
	}
	unique := map[string]bool{}
	for i, s := range seen {
		unique[s] = true
		if i > 0 {
			prev, cur := strings.Split(seen[i-1], "|"), strings.Split(s, "|")
			if prev[1] < cur[1] || (prev[1] == cur[1] && prev[0] < cur[0]) {
				t.Fatalf("order broken at %d: %s then %s (created_at then id, descending)", i, seen[i-1], s)
			}
		}
	}
	if len(unique) != 45 {
		t.Fatal("a note was listed twice")
	}
	_, def, _ := f.call("alice", "GET", "/v1/notes", "")
	if len(def["items"].([]any)) != page.DefaultLimit {
		t.Fatalf("default page size: %d", len(def["items"].([]any)))
	}
}

// TestListQueryCount: a list costs the same number of queries whatever its
// size — no query per item (PRF-2).
func TestListQueryCount(t *testing.T) {
	f := newFixture(t)
	measure := func() int64 {
		before := f.count.n.Load()
		if status, _, _ := f.call("alice", "GET", "/v1/notes?limit=100", ""); status != http.StatusOK {
			t.Fatal(status)
		}
		return f.count.n.Load() - before
	}
	f.create("alice", "one")
	small := measure()
	for i := range 60 {
		f.create("alice", fmt.Sprint("note ", i))
	}
	large := measure()
	if small != large || large > 2 {
		t.Fatalf("list of 1 note: %d queries, of 61 notes: %d queries (want the same, at most 2: owner + page)", small, large)
	}
}

func TestIndexExists(t *testing.T) {
	f := newFixture(t)
	var def string
	err := f.pool.QueryRow(context.Background(), `SELECT indexdef FROM pg_indexes WHERE schemaname = current_schema() AND indexname = 'notes_owner_created_id_idx'`).Scan(&def)
	if err != nil || !strings.Contains(def, "owner_id, created_at DESC, id DESC") {
		t.Fatalf("the list index is missing or wrong: %q %v", def, err)
	}
}

func TestAccountDeletionRemovesNotes(t *testing.T) {
	f := newFixture(t)
	id := f.create("alice", "goes with the account")
	if _, err := f.pool.Exec(context.Background(), `DELETE FROM users WHERE subject = 'alice'`); err != nil {
		t.Fatal(err)
	}
	var n int
	if err := f.pool.QueryRow(context.Background(), `SELECT count(*) FROM notes WHERE id = $1`, id).Scan(&n); err != nil || n != 0 {
		t.Fatalf("notes of a deleted account must be deleted: %d %v", n, err)
	}
}

func TestDatabaseDown(t *testing.T) {
	pool := dbtest.Open(t, "postgres://app:x@127.0.0.1:1/app?connect_timeout=1", db.Options{})
	svc := NewService(NewPostgres(pool))
	ctx := context.Background()
	owner := "00000000-0000-4000-8000-000000000000"
	title := "t"
	checks := map[string]error{}
	_, checks["create"] = svc.Create(ctx, owner, &title, nil)
	_, checks["get"] = svc.Get(ctx, owner, owner)
	_, checks["list"] = svc.List(ctx, owner, page.Request{Limit: 5})
	_, checks["list after"] = svc.List(ctx, owner, page.Request{Limit: 5, After: &page.Cursor{CreatedAt: time.Now(), ID: owner}})
	_, checks["update"] = svc.Update(ctx, owner, owner, Change{Title: &title})
	checks["delete"] = svc.Delete(ctx, owner, owner)
	for name, err := range checks {
		if err == nil {
			t.Errorf("%s with the database down: no error", name)
		}
	}
	if _, err := svc.Update(ctx, owner, "nope", Change{Title: &title}); err == nil {
		t.Error("update of a non-uuid id must be not found")
	}
	if err := svc.Delete(ctx, owner, "nope"); err == nil {
		t.Error("delete of a non-uuid id must be not found")
	}
}
