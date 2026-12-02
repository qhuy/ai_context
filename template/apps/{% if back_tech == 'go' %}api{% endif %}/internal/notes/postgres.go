package notes

import (
	"context"

	"github.com/jackc/pgx/v5/pgxpool"

	"api/internal/platform/apperr"
	"api/internal/platform/db"
	"api/internal/platform/page"
)

// Postgres stores notes in PostgreSQL (queries in queries.sql, sqlc). Every
// query is scoped by owner.
type Postgres struct {
	q *Queries
}

// NewPostgres returns the note store of pool.
func NewPostgres(pool *pgxpool.Pool) *Postgres {
	return &Postgres{q: New(pool)}
}

// Create inserts a note.
func (p *Postgres) Create(ctx context.Context, owner, title, body string) (Note, error) {
	r, err := p.q.CreateNote(ctx, CreateNoteParams{OwnerID: owner, Title: title, Body: body})
	if err != nil {
		return Note{}, db.Err(err)
	}
	return Note(r), nil
}

// Get reads a note of owner.
func (p *Postgres) Get(ctx context.Context, owner, id string) (Note, error) {
	r, err := p.q.GetNote(ctx, GetNoteParams{ID: id, OwnerID: owner})
	if err != nil {
		return Note{}, db.Err(err)
	}
	return Note(r), nil
}

// List reads Limit+1 notes in one query: the extra one tells whether a next
// page exists.
func (p *Postgres) List(ctx context.Context, owner string, req page.Request) ([]Note, error) {
	size := int32(req.Limit + 1) //nolint:gosec // bounded by page.MaxLimit
	var out []Note
	if req.After == nil {
		rows, err := p.q.ListFirstNotes(ctx, ListFirstNotesParams{OwnerID: owner, Limit: size})
		if err != nil {
			return nil, db.Err(err)
		}
		for _, r := range rows {
			out = append(out, Note(r))
		}
		return out, nil
	}
	rows, err := p.q.ListNotesAfter(ctx, ListNotesAfterParams{
		OwnerID: owner, AfterCreatedAt: req.After.CreatedAt, AfterID: req.After.ID, PageSize: size,
	})
	if err != nil {
		return nil, db.Err(err)
	}
	for _, r := range rows {
		out = append(out, Note(r))
	}
	return out, nil
}

// Update changes a note of owner.
func (p *Postgres) Update(ctx context.Context, owner, id string, c Change) (Note, error) {
	r, err := p.q.UpdateNote(ctx, UpdateNoteParams{Title: c.Title, Body: c.Body, ID: id, OwnerID: owner})
	if err != nil {
		return Note{}, db.Err(err)
	}
	return Note(r), nil
}

// Delete removes a note of owner; none removed is not found.
func (p *Postgres) Delete(ctx context.Context, owner, id string) error {
	n, err := p.q.DeleteNote(ctx, DeleteNoteParams{ID: id, OwnerID: owner})
	if err != nil {
		return db.Err(err)
	}
	if n == 0 {
		return apperr.ErrNotFound
	}
	return nil
}
