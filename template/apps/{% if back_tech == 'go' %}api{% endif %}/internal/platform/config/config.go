// Package config reads the configuration of the back once, at start-up, from
// environment variables, and validates it before anything else runs.
package config

import (
	"errors"
	"fmt"
	"net"
	"net/url"
	"strconv"
	"strings"
	"time"
)

// Config is the validated configuration of the back. It is built once by Load
// and passed by value: nothing reads the environment afterwards.
type Config struct {
	Port         int
	ListenHost   string // 127.0.0.1 by default; 0.0.0.0 in the container image
	DatabaseURL  string
	OIDCIssuer   string
	OIDCAudience string
	OIDCClientID string
	OIDCJWKSURL  string // empty: read from the discovery document of the issuer
	// OIDCDiscoveryURL is where the back reads the discovery document; empty:
	// OIDC_ISSUER/.well-known/openid-configuration. It differs only when the
	// back reaches the provider by another address than the browser does
	// (the toolchain container of make dev, on the network of the services).
	OIDCDiscoveryURL string
	PublicBaseURL    string
	WebAppURL        string
	AllowedOrigins   []string
	MetricsEnabled   bool
	MetricsAddr      string
	RoutesFile       string
	LogLevel         string
	ClientIPHeader   string // empty: the client address is the peer address
	SessionTTL       time.Duration
	SessionIdleTTL   time.Duration
	ShutdownGrace    time.Duration
}

// Load reads and validates the configuration; getenv is os.Getenv in
// production and a map lookup in tests. Every problem is reported at once.
func Load(getenv func(string) string) (Config, error) {
	var errs []error
	get := func(name, fallback string) string {
		if v := strings.TrimSpace(getenv(name)); v != "" {
			return v
		}
		return fallback
	}
	required := func(name string) string {
		v := get(name, "")
		if v == "" {
			errs = append(errs, fmt.Errorf("%s is required", name))
		}
		return v
	}
	c := Config{
		DatabaseURL:      required("DATABASE_URL"),
		OIDCIssuer:       required("OIDC_ISSUER"), // kept exactly: iss must match it
		OIDCAudience:     required("OIDC_AUDIENCE"),
		OIDCClientID:     required("OIDC_CLIENT_ID"),
		OIDCJWKSURL:      get("OIDC_JWKS_URL", ""),
		OIDCDiscoveryURL: get("OIDC_DISCOVERY_URL", ""),
		PublicBaseURL:    strings.TrimRight(get("PUBLIC_BASE_URL", "http://localhost:8000"), "/"),
		WebAppURL:        strings.TrimRight(get("WEB_APP_URL", "http://localhost:3000"), "/"),
		ListenHost:       get("LISTEN_HOST", "127.0.0.1"),
		MetricsAddr:      get("METRICS_ADDR", "127.0.0.1:9090"),
		RoutesFile:       get("ROUTES_FILE", ""),
		LogLevel:         strings.ToLower(get("LOG_LEVEL", "info")),
		ClientIPHeader:   get("CLIENT_IP_HEADER", ""),
	}
	port, err := strconv.Atoi(get("PORT", "8000"))
	if err != nil || port < 1 || port > 65535 {
		errs = append(errs, errors.New("PORT must be a TCP port number"))
	}
	c.Port = port
	if net.ParseIP(c.ListenHost) == nil {
		errs = append(errs, errors.New("LISTEN_HOST must be an IP address (127.0.0.1, 0.0.0.0)"))
	}
	c.MetricsEnabled, err = strconv.ParseBool(get("METRICS_ENABLED", "false"))
	if err != nil {
		errs = append(errs, errors.New("METRICS_ENABLED must be true or false"))
	}
	c.SessionTTL, err = time.ParseDuration(get("SESSION_TTL", "10h"))
	if err != nil || c.SessionTTL < time.Minute {
		errs = append(errs, errors.New("SESSION_TTL must be a duration of at least 1m"))
	}
	c.SessionIdleTTL, err = time.ParseDuration(get("SESSION_IDLE_TTL", "30m"))
	if err != nil || c.SessionIdleTTL < time.Minute || c.SessionIdleTTL > c.SessionTTL {
		errs = append(errs, errors.New("SESSION_IDLE_TTL must be a duration of at least 1m, at most SESSION_TTL"))
	}
	c.ShutdownGrace, err = time.ParseDuration(get("SHUTDOWN_GRACE", "8s"))
	if err != nil || c.ShutdownGrace <= 0 {
		errs = append(errs, errors.New("SHUTDOWN_GRACE must be a positive duration"))
	}
	for _, check := range []struct{ name, value string }{
		{"OIDC_ISSUER", c.OIDCIssuer}, {"OIDC_JWKS_URL", c.OIDCJWKSURL}, {"OIDC_DISCOVERY_URL", c.OIDCDiscoveryURL},
		{"PUBLIC_BASE_URL", c.PublicBaseURL}, {"WEB_APP_URL", c.WebAppURL},
	} {
		if check.value != "" && !isHTTPURL(check.value) {
			errs = append(errs, fmt.Errorf("%s must be an absolute http or https URL", check.name))
		}
	}
	if u, err := url.Parse(c.DatabaseURL); c.DatabaseURL != "" && (err != nil || (u.Scheme != "postgres" && u.Scheme != "postgresql")) {
		errs = append(errs, errors.New("DATABASE_URL must be a postgres:// URL"))
	}
	for _, o := range strings.Split(get("CORS_ALLOWED_ORIGINS", ""), ",") {
		if o = strings.TrimSpace(o); o == "" {
			continue
		}
		if !isOrigin(o) {
			errs = append(errs, fmt.Errorf("CORS_ALLOWED_ORIGINS: %q is not an origin (scheme://host[:port], never *)", o))
			continue
		}
		c.AllowedOrigins = append(c.AllowedOrigins, o)
	}
	if c.MetricsEnabled {
		if _, _, err := net.SplitHostPort(c.MetricsAddr); err != nil {
			errs = append(errs, errors.New("METRICS_ADDR must be host:port"))
		}
	}
	switch c.LogLevel {
	case "debug", "info", "warn", "error":
	default:
		errs = append(errs, errors.New("LOG_LEVEL must be debug, info, warn or error"))
	}
	return c, errors.Join(errs...)
}

func isHTTPURL(v string) bool {
	u, err := url.Parse(v)
	return err == nil && (u.Scheme == "http" || u.Scheme == "https") && u.Host != "" && u.User == nil
}

// isOrigin accepts scheme://host[:port] without path, query or wildcard.
func isOrigin(v string) bool {
	u, err := url.Parse(v)
	return err == nil && (u.Scheme == "http" || u.Scheme == "https") && u.Host != "" &&
		u.Path == "" && u.RawQuery == "" && u.User == nil && !strings.Contains(v, "*")
}

// LoadMigration reads the configuration of the migrate command: the database
// and the log level only, so that a deployment migrates before the API has
// the rest of its settings (README, Déployer).
func LoadMigration(getenv func(string) string) (Config, error) {
	c := Config{
		DatabaseURL: strings.TrimSpace(getenv("DATABASE_URL")),
		LogLevel:    strings.ToLower(strings.TrimSpace(getenv("LOG_LEVEL"))),
	}
	var errs []error
	if c.DatabaseURL == "" {
		errs = append(errs, errors.New("DATABASE_URL is required"))
	}
	switch c.LogLevel {
	case "":
		c.LogLevel = "info"
	case "debug", "info", "warn", "error":
	default:
		errs = append(errs, errors.New("LOG_LEVEL must be debug, info, warn or error"))
	}
	return c, errors.Join(errs...)
}
