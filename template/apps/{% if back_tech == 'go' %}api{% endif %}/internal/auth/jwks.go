package auth

import (
	"context"
	"crypto"
	"crypto/ecdsa"
	"crypto/ed25519"
	"crypto/elliptic"
	"crypto/rsa"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"math"
	"math/big"
	"net/http"
	"sync"
	"time"
)

// KeySet caches the public keys published by the identity provider (JWKS).
// A known key is served from the cache; an unknown kid, or a cache older than
// an hour, downloads the keys again. Downloads are shared (callers wait for
// the one in flight, and give up when their request ends) and budgeted (a few
// at once, then one per second): a flood of forged kids is refused at once
// instead of queuing, and a real new key after a rotation is still fetched.
type KeySet struct {
	url    func(context.Context) (string, error)
	client *http.Client
	maxAge time.Duration
	burst  float64 // downloads allowed at once
	perSec float64 // budget refill
	now    func() time.Time

	mu        sync.RWMutex
	keys      map[string]publicKey
	fetchedAt time.Time

	fmu      sync.Mutex // guards the fields below
	inflight *flight
	budget   float64
	refilled time.Time
}

// flight is one download in progress, shared by every caller.
type flight struct {
	done chan struct{}
	err  error
}

type publicKey struct {
	key crypto.PublicKey
	alg string // the alg of the JWK, "" when not declared
}

// NewKeySet returns a key set read from the JWKS document at url (resolved
// lazily, for instance from the discovery document).
func NewKeySet(url func(context.Context) (string, error), client *http.Client) *KeySet {
	return &KeySet{url: url, client: client, maxAge: time.Hour, burst: 3, perSec: 1, now: time.Now,
		keys: map[string]publicKey{}, budget: 3}
}

// errUnknownKey: no published key has this kid.
var errUnknownKey = errors.New("unknown signing key")

// errDownloadBudget: too many downloads lately; the unknown kid is refused.
var errDownloadBudget = errors.New("jwks download budget spent")

// Key returns the public key kid for a token signed with alg.
func (k *KeySet) Key(ctx context.Context, kid, alg string) (crypto.PublicKey, error) {
	if key, fresh, ok := k.cached(kid); ok && fresh {
		return checkAlg(key, alg)
	}
	if err := k.download(ctx); err != nil {
		if key, _, ok := k.cached(kid); ok && !errors.Is(err, context.Canceled) { // provider down: a known key stays usable
			return checkAlg(key, alg)
		}
		return nil, err
	}
	key, _, ok := k.cached(kid)
	if !ok {
		return nil, errUnknownKey
	}
	return checkAlg(key, alg)
}

// download joins the download in flight, or starts one within the budget.
// The download itself is detached from the caller (bounded to five seconds),
// so a cancelled caller never cancels it for the others.
func (k *KeySet) download(ctx context.Context) error {
	k.fmu.Lock()
	f := k.inflight
	if f == nil {
		now := k.now()
		k.budget = math.Min(k.burst, k.budget+now.Sub(k.refilled).Seconds()*k.perSec)
		k.refilled = now
		if k.budget < 1 {
			k.fmu.Unlock()
			return errDownloadBudget
		}
		k.budget--
		f = &flight{done: make(chan struct{})}
		k.inflight = f
		go func() {
			dctx, cancel := context.WithTimeout(context.WithoutCancel(ctx), 5*time.Second)
			defer cancel()
			f.err = k.refresh(dctx)
			k.fmu.Lock()
			k.inflight = nil
			k.fmu.Unlock()
			close(f.done)
		}()
	}
	k.fmu.Unlock()
	select {
	case <-f.done:
		return f.err
	case <-ctx.Done():
		return ctx.Err()
	}
}

func (k *KeySet) cached(kid string) (publicKey, bool, bool) {
	k.mu.RLock()
	defer k.mu.RUnlock()
	key, ok := k.keys[kid]
	return key, k.now().Sub(k.fetchedAt) < k.maxAge, ok
}

// checkAlg refuses a key whose declared algorithm differs from the token's.
func checkAlg(key publicKey, alg string) (crypto.PublicKey, error) {
	if key.alg != "" && key.alg != alg {
		return nil, fmt.Errorf("key declared for %s, token signed with %s", key.alg, alg)
	}
	return key.key, nil
}

type jwk struct {
	Kty string `json:"kty"`
	Kid string `json:"kid"`
	Use string `json:"use"`
	Alg string `json:"alg"`
	Crv string `json:"crv"`
	X   string `json:"x"`
	Y   string `json:"y"`
	N   string `json:"n"`
	E   string `json:"e"`
}

func (k *KeySet) refresh(ctx context.Context) error {
	url, err := k.url(ctx)
	if err != nil {
		return err
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, url, nil)
	if err != nil {
		return fmt.Errorf("jwks request: %w", err)
	}
	resp, err := k.client.Do(req)
	if err != nil {
		return fmt.Errorf("jwks download: %w", err)
	}
	defer func() { _ = resp.Body.Close() }()
	if resp.StatusCode != http.StatusOK {
		return fmt.Errorf("jwks download: status %d", resp.StatusCode)
	}
	var doc struct {
		Keys []jwk `json:"keys"`
	}
	if err := json.NewDecoder(io.LimitReader(resp.Body, 1<<20)).Decode(&doc); err != nil {
		return fmt.Errorf("jwks document: %w", err)
	}
	keys := map[string]publicKey{}
	for _, j := range doc.Keys {
		if j.Kid == "" || (j.Use != "" && j.Use != "sig") {
			continue
		}
		if key, err := j.publicKey(); err == nil {
			keys[j.Kid] = publicKey{key: key, alg: j.Alg}
		}
	}
	k.mu.Lock()
	k.keys, k.fetchedAt = keys, k.now()
	k.mu.Unlock()
	return nil
}

// publicKey decodes an EC P-256, RSA (2048 bits at least) or Ed25519 key.
func (j jwk) publicKey() (crypto.PublicKey, error) {
	b64 := func(s string) ([]byte, error) { return base64.RawURLEncoding.DecodeString(s) }
	switch j.Kty {
	case "EC":
		if j.Crv != "P-256" {
			return nil, errors.New("unsupported curve")
		}
		x, errX := b64(j.X)
		y, errY := b64(j.Y)
		if errX != nil || errY != nil || len(x) != 32 || len(y) != 32 {
			return nil, errors.New("invalid EC key")
		}
		raw := append(append([]byte{4}, x...), y...)
		key, err := ecdsa.ParseUncompressedPublicKey(elliptic.P256(), raw)
		if err != nil {
			return nil, fmt.Errorf("invalid EC key: %w", err)
		}
		return key, nil
	case "RSA":
		n, errN := b64(j.N)
		e, errE := b64(j.E)
		if errN != nil || errE != nil || len(n) < 256 || len(e) == 0 || len(e) > 4 {
			return nil, errors.New("invalid RSA key")
		}
		return &rsa.PublicKey{N: new(big.Int).SetBytes(n), E: int(new(big.Int).SetBytes(e).Int64())}, nil
	case "OKP":
		x, err := b64(j.X)
		if j.Crv != "Ed25519" || err != nil || len(x) != ed25519.PublicKeySize {
			return nil, errors.New("invalid OKP key")
		}
		return ed25519.PublicKey(x), nil
	}
	return nil, errors.New("unsupported key type")
}
