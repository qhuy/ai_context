package main

import (
	"crypto"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/hmac"
	"crypto/rsa"
	"crypto/sha256"
	"crypto/sha512"
	"crypto/x509"
	"encoding/base64"
	"encoding/json"
	"encoding/pem"
	"errors"
	"fmt"
	"math/big"
	"net/http"
	"slices"
	"strings"
	"sync"
	"time"
)

// keySet caches the published keys of the issuer and fetches them again on an
// unknown kid (rotation).
type keySet struct {
	url    string
	mu     sync.Mutex
	keys   map[string]crypto.PublicKey
	loaded bool
	newest string // old-key-refused: after a rotation, the only kid still trusted
}

func (k *keySet) get(kid string) (crypto.PublicKey, error) {
	k.mu.Lock()
	defer k.mu.Unlock()
	if has("old-key-refused") && k.newest != "" && kid != k.newest { // the old key, still published, refused
		return nil, fmt.Errorf("unknown kid")
	}
	if key, ok := k.keys[kid]; ok && !has("jwks-no-cache") {
		return key, nil
	}
	if k.loaded && has("jwks-cached-forever") {
		return nil, fmt.Errorf("unknown kid")
	}
	if has("jwks-no-cache") {
		if err := k.fetch(); err != nil {
			return nil, err
		}
	}
	rotated := k.loaded
	if err := k.fetch(); err != nil {
		return nil, err
	}
	if key, ok := k.keys[kid]; ok {
		if has("old-key-refused") && rotated {
			k.newest = kid
		}
		return key, nil
	}
	return nil, fmt.Errorf("unknown kid")
}

func (k *keySet) fetch() error {
	resp, err := http.Get(k.url)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	var doc struct {
		Keys []map[string]string `json:"keys"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&doc); err != nil {
		return err
	}
	k.keys = map[string]crypto.PublicKey{}
	for _, j := range doc.Keys {
		dec := func(s string) *big.Int {
			b, _ := base64.RawURLEncoding.DecodeString(s)
			return new(big.Int).SetBytes(b)
		}
		switch j["kty"] {
		case "EC":
			k.keys[j["kid"]] = &ecdsa.PublicKey{Curve: elliptic.P256(), X: dec(j["x"]), Y: dec(j["y"])}
		case "RSA":
			k.keys[j["kid"]] = &rsa.PublicKey{N: dec(j["n"]), E: int(dec(j["e"]).Int64())}
		}
	}
	k.loaded = true
	return nil
}

// identity is the authenticated caller.
type identity struct {
	issuer, subject, email, name string
	roles                        []string
	viaCookie                    bool
	session                      *session
}

func (id *identity) key() string {
	if has("subject-only-key") {
		return id.subject
	}
	return id.issuer + "|" + id.subject
}

func (id *identity) hasRole(role string) bool {
	if has("any-role-accepted") && len(id.roles) > 0 {
		return true
	}
	for _, r := range id.roles {
		if r == role {
			return true
		}
	}
	return false
}

var errToken = errors.New("invalid token")

// verify checks an access token and returns the caller.
func (s *server) verify(token string) (*identity, error) {
	claims, err := s.checkJWT(token, s.cfg.audience)
	if err != nil {
		return nil, err
	}
	return identityFrom(claims)
}

// verifyWeb checks an access token received in the web flow (callback and
// refresh); the web-access-unverified witness only reads its claims.
func (s *server) verifyWeb(token, step string) (*identity, error) {
	if has("web-access-unverified") {
		claims, err := unverifiedClaims(token)
		if err != nil {
			return nil, err
		}
		return identityFrom(claims)
	}
	var lenient []string // one check left out, in the web flow only
	if has("web-access-issuer-unchecked") {
		lenient = append(lenient, "issuer")
	}
	if (step == "callback" && has("web-callback-rs384-accepted")) || (step == "refresh" && has("web-refresh-rs384-accepted")) {
		lenient = append(lenient, "rs384")
	}
	claims, err := s.checkJWT(token, s.cfg.audience, lenient...)
	if err != nil {
		return nil, err
	}
	return identityFrom(claims)
}

func identityFrom(claims map[string]any) (*identity, error) {
	id := &identity{}
	id.issuer, _ = claims["iss"].(string)
	id.subject, _ = claims["sub"].(string)
	id.email, _ = claims["email"].(string)
	id.name, _ = claims["name"].(string)
	if id.subject == "" {
		return nil, errToken
	}
	rolesClaim, _ := claims["roles"].([]any)
	if has("realm-access-roles") { // Keycloak's claim instead of the contract claim
		realm, _ := claims["realm_access"].(map[string]any)
		rolesClaim, _ = realm["roles"].([]any)
	}
	if roles := rolesClaim; roles != nil {
		for _, r := range roles {
			if str, ok := r.(string); ok {
				id.roles = append(id.roles, str)
			}
		}
	}
	return id, nil
}

// checkJWT checks a JWT: allowed algorithms, signature by a published key,
// issuer, audience, expiry and not-before (each check has its defect).
func (s *server) checkJWT(token, audience string, lenient ...string) (map[string]any, error) {
	parts := strings.Split(token, ".")
	if len(parts) != 3 {
		return nil, errToken
	}
	var header map[string]any
	var claims map[string]any
	for i, dst := range []*map[string]any{&header, &claims} {
		raw, err := base64.RawURLEncoding.DecodeString(parts[i])
		if err != nil || json.Unmarshal(raw, dst) != nil {
			return nil, errToken
		}
	}
	alg, _ := header["alg"].(string)
	kid, _ := header["kid"].(string)
	input := []byte(parts[0] + "." + parts[1])
	sig, err := base64.RawURLEncoding.DecodeString(parts[2])
	if err != nil {
		return nil, errToken
	}
	switch {
	case has("signature-ignored"):
	case alg == "none" && has("alg-none-accepted"):
	case alg == "HS256" && has("hs256-accepted"):
		key, err := s.keys.get(kid)
		if err != nil {
			return nil, errToken
		}
		der, _ := x509.MarshalPKIXPublicKey(key)
		m := hmac.New(sha256.New, pem.EncodeToMemory(&pem.Block{Type: "PUBLIC KEY", Bytes: der}))
		m.Write(input)
		if !hmac.Equal(m.Sum(nil), sig) {
			return nil, errToken
		}
	case alg == "RS384" && (has("rs384-accepted") || slices.Contains(lenient, "rs384")): // any asymmetric algorithm the key allows
		key, err := s.keys.get(kid)
		if err != nil {
			return nil, errToken
		}
		pub, ok := key.(*rsa.PublicKey)
		sum := sha512.Sum384(input)
		if !ok || rsa.VerifyPKCS1v15(pub, crypto.SHA384, sum[:], sig) != nil {
			return nil, errToken
		}
	case alg == "ES256" || alg == "RS256":
		key, err := s.keys.get(kid)
		if err != nil {
			return nil, errToken
		}
		sum := sha256.Sum256(input)
		switch pub := key.(type) {
		case *ecdsa.PublicKey:
			if alg != "ES256" || len(sig) != 64 || !ecdsa.Verify(pub, sum[:], new(big.Int).SetBytes(sig[:32]), new(big.Int).SetBytes(sig[32:])) {
				return nil, errToken
			}
		case *rsa.PublicKey:
			if alg != "RS256" || rsa.VerifyPKCS1v15(pub, crypto.SHA256, sum[:], sig) != nil {
				return nil, errToken
			}
		}
	default:
		return nil, errToken
	}
	now := time.Now().Unix()
	num := func(k string) (int64, bool) {
		v, ok := claims[k].(float64)
		return int64(v), ok
	}
	optional := has("claims-optional") // checks a claim only when it is present
	if iss, present := claims["iss"].(string); iss != s.cfg.issuer && !has("issuer-ignored") && !slices.Contains(lenient, "issuer") && !(optional && !present) {
		return nil, errToken
	}
	if aud, present := claims["aud"].(string); aud != audience && !has("audience-ignored") && !(optional && !present) {
		return nil, errToken
	}
	if exp, ok := num("exp"); (!ok || exp <= now-30) && !has("expired-accepted") && !(optional && !ok) {
		return nil, errToken
	}
	if _, ok := num("iat"); !ok && !optional {
		return nil, errToken
	}
	if nbf, ok := num("nbf"); ok && nbf > now+30 && !has("nbf-ignored") {
		return nil, errToken
	}
	return claims, nil
}

// provider reads the discovery document of the issuer once.
type provider struct {
	issuer string
	mu     sync.Mutex
	doc    map[string]any
}

func (p *provider) endpoint(name string) (string, error) {
	p.mu.Lock()
	defer p.mu.Unlock()
	if p.doc == nil {
		resp, err := http.Get(p.issuer + "/.well-known/openid-configuration")
		if err != nil {
			return "", err
		}
		defer resp.Body.Close()
		if err := json.NewDecoder(resp.Body).Decode(&p.doc); err != nil {
			return "", err
		}
	}
	v, _ := p.doc[name].(string)
	if v == "" {
		return "", fmt.Errorf("discovery has no %s", name)
	}
	return v, nil
}

// limiter allows n calls per window and per client address.
type limiter struct {
	n      int
	window time.Duration
	mu     sync.Mutex
	calls  map[string][]time.Time
}

func newLimiter(n int, window time.Duration) *limiter {
	return &limiter{n: n, window: window, calls: map[string][]time.Time{}}
}

func (l *limiter) allow(client string) bool {
	l.mu.Lock()
	defer l.mu.Unlock()
	now := time.Now()
	kept := l.calls[client][:0]
	for _, t := range l.calls[client] {
		if now.Sub(t) < l.window {
			kept = append(kept, t)
		}
	}
	if len(kept) >= l.n {
		l.calls[client] = kept
		return false
	}
	l.calls[client] = append(kept, now)
	return true
}
