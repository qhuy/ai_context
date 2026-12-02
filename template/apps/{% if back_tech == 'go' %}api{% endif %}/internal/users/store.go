package users

import "context"

// Store is the storage of accounts, declared here, by its consumer; postgres.go
// implements it.
type Store interface {
	// Register returns the account of issuer and subject, created if missing.
	Register(ctx context.Context, issuer, subject string) (User, error)
	// Delete removes the account and all its data; a missing account is not an error.
	Delete(ctx context.Context, issuer, subject string) error
}
