// Package oidctest is an in-process OpenID Connect provider for tests only:
// discovery, published keys (with rotation), Authorization Code + PKCE that
// signs the given user in at once, refresh token rotation and revocation. It
// signs real ES256 tokens with golang-jwt, so the back checks them exactly as
// it checks those of a real provider.
package oidctest

import (
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"net/url"
	"strconv"
	"sync"
	"testing"
	"time"

	"github.com/golang-jwt/jwt/v5"
)

// Provider is a running test provider; URL is its issuer.
type Provider struct {
	URL string
	// Issuer is the issuer the provider states (iss, discovery); URL by
	// default, URL + "/" to test an issuer with a trailing slash.
	Issuer   string
	Audience string
	ClientID string
	// AccessTTL is the lifetime of the access tokens issued by the token
	// endpoint (default 5 minutes).
	AccessTTL time.Duration
	// RefuseRefresh makes the token endpoint refuse every refresh token.
	RefuseRefresh bool
	// ReportedExpiresIn, when not zero, is the expires_in the token endpoint
	// announces instead of AccessTTL (negative: the field is left out).
	ReportedExpiresIn time.Duration
	// Now is the clock of the provider (time.Now by default).
	Now func() time.Time
	// ResponseDelay delays the answers of the token endpoint, after the
	// refresh token is already rotated (concurrency tests).
	ResponseDelay time.Duration
	// IgnoreMaxAge makes the provider disregard the max_age of the
	// authorization request (a provider that does not honour it); by
	// default, like a real one, it authenticates the user again when the
	// last authentication is older than max_age.
	IgnoreMaxAge bool
	// OmitAuthTime leaves auth_time out of the ID tokens.
	OmitAuthTime bool

	srv     *httptest.Server
	mu      sync.Mutex
	keys    []*ecdsa.PrivateKey
	fetches int
	next    user      // who signs in at the next authorization request
	authAt  time.Time // last authentication of the user (single sign-on session)
	reauth  int       // authentications asked again because of max_age
	codes   map[string]grant
	refresh map[string]grant // live refresh tokens
	used    map[string]bool  // spent refresh tokens
	revoked []string
}

type user struct {
	subject string
	roles   []string
}

type grant struct {
	user
	challenge, nonce, redirect string
	authAt                     time.Time
}

// New starts a provider for audience (access tokens) and clientID (ID tokens).
func New(t testing.TB, audience, clientID string) *Provider {
	t.Helper()
	p := &Provider{Audience: audience, ClientID: clientID, AccessTTL: 5 * time.Minute, Now: time.Now,
		codes: map[string]grant{}, refresh: map[string]grant{}, used: map[string]bool{}, next: user{"alice", []string{"user"}}}
	p.Rotate()
	mux := http.NewServeMux()
	mux.HandleFunc("GET /.well-known/openid-configuration", p.discovery)
	mux.HandleFunc("GET /jwks", p.jwks)
	mux.HandleFunc("GET /authorize", p.authorize)
	mux.HandleFunc("POST /token", p.token)
	mux.HandleFunc("POST /revoke", p.revoke)
	p.srv = httptest.NewServer(mux)
	p.URL = p.srv.URL
	p.Issuer = p.URL
	t.Cleanup(p.srv.Close)
	return p
}

// Rotate publishes a new signing key; the old ones stay published.
func (p *Provider) Rotate() {
	key, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		panic(err)
	}
	p.mu.Lock()
	p.keys = append(p.keys, key)
	p.mu.Unlock()
}

// Fetches is the number of downloads of the published keys.
func (p *Provider) Fetches() int {
	p.mu.Lock()
	defer p.mu.Unlock()
	return p.fetches
}

// Revoked lists the revoked refresh tokens.
func (p *Provider) Revoked() []string {
	p.mu.Lock()
	defer p.mu.Unlock()
	return append([]string(nil), p.revoked...)
}

// SignInAs sets who signs in at the next authorization request.
func (p *Provider) SignInAs(subject string, roles ...string) {
	p.mu.Lock()
	p.next = user{subject, roles}
	p.authAt = p.Now()
	p.mu.Unlock()
}

// Reauthentications returns how many times the provider authenticated the
// user again because the max_age of a request had elapsed.
func (p *Provider) Reauthentications() int {
	p.mu.Lock()
	defer p.mu.Unlock()
	return p.reauth
}

// Claims are the claims of a token; edit them to mint a faulty one.
type Claims = jwt.MapClaims

// AccessClaims returns valid access token claims for subject.
func (p *Provider) AccessClaims(subject string, roles ...string) Claims {
	now := p.Now()
	return Claims{"iss": p.Issuer, "aud": p.Audience, "sub": subject, "iat": now.Unix(), "nbf": now.Unix(),
		"exp": now.Add(p.AccessTTL).Unix(), "roles": roles}
}

// Token signs claims with the newest key (ES256).
func (p *Provider) Token(claims Claims) string {
	p.mu.Lock()
	kid, key := len(p.keys)-1, p.keys[len(p.keys)-1]
	p.mu.Unlock()
	t := jwt.NewWithClaims(jwt.SigningMethodES256, claims)
	t.Header["kid"] = fmt.Sprintf("k%d", kid)
	s, err := t.SignedString(key)
	if err != nil {
		panic(err)
	}
	return s
}

// Access signs a valid access token for subject.
func (p *Provider) Access(subject string, roles ...string) string {
	return p.Token(p.AccessClaims(subject, roles...))
}

func (p *Provider) discovery(w http.ResponseWriter, _ *http.Request) {
	writeJSON(w, map[string]string{
		"issuer": p.Issuer, "authorization_endpoint": p.URL + "/authorize", "token_endpoint": p.URL + "/token",
		"revocation_endpoint": p.URL + "/revoke", "jwks_uri": p.URL + "/jwks",
	})
}

func (p *Provider) jwks(w http.ResponseWriter, _ *http.Request) {
	p.mu.Lock()
	p.fetches++
	var keys []map[string]string
	for i, k := range p.keys {
		raw, _ := k.PublicKey.Bytes() // 0x04 || X || Y
		keys = append(keys, map[string]string{"kty": "EC", "crv": "P-256", "kid": fmt.Sprintf("k%d", i), "use": "sig", "alg": "ES256",
			"x": base64.RawURLEncoding.EncodeToString(raw[1:33]), "y": base64.RawURLEncoding.EncodeToString(raw[33:])})
	}
	p.mu.Unlock()
	writeJSON(w, map[string]any{"keys": keys})
}

// authorize signs the next user in at once and redirects with a code.
func (p *Provider) authorize(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	if q.Get("response_type") != "code" || q.Get("client_id") != p.ClientID || q.Get("code_challenge_method") != "S256" {
		http.Error(w, "bad authorization request", http.StatusBadRequest)
		return
	}
	code := random()
	p.mu.Lock()
	now := p.Now()
	if p.authAt.IsZero() {
		p.authAt = now
	}
	if maxAge, err := strconv.Atoi(q.Get("max_age")); err == nil && !p.IgnoreMaxAge && now.Sub(p.authAt) > time.Duration(maxAge)*time.Second {
		p.authAt = now // OpenID Connect Core § 3.1.2.1: authenticate the user again
		p.reauth++
	}
	p.codes[code] = grant{user: p.next, challenge: q.Get("code_challenge"), nonce: q.Get("nonce"), redirect: q.Get("redirect_uri"), authAt: p.authAt}
	p.mu.Unlock()
	back := url.Values{"code": {code}, "state": {q.Get("state")}, "iss": {p.Issuer}}
	//nolint:gosec // test provider: like a real one, it sends the code back to the callback of the request
	http.Redirect(w, r, q.Get("redirect_uri")+"?"+back.Encode(), http.StatusFound)
}

func (p *Provider) token(w http.ResponseWriter, r *http.Request) {
	if err := r.ParseForm(); err != nil || r.Form.Get("client_id") != p.ClientID {
		tokenError(w)
		return
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	var g grant
	switch r.Form.Get("grant_type") {
	case "authorization_code":
		c, ok := p.codes[r.Form.Get("code")]
		delete(p.codes, r.Form.Get("code"))
		sum := sha256.Sum256([]byte(r.Form.Get("code_verifier")))
		if !ok || c.redirect != r.Form.Get("redirect_uri") || base64.RawURLEncoding.EncodeToString(sum[:]) != c.challenge {
			tokenError(w)
			return
		}
		g = c
	case "refresh_token":
		rt := r.Form.Get("refresh_token")
		c, ok := p.refresh[rt]
		if !ok || p.used[rt] || p.RefuseRefresh {
			tokenError(w)
			return
		}
		delete(p.refresh, rt)
		p.used[rt] = true
		g = c
	default:
		tokenError(w)
		return
	}
	next := random()
	p.refresh[next] = g
	p.mu.Unlock()
	claims := p.AccessClaims(g.subject, g.roles...)
	access := p.Token(claims)
	idClaims := Claims{"iss": p.Issuer, "aud": p.ClientID, "sub": g.subject, "iat": claims["iat"], "exp": claims["exp"], "nonce": g.nonce}
	p.mu.Lock()
	if !p.OmitAuthTime && !g.authAt.IsZero() {
		idClaims["auth_time"] = g.authAt.Unix()
	}
	p.mu.Unlock()
	id := p.Token(idClaims)
	p.mu.Lock()
	answer := map[string]any{"access_token": access, "id_token": id, "refresh_token": next, "token_type": "Bearer", "expires_in": p.AccessTTL.Seconds()}
	switch {
	case p.ReportedExpiresIn < 0:
		delete(answer, "expires_in")
	case p.ReportedExpiresIn > 0:
		answer["expires_in"] = p.ReportedExpiresIn.Seconds()
	}
	delay := p.ResponseDelay
	p.mu.Unlock()
	time.Sleep(delay) // the rotation is done; only the answer is late
	p.mu.Lock()
	writeJSON(w, answer)
}

// LiveRefreshTokens counts the refresh tokens neither spent nor revoked.
func (p *Provider) LiveRefreshTokens() int {
	p.mu.Lock()
	defer p.mu.Unlock()
	return len(p.refresh)
}

func (p *Provider) revoke(w http.ResponseWriter, r *http.Request) {
	if err := r.ParseForm(); err == nil {
		p.mu.Lock()
		p.revoked = append(p.revoked, r.Form.Get("token"))
		delete(p.refresh, r.Form.Get("token"))
		p.mu.Unlock()
	}
	w.WriteHeader(http.StatusOK)
}

func tokenError(w http.ResponseWriter) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusBadRequest)
	_, _ = w.Write([]byte(`{"error":"invalid_grant"}`))
}

func writeJSON(w http.ResponseWriter, v any) {
	w.Header().Set("Content-Type", "application/json")
	_ = json.NewEncoder(w).Encode(v)
}

func random() string {
	b := make([]byte, 24)
	_, _ = rand.Read(b)
	return base64.RawURLEncoding.EncodeToString(b)
}
