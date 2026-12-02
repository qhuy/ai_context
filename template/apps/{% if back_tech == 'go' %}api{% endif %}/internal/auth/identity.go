// Package auth implements the authentication protocol of .ai/rules/stack-auth.md
// for the back: access tokens of the OpenID Connect provider checked at every
// request, deny by default with roles read from the token, and the web session
// carried by an HttpOnly cookie with CSRF protection. It depends on no domain.
package auth

import (
	"context"
	"slices"
)

// Identity is the authenticated caller. Issuer and Subject identify the user;
// Roles come from the roles claim of the access token only.
type Identity struct {
	Issuer  string
	Subject string
	Roles   []string
	// ViaSession is true when the caller came with the web session cookie.
	ViaSession bool
}

// HasRole reports whether the caller holds role.
func (id Identity) HasRole(role string) bool {
	return slices.Contains(id.Roles, role)
}

type identityKey struct{}

// WithIdentity returns ctx carrying id (set by the guard of protected routes).
func WithIdentity(ctx context.Context, id Identity) context.Context {
	return context.WithValue(ctx, identityKey{}, id)
}

// FromContext returns the caller of a protected route.
func FromContext(ctx context.Context) (Identity, bool) {
	id, ok := ctx.Value(identityKey{}).(Identity)
	return id, ok
}
