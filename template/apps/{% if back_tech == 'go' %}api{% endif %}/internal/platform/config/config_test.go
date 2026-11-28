package config

import (
	"strings"
	"testing"
	"time"
)

func env(m map[string]string) func(string) string { return func(k string) string { return m[k] } }

func valid() map[string]string {
	return map[string]string{
		"DATABASE_URL": "postgres://app:pw@localhost:5432/app", "OIDC_ISSUER": "http://localhost:8080/realms/app/",
		"OIDC_AUDIENCE": "app-api", "OIDC_CLIENT_ID": "app", "CORS_ALLOWED_ORIGINS": "http://localhost:3000, https://app.example.com",
		"METRICS_ENABLED": "true",
	}
}

func TestLoadDefaults(t *testing.T) {
	c, err := Load(env(valid()))
	if err != nil {
		t.Fatal(err)
	}
	if c.Port != 8000 || c.ListenHost != "127.0.0.1" || c.OIDCIssuer != "http://localhost:8080/realms/app/" || !c.MetricsEnabled ||
		len(c.AllowedOrigins) != 2 || c.SessionTTL != 10*time.Hour || c.PublicBaseURL != "http://localhost:8000" {
		t.Fatalf("defaults: %+v", c)
	}
}

func TestLoadRefusesEveryInvalidValueAtOnce(t *testing.T) {
	m := map[string]string{"PORT": "99999", "METRICS_ENABLED": "maybe", "CORS_ALLOWED_ORIGINS": "*,http://ok.example/path",
		"OIDC_ISSUER": "ftp://idp", "DATABASE_URL": "mysql://x", "LOG_LEVEL": "loud", "SESSION_TTL": "1s",
		"LISTEN_HOST": "everywhere", "SHUTDOWN_GRACE": "-1s", "PUBLIC_BASE_URL": "not a url"}
	_, err := Load(env(m))
	if err == nil {
		t.Fatal("invalid configuration accepted")
	}
	for _, want := range []string{"OIDC_AUDIENCE is required", "OIDC_CLIENT_ID is required", "PORT", "METRICS_ENABLED",
		`"*"`, "ok.example/path", "OIDC_ISSUER must", "DATABASE_URL must", "LOG_LEVEL", "SESSION_TTL", "LISTEN_HOST", "SHUTDOWN_GRACE", "PUBLIC_BASE_URL"} {
		if !strings.Contains(err.Error(), want) {
			t.Errorf("error does not name %s: %v", want, err)
		}
	}
	m = valid()
	m["METRICS_ADDR"] = "nope"
	if _, err := Load(env(m)); err == nil || !strings.Contains(err.Error(), "METRICS_ADDR") {
		t.Fatalf("bad metrics address accepted: %v", err)
	}
	m = valid()
	m["DATABASE_URL"] = "postgres://app:secret-password@db/app?%zz"
	if _, err := Load(env(m)); err != nil && strings.Contains(err.Error(), "secret-password") {
		t.Fatal("a configuration error must never echo the database password")
	}
}

// TestIssuerKeptExactly: the issuer is compared exactly with the iss of the
// tokens, so a trailing slash is kept.
func TestIssuerKeptExactly(t *testing.T) {
	env := map[string]string{"DATABASE_URL": "postgres://x", "OIDC_ISSUER": "https://idp.example/realms/app/", "OIDC_AUDIENCE": "a", "OIDC_CLIENT_ID": "c"}
	c, err := Load(func(k string) string { return env[k] })
	if err != nil || c.OIDCIssuer != "https://idp.example/realms/app/" {
		t.Fatalf("issuer = %q, %v; want it unchanged", c.OIDCIssuer, err)
	}
}
