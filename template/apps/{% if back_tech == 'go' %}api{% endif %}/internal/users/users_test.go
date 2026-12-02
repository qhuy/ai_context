package users

import (
	"context"
	"encoding/json"
	"errors"
	"io"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"sync"
	"testing"

	"api/internal/auth"
	"api/internal/platform/apperr"
	"api/internal/platform/db"
	"api/internal/platform/dbtest"
)

func TestServiceNeedsAnIdentity(t *testing.T) {
	svc := NewService(NewPostgres(nil))
	ctx := context.Background()
	for _, id := range [][2]string{{"", "alice"}, {"https://idp", ""}} {
		if _, err := svc.Register(ctx, id[0], id[1]); !errors.Is(err, ErrNoIdentity) {
			t.Errorf("Register(%q, %q): %v", id[0], id[1], err)
		}
		if err := svc.Delete(ctx, id[0], id[1]); !errors.Is(err, ErrNoIdentity) {
			t.Errorf("Delete(%q, %q): %v", id[0], id[1], err)
		}
	}
}

func TestRegisterAndDeleteOnPostgres(t *testing.T) {
	svc := NewService(NewPostgres(dbtest.Pool(t)))
	ctx := context.Background()
	a, err := svc.Register(ctx, "https://idp-a", "alice")
	if err != nil {
		t.Fatal(err)
	}
	again, err := svc.Register(ctx, "https://idp-a", "alice")
	if err != nil || again.ID != a.ID || !again.CreatedAt.Equal(a.CreatedAt) {
		t.Fatalf("second request must find the same account: %+v %v", again, err)
	}
	b, err := svc.Register(ctx, "https://idp-b", "alice")
	if err != nil || b.ID == a.ID {
		t.Fatalf("the key is issuer + subject: the same subject of another issuer is another user (%v)", err)
	}
	owner, err := svc.OwnerID(ctx, "https://idp-a", "alice")
	if err != nil || owner != a.ID {
		t.Fatalf("OwnerID: %s %v", owner, err)
	}
	if err := svc.Delete(ctx, "https://idp-a", "alice"); err != nil {
		t.Fatal(err)
	}
	fresh, err := svc.Register(ctx, "https://idp-a", "alice")
	if err != nil || fresh.ID == a.ID {
		t.Fatalf("after deletion a new request registers a new account: %+v %v", fresh, err)
	}
	if err := svc.Delete(ctx, "https://idp-a", "nobody"); err != nil {
		t.Fatalf("deleting a missing account is not an error: %v", err)
	}
}

func TestConcurrentFirstRequestsShareOneAccount(t *testing.T) {
	svc := NewService(NewPostgres(dbtest.Pool(t)))
	ids := make([]string, 10)
	var wg sync.WaitGroup
	for i := range ids {
		wg.Add(1)
		go func() {
			defer wg.Done()
			u, err := svc.Register(context.Background(), "https://idp", "racer")
			if err != nil {
				t.Error(err)
			}
			ids[i] = u.ID
		}()
	}
	wg.Wait()
	for _, id := range ids {
		if id == "" || id != ids[0] {
			t.Fatalf("concurrent first requests must share one account: %v", ids)
		}
	}
}

func TestUnavailableDatabase(t *testing.T) {
	pool := dbtest.Open(t, "postgres://app:x@127.0.0.1:1/app?connect_timeout=1", db.Options{})
	_, err := NewService(NewPostgres(pool)).Register(context.Background(), "https://idp", "alice")
	if !errors.Is(err, apperr.ErrUnavailable) {
		t.Fatalf("an unreachable database must be ErrUnavailable: %v", err)
	}
}

func serve(t *testing.T, h *Handler, method string, id *auth.Identity) (*httptest.ResponseRecorder, map[string]any) {
	t.Helper()
	req := httptest.NewRequest(method, "/v1/me", nil)
	if id != nil {
		req = req.WithContext(auth.WithIdentity(req.Context(), *id))
	}
	rec := httptest.NewRecorder()
	for _, r := range h.Routes() {
		if r.Method == method {
			r.Handler(rec, req)
		}
	}
	var body map[string]any
	raw, _ := io.ReadAll(rec.Body)
	_ = json.Unmarshal(raw, &body)
	return rec, body
}

func TestHandlers(t *testing.T) {
	h := NewHandler(NewService(NewPostgres(dbtest.Pool(t))), slog.New(slog.DiscardHandler))
	for _, r := range h.Routes() {
		if r.Access.IsPublic() || r.Access.RequiredRole() != "user" {
			t.Fatalf("%s %s must require the role user", r.Method, r.Path)
		}
	}
	id := &auth.Identity{Issuer: "https://idp", Subject: "alice", Roles: []string{"user"}}
	rec, me := serve(t, h, http.MethodGet, id)
	if rec.Code != http.StatusOK || me["subject"] != "alice" || me["issuer"] != "https://idp" || me["id"] == "" {
		t.Fatalf("GET /v1/me: %d %v", rec.Code, me)
	}
	if len(me) != 5 {
		t.Fatalf("the User schema has exactly id, issuer, subject, roles, createdAt: %v", me)
	}
	profile, err := h.Profile(context.Background(), *id)
	if err != nil || profile.(userResponse).ID != me["id"] {
		t.Fatalf("Profile must be the account of /v1/me: %v %v", profile, err)
	}
	if rec, _ := serve(t, h, http.MethodDelete, id); rec.Code != http.StatusNoContent {
		t.Fatalf("DELETE /v1/me: %d", rec.Code)
	}
	if _, after := serve(t, h, http.MethodGet, id); after["id"] == me["id"] {
		t.Fatal("DELETE /v1/me kept the account")
	}
	broken := NewHandler(NewService(NewPostgres(dbtest.Open(t, "postgres://app:x@127.0.0.1:1/app?connect_timeout=1", db.Options{}))), slog.New(slog.DiscardHandler))
	for _, m := range []string{http.MethodGet, http.MethodDelete} {
		if rec, _ := serve(t, broken, m, id); rec.Code != http.StatusServiceUnavailable {
			t.Fatalf("%s /v1/me with the database down: %d", m, rec.Code)
		}
	}
	if _, err := broken.Profile(context.Background(), *id); err == nil {
		t.Fatal("Profile with the database down must fail")
	}
}
