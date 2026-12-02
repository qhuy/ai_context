package main

import (
	"crypto"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/hmac"
	"crypto/rand"
	"crypto/rsa"
	"crypto/sha256"
	"crypto/sha512"
	"crypto/x509"
	"encoding/base64"
	"encoding/json"
	"encoding/pem"
	"fmt"
	"math/big"
	"strings"
)

// signingKey is one asymmetric key of a test issuer. Keys only live in memory:
// nothing secret is ever written to disk or to the repository.
type signingKey struct {
	kid  string
	alg  string // ES256 or RS256; RS384 for the key outside the list
	priv crypto.Signer
}

func newSigningKey(alg string) (*signingKey, error) {
	var priv crypto.Signer
	var err error
	switch alg {
	case "ES256":
		priv, err = ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	case "RS256", "RS384":
		priv, err = rsa.GenerateKey(rand.Reader, 2048)
	default:
		return nil, fmt.Errorf("unsupported algorithm %q", alg)
	}
	if err != nil {
		return nil, fmt.Errorf("generate %s key: %w", alg, err)
	}
	return &signingKey{kid: randomID("kid"), alg: alg, priv: priv}, nil
}

// jwk returns the public part of the key in JWK form.
func (k *signingKey) jwk() map[string]string {
	switch pub := k.priv.Public().(type) {
	case *ecdsa.PublicKey:
		return map[string]string{
			"kty": "EC", "crv": "P-256", "use": "sig", "alg": k.alg, "kid": k.kid,
			"x": b64(padded(pub.X, 32)), "y": b64(padded(pub.Y, 32)),
		}
	case *rsa.PublicKey:
		return map[string]string{
			"kty": "RSA", "use": "sig", "alg": k.alg, "kid": k.kid,
			"n": b64(pub.N.Bytes()), "e": b64(big.NewInt(int64(pub.E)).Bytes()),
		}
	}
	return nil
}

// publicPEM is the public key as PEM: the "secret" of the HS256 algorithm
// confusion attack, which a back must refuse.
func (k *signingKey) publicPEM() []byte {
	der, err := x509.MarshalPKIXPublicKey(k.priv.Public())
	if err != nil {
		return nil
	}
	return pem.EncodeToMemory(&pem.Block{Type: "PUBLIC KEY", Bytes: der})
}

func (k *signingKey) sign(signingInput []byte) ([]byte, error) {
	if k.alg == "RS384" { // an asymmetric algorithm outside the list of stack-auth
		sum := sha512.Sum384(signingInput)
		return rsa.SignPKCS1v15(rand.Reader, k.priv.(*rsa.PrivateKey), crypto.SHA384, sum[:])
	}
	sum := sha256.Sum256(signingInput)
	switch priv := k.priv.(type) {
	case *ecdsa.PrivateKey:
		r, s, err := ecdsa.Sign(rand.Reader, priv, sum[:])
		if err != nil {
			return nil, err
		}
		return append(padded(r, 32), padded(s, 32)...), nil
	case *rsa.PrivateKey:
		return rsa.SignPKCS1v15(rand.Reader, priv, crypto.SHA256, sum[:])
	}
	return nil, fmt.Errorf("unsupported key type %T", k.priv)
}

// encodeJWT builds header.payload.signature; sign is nil for alg=none.
func encodeJWT(header, claims map[string]any, sign func([]byte) ([]byte, error)) (string, error) {
	h, err := json.Marshal(header)
	if err != nil {
		return "", err
	}
	c, err := json.Marshal(claims)
	if err != nil {
		return "", err
	}
	input := b64(h) + "." + b64(c)
	if sign == nil {
		return input + ".", nil
	}
	sig, err := sign([]byte(input))
	if err != nil {
		return "", err
	}
	return input + "." + b64(sig), nil
}

func hs256Signer(secret []byte) func([]byte) ([]byte, error) {
	return func(input []byte) ([]byte, error) {
		m := hmac.New(sha256.New, secret)
		m.Write(input)
		return m.Sum(nil), nil
	}
}

// decodeJWT returns the header and claims of a token without checking it.
func decodeJWT(token string) (map[string]any, map[string]any, error) {
	parts := strings.Split(token, ".")
	if len(parts) != 3 {
		return nil, nil, fmt.Errorf("token has %d parts", len(parts))
	}
	var header, claims map[string]any
	for i, dst := range []*map[string]any{&header, &claims} {
		raw, err := base64.RawURLEncoding.DecodeString(parts[i])
		if err != nil {
			return nil, nil, err
		}
		if err := json.Unmarshal(raw, dst); err != nil {
			return nil, nil, err
		}
	}
	return header, claims, nil
}

func b64(b []byte) string { return base64.RawURLEncoding.EncodeToString(b) }

func padded(n *big.Int, size int) []byte {
	out := make([]byte, size)
	return n.FillBytes(out)
}

// randomID returns prefix-<16 random hex characters>.
func randomID(prefix string) string {
	b := make([]byte, 8)
	if _, err := rand.Read(b); err != nil {
		panic(err) // crypto/rand never fails on supported platforms
	}
	return fmt.Sprintf("%s-%x", prefix, b)
}
