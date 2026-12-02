package auth

import (
	"context"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/base64"
	"encoding/json"
	"errors"
	"go/parser"
	"go/token"
	"net/http"
	"path/filepath"
	"strings"
	"sync"
	"testing"
	"time"

	"api/internal/platform/oidctest"
)

func newVerifier(p *oidctest.Provider) (*Verifier, *KeySet) {
	keys := NewKeySet(func(context.Context) (string, error) { return p.URL + "/jwks", nil }, http.DefaultClient)
	return NewVerifier(p.Issuer, keys), keys
}

// unsigned builds a token with the given header and claims and a fake signature.
func unsigned(header, claims map[string]any, sig string) string {
	enc := func(v any) string {
		raw, _ := json.Marshal(v)
		return base64.RawURLEncoding.EncodeToString(raw)
	}
	return enc(header) + "." + enc(claims) + "." + sig
}

func TestVerifierChecksEveryToken(t *testing.T) {
	p := oidctest.New(t, "app-api", "app")
	v, _ := newVerifier(p)
	ctx := context.Background()
	if id, err := v.Access(ctx, p.Access("alice", "user", "admin"), "app-api"); err != nil || id.Subject != "alice" || !id.HasRole("admin") || id.Issuer != p.URL {
		t.Fatalf("valid token refused: %+v %v", id, err)
	}
	now := time.Now()
	with := func(edit func(c oidctest.Claims)) string {
		c := p.AccessClaims("alice", "user")
		edit(c)
		return p.Token(c)
	}
	valid := p.Access("alice", "user")
	parts := strings.Split(valid, ".")
	header := map[string]any{"alg": "HS256", "kid": "k0", "typ": "JWT"}
	mac := hmac.New(sha256.New, []byte("public key used as an HMAC secret"))
	mac.Write([]byte(parts[0] + "." + parts[1]))
	cases := map[string]string{
		"expired":        with(func(c oidctest.Claims) { c["exp"] = now.Add(-10 * time.Minute).Unix() }),
		"not yet valid":  with(func(c oidctest.Claims) { c["nbf"] = now.Add(10 * time.Minute).Unix() }),
		"issued later":   with(func(c oidctest.Claims) { c["iat"] = now.Add(10 * time.Minute).Unix() }),
		"wrong issuer":   with(func(c oidctest.Claims) { c["iss"] = "https://evil.example" }),
		"wrong audience": with(func(c oidctest.Claims) { c["aud"] = "other-api" }),
		"no iss":         with(func(c oidctest.Claims) { delete(c, "iss") }),
		"no aud":         with(func(c oidctest.Claims) { delete(c, "aud") }),
		"no sub":         with(func(c oidctest.Claims) { delete(c, "sub") }),
		"no exp":         with(func(c oidctest.Claims) { delete(c, "exp") }),
		"no iat":         with(func(c oidctest.Claims) { delete(c, "iat") }),
		"bad signature":  parts[0] + "." + parts[1] + "." + base64.RawURLEncoding.EncodeToString(make([]byte, 64)),
		"alg none":       unsigned(map[string]any{"alg": "none", "kid": "k0"}, p.AccessClaims("alice", "user"), ""),
		"hs256":          unsigned(header, p.AccessClaims("alice", "user"), base64.RawURLEncoding.EncodeToString(mac.Sum(nil))),
		"rs384":          unsigned(map[string]any{"alg": "RS384", "kid": "k0"}, p.AccessClaims("alice", "user"), "c2ln"),
		"no kid":         unsigned(map[string]any{"alg": "ES256"}, p.AccessClaims("alice", "user"), "c2ln"),
		"unknown kid":    unsigned(map[string]any{"alg": "ES256", "kid": "k9"}, p.AccessClaims("alice", "user"), parts[2]),
		"malformed":      "not.a.jwt",
		"empty":          "",
	}
	for name, token := range cases {
		t.Run(name, func(t *testing.T) {
			if _, err := v.Access(ctx, token, "app-api"); !errors.Is(err, ErrInvalidToken) {
				t.Fatalf("%s accepted (err=%v)", name, err)
			}
		})
	}
}

func TestVerifierReadsOnlyStringRoles(t *testing.T) {
	p := oidctest.New(t, "app-api", "app")
	v, _ := newVerifier(p)
	c := p.AccessClaims("alice")
	c["roles"] = []any{"user", 7, "", "admin"}
	c["realm_access"] = map[string]any{"roles": []string{"owner"}}
	id, err := v.Access(context.Background(), p.Token(c), "app-api")
	if err != nil {
		t.Fatal(err)
	}
	if strings.Join(id.Roles, ",") != "user,admin" || id.HasRole("owner") {
		t.Fatalf("roles read outside the roles claim or kept invalid: %v", id.Roles)
	}
}

func TestKeySetCachesAndFollowsRotation(t *testing.T) {
	p := oidctest.New(t, "app-api", "app")
	v, _ := newVerifier(p)
	ctx := context.Background()
	old := p.Access("alice", "user")
	for range 5 {
		if _, err := v.Access(ctx, p.Access("alice", "user"), "app-api"); err != nil {
			t.Fatal(err)
		}
	}
	if p.Fetches() != 1 {
		t.Fatalf("keys downloaded %d times for six tokens of one known key: no cache", p.Fetches())
	}
	p.Rotate()
	if _, err := v.Access(ctx, p.Access("bob", "user"), "app-api"); err != nil {
		t.Fatalf("token of the new key refused after rotation: %v", err)
	}
	if p.Fetches() != 2 {
		t.Fatalf("an unknown kid must download the keys once more, got %d downloads", p.Fetches())
	}
	if _, err := v.Access(ctx, old, "app-api"); err != nil {
		t.Fatalf("token of the old key, still published, refused after rotation: %v", err)
	}
}

// TestKeySetBoundsDownloads: forged kids never queue up. Concurrent lookups
// share one download, downloads stay within the budget, a lookup over the
// budget is refused at once, a cancelled lookup returns at once, and a real
// new key right after a probe is still accepted.
func TestKeySetBoundsDownloads(t *testing.T) {
	p := oidctest.New(t, "app-api", "app")
	_, keys := newVerifier(p)
	ctx := context.Background()
	began := time.Now()
	var wg sync.WaitGroup
	for range 20 {
		wg.Add(1)
		go func() {
			defer wg.Done()
			if _, err := keys.Key(ctx, "forged", "ES256"); err == nil {
				t.Error("a forged kid was accepted")
			}
		}()
	}
	wg.Wait()
	if took := time.Since(began); took > time.Second {
		t.Fatalf("20 forged kids took %s: lookups queued behind each other", took)
	}
	if n := p.Fetches(); n < 1 || n > 3 {
		t.Fatalf("20 forged kids caused %d downloads, want 1 to 3 (shared, within the budget)", n)
	}
	fast := time.Now()
	for range 10 {
		_, _ = keys.Key(ctx, "forged-again", "ES256")
	}
	if p.Fetches() > 3 || time.Since(fast) > 200*time.Millisecond {
		t.Fatalf("over the budget, lookups must be refused at once (%d downloads, %s)", p.Fetches(), time.Since(fast))
	}
	cancelled, cancel := context.WithCancel(ctx)
	cancel()
	if _, err := keys.Key(cancelled, "nope", "ES256"); err == nil {
		t.Fatal("a cancelled lookup of an unknown kid must fail")
	}
	fresh, _ := newVerifier(p)
	if _, err := fresh.keys.Key(ctx, "forged", "ES256"); err == nil {
		t.Fatal("forged kid accepted")
	}
	p.Rotate()
	if _, err := fresh.Access(ctx, p.Access("rotated", "user"), "app-api"); err != nil {
		t.Fatalf("a new key right after a forged probe must still be accepted: %v", err)
	}
}

func TestKeySetKeepsKnownKeysWhenTheProviderIsDown(t *testing.T) {
	p := oidctest.New(t, "app-api", "app")
	_, keys := newVerifier(p)
	ctx := context.Background()
	if _, err := keys.Key(ctx, "k0", "ES256"); err != nil {
		t.Fatal(err)
	}
	if _, err := keys.Key(ctx, "k0", "RS256"); err == nil {
		t.Fatal("a key declared for ES256 must not verify an RS256 token")
	}
	keys.maxAge = 0 // every key is stale now
	keys.url = func(context.Context) (string, error) { return "http://127.0.0.1:1/jwks", nil }
	if _, err := keys.Key(ctx, "k0", "ES256"); err != nil {
		t.Fatalf("a known key must stay usable while the provider is unreachable: %v", err)
	}
	if _, err := keys.Key(ctx, "k5", "ES256"); err == nil {
		t.Fatal("an unknown key cannot be trusted while the provider is unreachable")
	}
}

func TestJWKDecoding(t *testing.T) {
	b64 := func(b []byte) string { return base64.RawURLEncoding.EncodeToString(b) }
	long := make([]byte, 256)
	long[0] = 0xc1
	for name, k := range map[string]jwk{
		"rsa": {Kty: "RSA", N: b64(long), E: b64([]byte{1, 0, 1})},
		"okp": {Kty: "OKP", Crv: "Ed25519", X: b64(make([]byte, 32))},
	} {
		if _, err := k.publicKey(); err != nil {
			t.Errorf("%s: %v", name, err)
		}
	}
	for name, k := range map[string]jwk{
		"short rsa":  {Kty: "RSA", N: b64(make([]byte, 64)), E: b64([]byte{1, 0, 1})},
		"p384":       {Kty: "EC", Crv: "P-384"},
		"bad ec":     {Kty: "EC", Crv: "P-256", X: "!", Y: "!"},
		"bad okp":    {Kty: "OKP", Crv: "X25519"},
		"oct secret": {Kty: "oct"},
	} {
		if _, err := k.publicKey(); err == nil {
			t.Errorf("%s accepted", name)
		}
	}
}

// TestRandomTokens: session ids, CSRF tokens, states and verifiers come from
// crypto/rand, 256 bits for the session (ASVS V3.2.2, V6.3.1).
func TestRandomTokens(t *testing.T) {
	seen := map[string]bool{}
	for range 1000 {
		v := randomToken(32)
		raw, err := base64.RawURLEncoding.DecodeString(v)
		if err != nil || len(raw) != 32 || seen[v] {
			t.Fatalf("random token %q: %v (len %d, repeated %v)", v, err, len(raw), seen[v])
		}
		seen[v] = true
	}
	if pkceChallenge("dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk") != "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM" {
		t.Fatal("PKCE S256 challenge differs from RFC 7636, appendix B")
	}
	// ASVS V3.2.4, V6.3.1: the secrets of this package come from crypto/rand,
	// never from math/rand.
	files, _ := filepath.Glob("*.go")
	cryptoRand := false
	for _, f := range files {
		if strings.HasSuffix(f, "_test.go") {
			continue
		}
		parsed, err := parser.ParseFile(token.NewFileSet(), f, nil, parser.ImportsOnly)
		if err != nil {
			t.Fatal(err)
		}
		for _, imp := range parsed.Imports {
			switch strings.Trim(imp.Path.Value, `"`) {
			case "crypto/rand":
				cryptoRand = true
			case "math/rand", "math/rand/v2":
				t.Errorf("%s imports %s: secrets must come from crypto/rand", f, imp.Path.Value)
			}
		}
	}
	if !cryptoRand {
		t.Error("no file of package auth uses crypto/rand")
	}
}
