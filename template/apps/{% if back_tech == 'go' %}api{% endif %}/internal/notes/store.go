package notes

import (
	"context"

	"api/internal/platform/page"
)

// Reader reads the notes of one owner; another owner's note is apperr.ErrNotFound.
type Reader interface {
	Get(ctx context.Context, owner, id string) (Note, error)
	// List returns up to req.Limit+1 notes in the contract order, after req.After.
	List(ctx context.Context, owner string, req page.Request) ([]Note, error)
}

// Writer changes the notes of one owner.
type Writer interface {
	Create(ctx context.Context, owner string, title, body string) (Note, error)
	Update(ctx context.Context, owner, id string, change Change) (Note, error)
	Delete(ctx context.Context, owner, id string) error
}

// Store is the storage of notes, declared here by its consumer; postgres.go
// implements it.
type Store interface {
	Reader
	Writer
}

// Owners gives the account id of a caller. The users domain implements it;
// main.go wires it (a domain never imports another one).
type Owners interface {
	OwnerID(ctx context.Context, issuer, subject string) (string, error)
}
