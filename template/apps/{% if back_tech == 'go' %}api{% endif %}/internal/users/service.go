// Package users is the account of the signed-in user (AUT-4): registered at
// its first valid request, identified by the issuer and subject of its token,
// deleted with all its data on request. It stores no password (D4) and no
// personal data beyond this key (PRV-1).
package users

import (
	"context"
	"errors"
	"time"
)

// User is an account.
type User struct {
	ID        string
	Issuer    string
	Subject   string
	CreatedAt time.Time
}

// ErrNoIdentity tells that issuer or subject is missing (a programming error upstream).
var ErrNoIdentity = errors.New("users: issuer and subject are required")

// Service holds the rules of accounts.
type Service struct {
	store Store
}

// NewService returns the account service on store.
func NewService(store Store) *Service {
	return &Service{store: store}
}

// Register returns the account of the caller, registering it at its first
// valid request; the key is the pair issuer and subject, never the subject alone.
func (s *Service) Register(ctx context.Context, issuer, subject string) (User, error) {
	if issuer == "" || subject == "" {
		return User{}, ErrNoIdentity
	}
	return s.store.Register(ctx, issuer, subject)
}

// Delete removes the account of the caller and all its data (PRV-1).
func (s *Service) Delete(ctx context.Context, issuer, subject string) error {
	if issuer == "" || subject == "" {
		return ErrNoIdentity
	}
	return s.store.Delete(ctx, issuer, subject)
}

// OwnerID returns the account id of the caller, for the domains whose data
// belongs to an account (wired in main.go, never imported by them).
func (s *Service) OwnerID(ctx context.Context, issuer, subject string) (string, error) {
	u, err := s.Register(ctx, issuer, subject)
	return u.ID, err
}
