package auth

import (
	"context"
	"errors"
	"fmt"
	"time"

	"github.com/golang-jwt/jwt/v5"
)

// allowedAlgorithms: asymmetric signatures only (stack-auth.md); none, HS*
// and any algorithm outside this list are refused before any key is looked up.
func allowedAlgorithms() []string { return []string{"ES256", "RS256", "EdDSA"} }

// clockSkew tolerated on exp, nbf and iat.
const clockSkew = 30 * time.Second

// Verifier checks JWTs of the issuer with golang-jwt: signature by a published
// key, issuer, audience, expiry, not-before and the required claims.
type Verifier struct {
	issuer string
	keys   *KeySet
	now    func() time.Time
}

// NewVerifier returns a verifier of the tokens of issuer.
func NewVerifier(issuer string, keys *KeySet) *Verifier {
	return &Verifier{issuer: issuer, keys: keys, now: time.Now}
}

// ErrInvalidToken is returned for a refused token (the reason stays in the server log).
var ErrInvalidToken = errors.New("invalid token")

type claims struct {
	jwt.RegisteredClaims
	Roles    []any            `json:"roles"`
	Nonce    string           `json:"nonce"`
	AuthTime *jwt.NumericDate `json:"auth_time"`
}

// verified holds the checked claims of a token.
type verified struct {
	identity Identity
	nonce    string
	expires  time.Time
	authTime time.Time // zero when the token has no auth_time
}

// Access checks an access token for audience and returns its caller.
func (v *Verifier) Access(ctx context.Context, raw, audience string) (Identity, error) {
	t, err := v.verify(ctx, raw, audience)
	if err != nil {
		return Identity{}, err
	}
	return t.identity, nil
}

func (v *Verifier) verify(ctx context.Context, raw, audience string) (verified, error) {
	parser := jwt.NewParser(
		jwt.WithValidMethods(allowedAlgorithms()),
		jwt.WithIssuer(v.issuer),
		jwt.WithAudience(audience),
		jwt.WithExpirationRequired(),
		jwt.WithIssuedAt(),
		jwt.WithLeeway(clockSkew),
		jwt.WithTimeFunc(v.now),
	)
	var c claims
	_, err := parser.ParseWithClaims(raw, &c, func(t *jwt.Token) (any, error) {
		kid, _ := t.Header["kid"].(string)
		if kid == "" {
			return nil, errors.New("token without kid")
		}
		return v.keys.Key(ctx, kid, t.Method.Alg())
	})
	if err != nil {
		return verified{}, fmt.Errorf("%w: %w", ErrInvalidToken, err)
	}
	// Required claims (contract): iss, aud and exp are enforced by the parser
	// options above; sub and iat are checked here.
	if c.Subject == "" || c.IssuedAt == nil {
		return verified{}, fmt.Errorf("%w: sub or iat missing", ErrInvalidToken)
	}
	roles := make([]string, 0, len(c.Roles))
	for _, r := range c.Roles {
		if s, ok := r.(string); ok && s != "" {
			roles = append(roles, s)
		}
	}
	out := verified{
		identity: Identity{Issuer: v.issuer, Subject: c.Subject, Roles: roles},
		nonce:    c.Nonce,
		expires:  c.ExpiresAt.Time,
	}
	if c.AuthTime != nil {
		out.authTime = c.AuthTime.Time
	}
	return out, nil
}
