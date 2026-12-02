// Package notes is the example module of the starter code (D8, ARC-4): the
// model of a domain that crosses every layer (http.go → service.go → store.go
// → postgres.go), scoped to its owner. `make remove-example` removes it;
// docs/adding-a-domain.md, in apps/api, copies it into a new domain.
package notes

import (
	"context"
	"time"

	"api/internal/platform/apperr"
	"api/internal/platform/input"
	"api/internal/platform/page"
)

// Note is a note of the domain.
type Note struct {
	ID        string
	Title     string
	Body      string
	CreatedAt time.Time
	UpdatedAt time.Time
}

// Change lists the fields to change; nil leaves a field as it is.
type Change struct {
	Title *string
	Body  *string
}

// Limits of a note (contract: NoteCreate, NoteUpdate).
const (
	maxTitle = 200
	maxBody  = 10000
)

// Page is one page of notes and the cursor of the next one.
type Page struct {
	Items []Note
	Next  *string
}

// Service holds the rules of notes.
type Service struct {
	store Store
}

// NewService returns the note service on store.
func NewService(store Store) *Service {
	return &Service{store: store}
}

// Create adds a note of owner: a title of 1 to 200 characters and a body of at
// most 10 000 (empty when absent).
func (s *Service) Create(ctx context.Context, owner string, title, body *string) (Note, error) {
	errs := input.Length("title", title, 1, maxTitle)
	if title == nil {
		errs = append(errs, apperr.FieldError{Field: "title", Message: "required"})
	}
	errs = append(errs, input.Length("body", body, 0, maxBody)...)
	if err := apperr.Invalid(errs...); err != nil {
		return Note{}, err
	}
	b := ""
	if body != nil {
		b = *body
	}
	return s.store.Create(ctx, owner, *title, b)
}

// Get returns a note of owner; another owner's note is not found.
func (s *Service) Get(ctx context.Context, owner, id string) (Note, error) {
	if !input.IsUUID(id) {
		return Note{}, apperr.ErrNotFound
	}
	return s.store.Get(ctx, owner, id)
}

// List returns one page of the notes of owner, newest first.
func (s *Service) List(ctx context.Context, owner string, req page.Request) (Page, error) {
	rows, err := s.store.List(ctx, owner, req)
	if err != nil {
		return Page{}, err
	}
	items, next := page.Next(rows, req.Limit, func(n Note) page.Cursor {
		return page.Cursor{CreatedAt: n.CreatedAt, ID: n.ID}
	})
	return Page{Items: items, Next: next}, nil
}

// Update changes at least one field of a note of owner.
func (s *Service) Update(ctx context.Context, owner, id string, c Change) (Note, error) {
	errs := append(input.Length("title", c.Title, 1, maxTitle), input.Length("body", c.Body, 0, maxBody)...)
	if c.Title == nil && c.Body == nil {
		errs = append(errs, apperr.FieldError{Field: "", Message: "at least one of title and body"})
	}
	if err := apperr.Invalid(errs...); err != nil {
		return Note{}, err
	}
	if !input.IsUUID(id) {
		return Note{}, apperr.ErrNotFound
	}
	return s.store.Update(ctx, owner, id, c)
}

// Delete removes a note of owner.
func (s *Service) Delete(ctx context.Context, owner, id string) error {
	if !input.IsUUID(id) {
		return apperr.ErrNotFound
	}
	return s.store.Delete(ctx, owner, id)
}
