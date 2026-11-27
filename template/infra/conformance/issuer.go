package main

import (
	"crypto/sha256"
	"encoding/json"
	"fmt"
	"net/http"
	"net/url"
	"strconv"
	"strings"
	"sync"
	"time"
)

// Token kinds produced by the test issuer. Every kind but "valid" must be
// refused with 401 by a conforming back (AUT-1).
var tokenKinds = []string{
	"valid", "expired", "not-yet-valid", "bad-signature", "unknown-kid",
	"wrong-issuer", "wrong-audience", "alg-none", "hs256-public-key",
	"no-iss", "no-aud", "no-sub", "no-exp", "no-iat", "rs384",
}

// idTokenModes are the faulty ID tokens a web sign-in can receive on demand
// (authorization parameter test_id_token): the callback must refuse each.
var idTokenModes = []string{
	"nonce-missing", "nonce-wrong", "bad-signature", "expired", "wrong-issuer", "wrong-audience", "alg-none",
}

// mintRequest describes the token asked to the test issuer.
type mintRequest struct {
	Kind     string    `json:"kind"`
	Subject  string    `json:"sub"`
	Roles    *[]string `json:"roles,omitempty"` // absent: ["user"]
	Email    string    `json:"email,omitempty"`
	Name     string    `json:"name,omitempty"`
	Audience string    `json:"aud,omitempty"` // absent: the expected audience
	// RealmRoles fills realm_access.roles (Keycloak's own claim), for the check
	// that a back reads roles from the contract claim "roles" only.
	RealmRoles *[]string `json:"realm_roles,omitempty"`
	ClientID   string    `json:"-"`
	TTL        int       `json:"-"` // seconds; 0: five minutes
}

// authCode is a pending authorization code of the web sign-in. The test
// parameters come from the authorization request (added by the suite, never
// by a back): a short access token lifetime, a faulty ID token, the roles.
type authCode struct {
	clientID, redirectURI, challenge, nonce, subject string
	accessTTL, refreshTTL                            int
	idToken                                          string // "" or one of idTokenModes
	accessKind, refreshAccessKind                    string // "" or a faulty token kind for the web flow
	roles                                            *[]string
	expires                                          time.Time
}

// family is the chain of refresh tokens of one sign-in: rotation at each use,
// reuse of a consumed token revokes the whole family (RFC 9700).
type family struct {
	ID         string    `json:"family"`
	Subject    string    `json:"sub"`
	ClientID   string    `json:"-"`
	AccessTTL  int       `json:"-"`
	RefreshTTL int       `json:"-"` // seconds; 0: refresh tokens do not expire during a run
	Roles      *[]string `json:"-"`
	// AccessKind and RefreshAccessKind make the access token given at the
	// sign-in, or at each refresh, of a faulty kind (test_access_kind,
	// test_refresh_access_kind): the back must not grant access with it.
	AccessKind        string `json:"-"`
	RefreshAccessKind string `json:"-"`
	Refreshes         int    `json:"refreshes"`
	Reused            bool   `json:"reused"`
	Revoked           bool   `json:"revoked"`
}

type refreshState struct {
	family  *family
	used    bool
	expires time.Time // zero: no expiry
}

// testIssuer is one OpenID Connect issuer for tests: it publishes its keys,
// mints tokens of every kind on demand and runs a minimal Authorization Code +
// PKCE flow that signs the given user in at once (no form, no password), with
// refresh tokens and revocation.
type testIssuer struct {
	url      string // issuer identifier, also the base of its endpoints
	audience string
	clientID string // the only client registered for the web sign-in
	alg      string
	unlisted *signingKey // RS384, published, never accepted by a conforming back
	now      func() time.Time

	mu       sync.Mutex
	keys     []*signingKey // the last one signs
	codes    map[string]authCode
	refresh  map[string]*refreshState
	families []*family
	issued   []string // every token and code given out: never in a back log (AUT-7)
	fetches  int      // downloads of the published keys (cache check, AUT-1)
}

func newTestIssuer(issuerURL, audience, alg string) (*testIssuer, error) {
	return newTestIssuerFor(issuerURL, audience, testClientID, alg)
}

// newTestIssuerFor creates an issuer for its own audience and client.
func newTestIssuerFor(issuerURL, audience, clientID, alg string) (*testIssuer, error) {
	key, err := newSigningKey(alg)
	if err != nil {
		return nil, err
	}
	// A published key whose algorithm is asymmetric but outside the list of
	// stack-auth (ES256, EdDSA, RS256): a token it signs must be refused.
	unlisted, err := newSigningKey("RS384")
	if err != nil {
		return nil, err
	}
	return &testIssuer{
		url: issuerURL, audience: audience, clientID: clientID, alg: alg, now: time.Now,
		keys: []*signingKey{key}, unlisted: unlisted, codes: map[string]authCode{}, refresh: map[string]*refreshState{},
	}, nil
}

func (t *testIssuer) current() *signingKey {
	t.mu.Lock()
	defer t.mu.Unlock()
	return t.keys[len(t.keys)-1]
}

func (t *testIssuer) remember(values ...string) {
	t.mu.Lock()
	defer t.mu.Unlock()
	t.issued = append(t.issued, values...)
}

// rotate publishes a new key, which signs from now on; old keys stay published.
func (t *testIssuer) rotate() (string, error) {
	key, err := newSigningKey(t.alg)
	if err != nil {
		return "", err
	}
	t.mu.Lock()
	defer t.mu.Unlock()
	t.keys = append(t.keys, key)
	return key.kid, nil
}

func (t *testIssuer) jwks() map[string]any {
	t.mu.Lock()
	defer t.mu.Unlock()
	keys := make([]map[string]string, 0, len(t.keys))
	for _, k := range t.keys {
		keys = append(keys, k.jwk())
	}
	if t.unlisted != nil {
		keys = append(keys, t.unlisted.jwk())
	}
	return map[string]any{"keys": keys}
}

// mint returns a token of the asked kind.
func (t *testIssuer) mint(req mintRequest) (string, error) {
	now := t.now()
	roles := []string{"user"}
	if req.Roles != nil {
		roles = *req.Roles
	}
	aud := t.audience
	if req.Audience != "" {
		aud = req.Audience
	}
	subject := req.Subject
	if subject == "" {
		subject = randomID("sub")
	}
	ttl := 5 * time.Minute
	if req.TTL > 0 {
		ttl = time.Duration(req.TTL) * time.Second
	}
	claims := map[string]any{
		"iss": t.url, "aud": aud, "sub": subject, "jti": randomID("jti"),
		"iat": now.Unix(), "nbf": now.Unix(), "exp": now.Add(ttl).Unix(),
		"roles": roles,
	}
	if req.RealmRoles != nil {
		claims["realm_access"] = map[string]any{"roles": *req.RealmRoles}
	}
	if req.ClientID != "" {
		claims["azp"] = req.ClientID
	}
	if req.Email != "" {
		claims["email"] = req.Email
	}
	if req.Name != "" {
		claims["name"] = req.Name
	}
	key := t.current()
	header := map[string]any{"alg": key.alg, "typ": "JWT", "kid": key.kid}
	sign := key.sign
	switch req.Kind {
	case "valid":
	case "expired":
		claims["iat"], claims["nbf"], claims["exp"] = now.Add(-20*time.Minute).Unix(), now.Add(-20*time.Minute).Unix(), now.Add(-10*time.Minute).Unix()
	case "not-yet-valid":
		claims["nbf"], claims["exp"] = now.Add(10*time.Minute).Unix(), now.Add(20*time.Minute).Unix()
	case "bad-signature", "unknown-kid":
		// Signed by a key that the issuer never published.
		stranger, err := newSigningKey(t.alg)
		if err != nil {
			return "", err
		}
		sign = stranger.sign
		if req.Kind == "unknown-kid" {
			header["kid"] = stranger.kid
		}
	case "wrong-issuer":
		claims["iss"] = "https://wrong-issuer.invalid/realms/app"
	case "wrong-audience":
		claims["aud"] = "wrong-audience"
	case "alg-none":
		header = map[string]any{"alg": "none", "typ": "JWT"}
		sign = nil
	case "hs256-public-key":
		header = map[string]any{"alg": "HS256", "typ": "JWT", "kid": key.kid}
		sign = hs256Signer(key.publicPEM())
	case "rs384":
		header = map[string]any{"alg": "RS384", "typ": "JWT", "kid": t.unlisted.kid}
		sign = t.unlisted.sign
	case "no-iss", "no-aud", "no-sub", "no-exp", "no-iat":
		// Well signed, but without one of the claims stack-auth.md makes mandatory.
		delete(claims, strings.TrimPrefix(req.Kind, "no-"))
	default:
		return "", fmt.Errorf("unknown token kind %q (known: %s)", req.Kind, strings.Join(tokenKinds, ", "))
	}
	token, err := encodeJWT(header, claims, sign)
	if err == nil {
		t.remember(token)
	}
	return token, err
}

// Identity given by the issuer to a web sign-in: login_hint is the subject;
// the e-mail and the name are derived from it, so the suite knows the personal
// data it must never find in the back logs (PRV-1).
func webIdentity(subject string) (email, name string) {
	return subject + "@example.test", "Name " + subject
}

func (t *testIssuer) routes(mux *http.ServeMux, prefix string) {
	mux.HandleFunc("GET "+prefix+"/.well-known/openid-configuration", func(w http.ResponseWriter, _ *http.Request) {
		writeJSON(w, http.StatusOK, map[string]any{
			"issuer":                                t.url,
			"authorization_endpoint":                t.url + "/authorize",
			"token_endpoint":                        t.url + "/token",
			"revocation_endpoint":                   t.url + "/revoke",
			"jwks_uri":                              t.url + "/jwks",
			"response_types_supported":              []string{"code"},
			"grant_types_supported":                 []string{"authorization_code", "refresh_token"},
			"subject_types_supported":               []string{"public"},
			"id_token_signing_alg_values_supported": []string{t.alg},
			"code_challenge_methods_supported":      []string{"S256"},
			"token_endpoint_auth_methods_supported": []string{"none"},
		})
	})
	mux.HandleFunc("GET "+prefix+"/jwks", func(w http.ResponseWriter, _ *http.Request) {
		t.mu.Lock()
		t.fetches++
		t.mu.Unlock()
		writeJSON(w, http.StatusOK, t.jwks())
	})
	// The audience and client this issuer expects: a back must use the ones it
	// is configured with (AUT-8), never constants.
	mux.HandleFunc("GET "+prefix+"/test/config", func(w http.ResponseWriter, _ *http.Request) {
		writeJSON(w, http.StatusOK, map[string]string{"audience": t.audience, "client_id": t.clientID})
	})
	mux.HandleFunc("GET "+prefix+"/test/jwks-fetches", func(w http.ResponseWriter, _ *http.Request) {
		t.mu.Lock()
		defer t.mu.Unlock()
		writeJSON(w, http.StatusOK, map[string]int{"fetches": t.fetches})
	})
	mux.HandleFunc("POST "+prefix+"/test/mint", func(w http.ResponseWriter, r *http.Request) {
		var req mintRequest
		if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1<<16)).Decode(&req); err != nil {
			writeJSON(w, http.StatusBadRequest, map[string]string{"error": err.Error()})
			return
		}
		token, err := t.mint(req)
		if err != nil {
			writeJSON(w, http.StatusBadRequest, map[string]string{"error": err.Error()})
			return
		}
		writeJSON(w, http.StatusOK, map[string]string{"token": token})
	})
	mux.HandleFunc("POST "+prefix+"/test/rotate", func(w http.ResponseWriter, _ *http.Request) {
		kid, err := t.rotate()
		if err != nil {
			writeJSON(w, http.StatusInternalServerError, map[string]string{"error": err.Error()})
			return
		}
		writeJSON(w, http.StatusOK, map[string]string{"kid": kid})
	})
	// Everything the issuer gave out (tokens, codes): the suite looks for them in
	// the back log, including those the back received directly at sign-in.
	mux.HandleFunc("GET "+prefix+"/test/issued", func(w http.ResponseWriter, _ *http.Request) {
		t.mu.Lock()
		defer t.mu.Unlock()
		writeJSON(w, http.StatusOK, map[string]any{"issued": t.issued})
	})
	// State of the refresh token families of a subject: refreshes, reuse, revocation.
	mux.HandleFunc("POST "+prefix+"/test/code", func(w http.ResponseWriter, r *http.Request) {
		if err := r.ParseForm(); err != nil {
			writeJSON(w, http.StatusBadRequest, map[string]string{"error": "invalid_request"})
			return
		}
		t.mu.Lock()
		_, pending := t.codes[r.PostForm.Get("code")]
		t.mu.Unlock()
		writeJSON(w, http.StatusOK, map[string]bool{"pending": pending})
	})
	mux.HandleFunc("GET "+prefix+"/test/sessions", func(w http.ResponseWriter, r *http.Request) {
		sub := r.URL.Query().Get("sub")
		t.mu.Lock()
		defer t.mu.Unlock()
		out := []family{}
		for _, f := range t.families {
			if f.Subject == sub {
				out = append(out, *f)
			}
		}
		writeJSON(w, http.StatusOK, map[string]any{"families": out})
	})
	mux.HandleFunc("GET "+prefix+"/authorize", t.authorize)
	mux.HandleFunc("POST "+prefix+"/token", t.token)
	mux.HandleFunc("POST "+prefix+"/revoke", t.revoke)
}

func (t *testIssuer) authorize(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	redirect, err := url.Parse(q.Get("redirect_uri"))
	switch {
	case err != nil || !redirect.IsAbs():
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": "invalid_request", "error_description": "redirect_uri"})
		return
	case q.Get("response_type") != "code":
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": "invalid_request", "error_description": "response_type"})
		return
	case !contains(strings.Fields(q.Get("scope")), "openid"):
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": "invalid_scope", "error_description": "scope must contain openid"})
		return
	case q.Get("client_id") != t.clientID:
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": "invalid_client", "error_description": "unknown client_id"})
		return
	case q.Get("code_challenge_method") != "S256" || q.Get("code_challenge") == "":
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": "invalid_request", "error_description": "PKCE S256 required"})
		return
	}
	for _, k := range []string{"test_access_kind", "test_refresh_access_kind"} {
		if v := q.Get(k); v != "" && (v == "valid" || !contains(tokenKinds, v)) {
			writeJSON(w, http.StatusBadRequest, map[string]string{"error": "invalid_request", "error_description": k + ": a faulty token kind"})
			return
		}
	}
	subject := q.Get("login_hint")
	if subject == "" {
		subject = randomID("web")
	}
	ttl, _ := strconv.Atoi(q.Get("test_access_ttl"))
	refreshTTL, _ := strconv.Atoi(q.Get("test_refresh_ttl"))
	var roles *[]string
	if q.Has("test_roles") {
		list := []string{}
		for _, r := range strings.Split(q.Get("test_roles"), ",") {
			if r = strings.TrimSpace(r); r != "" {
				list = append(list, r)
			}
		}
		roles = &list
	}
	code := randomID("code")
	if n, _ := strconv.Atoi(q.Get("test_code_length")); n > len(code) && n <= 8192 {
		code += strings.Repeat("c", n-len(code)) // a long code that the token endpoint still accepts
	}
	t.mu.Lock()
	t.codes[code] = authCode{
		clientID: q.Get("client_id"), redirectURI: q.Get("redirect_uri"), challenge: q.Get("code_challenge"),
		nonce: q.Get("nonce"), subject: subject, accessTTL: ttl, refreshTTL: refreshTTL, idToken: q.Get("test_id_token"), roles: roles,
		accessKind: q.Get("test_access_kind"), refreshAccessKind: q.Get("test_refresh_access_kind"),
		expires: t.now().Add(time.Minute),
	}
	t.issued = append(t.issued, code)
	t.mu.Unlock()
	back := redirect.Query()
	back.Set("code", code)
	back.Set("state", q.Get("state"))
	back.Set("iss", t.url)                         // RFC 9207, as Keycloak sends it
	back.Set("session_state", randomID("session")) // added by some providers
	redirect.RawQuery = back.Encode()
	http.Redirect(w, r, redirect.String(), http.StatusFound)
}

func (t *testIssuer) token(w http.ResponseWriter, r *http.Request) {
	if err := r.ParseForm(); err != nil {
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": "invalid_request"})
		return
	}
	switch r.PostForm.Get("grant_type") {
	case "authorization_code":
		t.exchangeCode(w, r)
	case "refresh_token":
		t.exchangeRefresh(w, r)
	default:
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": "unsupported_grant_type"})
	}
}

func (t *testIssuer) exchangeCode(w http.ResponseWriter, r *http.Request) {
	code := r.PostForm.Get("code")
	t.mu.Lock()
	pending, found := t.codes[code]
	delete(t.codes, code) // single use
	t.mu.Unlock()
	sum := sha256.Sum256([]byte(r.PostForm.Get("code_verifier")))
	if !found || t.now().After(pending.expires) || pending.clientID != r.PostForm.Get("client_id") ||
		pending.redirectURI != r.PostForm.Get("redirect_uri") || b64(sum[:]) != pending.challenge {
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": "invalid_grant"})
		return
	}
	fam := &family{ID: randomID("family"), Subject: pending.subject, ClientID: pending.clientID, AccessTTL: pending.accessTTL,
		RefreshTTL: pending.refreshTTL, Roles: pending.roles, AccessKind: pending.accessKind, RefreshAccessKind: pending.refreshAccessKind}
	t.mu.Lock()
	t.families = append(t.families, fam)
	t.mu.Unlock()
	t.respondTokens(w, fam, pending.nonce, pending.idToken)
}

// exchangeRefresh rotates the refresh token; a consumed token used again
// revokes its whole family.
func (t *testIssuer) exchangeRefresh(w http.ResponseWriter, r *http.Request) {
	t.mu.Lock()
	state, found := t.refresh[r.PostForm.Get("refresh_token")]
	switch {
	case !found || state.family.Revoked || state.family.ClientID != r.PostForm.Get("client_id") ||
		(!state.expires.IsZero() && t.now().After(state.expires)):
		t.mu.Unlock()
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": "invalid_grant"})
		return
	case state.used:
		state.family.Reused, state.family.Revoked = true, true
		t.mu.Unlock()
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": "invalid_grant", "error_description": "refresh token reused: family revoked"})
		return
	}
	state.used = true
	state.family.Refreshes++
	fam := state.family
	t.mu.Unlock()
	t.respondTokens(w, fam, "", "refresh")
}

// idToken builds the ID token of a sign-in, faulty when the mode asks for it.
func (t *testIssuer) idToken(fam *family, nonce, mode string) (string, error) {
	key := t.current()
	now := t.now()
	header := map[string]any{"alg": key.alg, "typ": "JWT", "kid": key.kid}
	claims := map[string]any{"iss": t.url, "aud": fam.ClientID, "sub": fam.Subject, "nonce": nonce,
		"iat": now.Unix(), "exp": now.Add(5 * time.Minute).Unix()}
	sign := key.sign
	switch mode {
	case "":
	case "nonce-missing":
		delete(claims, "nonce")
	case "nonce-wrong":
		claims["nonce"] = randomID("nonce")
	case "bad-signature":
		stranger, err := newSigningKey(t.alg)
		if err != nil {
			return "", err
		}
		sign = stranger.sign
	case "expired":
		claims["iat"], claims["exp"] = now.Add(-20*time.Minute).Unix(), now.Add(-10*time.Minute).Unix()
	case "wrong-issuer":
		claims["iss"] = "https://wrong-issuer.invalid/realms/app"
	case "wrong-audience":
		claims["aud"] = "another-client"
	case "alg-none":
		header = map[string]any{"alg": "none", "typ": "JWT"}
		sign = nil
	default:
		return "", fmt.Errorf("unknown ID token mode %q", mode)
	}
	return encodeJWT(header, claims, sign)
}

// respondTokens answers the token endpoint; idMode "refresh" sends no ID token.
func (t *testIssuer) respondTokens(w http.ResponseWriter, fam *family, nonce, idMode string) {
	email, name := webIdentity(fam.Subject)
	kind := "valid"
	switch {
	case idMode != "refresh" && fam.AccessKind != "":
		kind = fam.AccessKind
	case idMode == "refresh" && fam.RefreshAccessKind != "":
		kind = fam.RefreshAccessKind
	}
	access, err := t.mint(mintRequest{Kind: kind, Subject: fam.Subject, Roles: fam.Roles, Email: email, Name: name, ClientID: fam.ClientID, TTL: fam.AccessTTL})
	if err != nil {
		writeJSON(w, http.StatusInternalServerError, map[string]string{"error": "server_error"})
		return
	}
	refresh := randomID("refresh") + randomID("")
	t.mu.Lock()
	state := &refreshState{family: fam}
	if fam.RefreshTTL > 0 {
		state.expires = t.now().Add(time.Duration(fam.RefreshTTL) * time.Second)
	}
	t.refresh[refresh] = state
	t.issued = append(t.issued, refresh)
	t.mu.Unlock()
	ttl := 300
	if fam.AccessTTL > 0 {
		ttl = fam.AccessTTL
	}
	body := map[string]any{"access_token": access, "refresh_token": refresh, "token_type": "Bearer", "expires_in": ttl}
	if idMode != "refresh" {
		idToken, err := t.idToken(fam, nonce, idMode)
		if err != nil {
			writeJSON(w, http.StatusInternalServerError, map[string]string{"error": "server_error"})
			return
		}
		t.remember(idToken)
		body["id_token"] = idToken
	}
	w.Header().Set("Cache-Control", "no-store")
	writeJSON(w, http.StatusOK, body)
}

// revoke implements RFC 7009 for refresh tokens: the whole family is revoked.
func (t *testIssuer) revoke(w http.ResponseWriter, r *http.Request) {
	if err := r.ParseForm(); err == nil {
		t.mu.Lock()
		if state, ok := t.refresh[r.PostForm.Get("token")]; ok {
			state.family.Revoked = true
		}
		t.mu.Unlock()
	}
	w.WriteHeader(http.StatusOK)
}

func writeJSON(w http.ResponseWriter, status int, v any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}

// issuerSet serves the two test issuers of a run: "a" signs with ES256, "b"
// with RS256 (AUT-8: two different issuers, keys and algorithms).
type issuerSet struct {
	base    string
	issuers map[string]*testIssuer
}

// issuerProfiles: the two issuers differ by key, algorithm, audience and client,
// so that a back with any of them hard-coded fails one of the passes (AUT-8).
var issuerProfiles = map[string]struct{ alg, audience, clientID string }{
	"a": {"ES256", testAudience, testClientID},
	"b": {"RS256", testAudience + "-b", testClientID + "-b"},
}

func newIssuerSet(base string) (*issuerSet, *http.ServeMux, error) {
	set := &issuerSet{base: base, issuers: map[string]*testIssuer{}}
	mux := http.NewServeMux()
	for _, name := range []string{"a", "b"} {
		p := issuerProfiles[name]
		iss, err := newTestIssuerFor(base+"/"+name, p.audience, p.clientID, p.alg)
		if err != nil {
			return nil, nil, err
		}
		set.issuers[name] = iss
		iss.routes(mux, "/"+name)
	}
	return set, mux, nil
}
