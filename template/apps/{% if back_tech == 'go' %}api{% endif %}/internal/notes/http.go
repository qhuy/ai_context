package notes

import (
	"log/slog"
	"net/http"
	"time"

	"api/internal/auth"
	"api/internal/platform/input"
	"api/internal/platform/page"
	"api/internal/platform/problem"
	"api/internal/platform/web"
)

// noteResponse is the Note schema of the contract, distinct from the domain type.
type noteResponse struct {
	ID        string `json:"id"`
	Title     string `json:"title"`
	Body      string `json:"body"`
	CreatedAt string `json:"createdAt"`
	UpdatedAt string `json:"updatedAt"`
}

type pageResponse struct {
	Items      []noteResponse `json:"items"`
	NextCursor *string        `json:"nextCursor"`
}

func toResponse(n Note) noteResponse {
	return noteResponse{ID: n.ID, Title: n.Title, Body: n.Body,
		CreatedAt: n.CreatedAt.UTC().Format(time.RFC3339Nano), UpdatedAt: n.UpdatedAt.UTC().Format(time.RFC3339Nano)}
}

// Handler serves /v1/notes: decode, call the service, encode; no rule here.
type Handler struct {
	svc    *Service
	owners Owners
	log    *slog.Logger
}

// NewHandler returns the handlers of notes; owners resolves the account of
// the caller.
func NewHandler(svc *Service, owners Owners, log *slog.Logger) *Handler {
	return &Handler{svc: svc, owners: owners, log: log}
}

// Routes lists the routes of notes; all require the role user.
func (h *Handler) Routes() []web.Route {
	user := web.Role("user")
	return []web.Route{
		{Method: http.MethodGet, Path: "/v1/notes", Access: user, Query: []string{"limit", "cursor"}, Handler: h.list},
		{Method: http.MethodPost, Path: "/v1/notes", Access: user, Handler: h.create},
		{Method: http.MethodGet, Path: "/v1/notes/{id}", Access: user, Handler: h.get},
		{Method: http.MethodPatch, Path: "/v1/notes/{id}", Access: user, Handler: h.update},
		{Method: http.MethodDelete, Path: "/v1/notes/{id}", Access: user, Handler: h.remove},
	}
}

// owner returns the account id of the caller, or answers the error.
func (h *Handler) owner(w http.ResponseWriter, r *http.Request) (string, bool) {
	id, _ := auth.FromContext(r.Context())
	owner, err := h.owners.OwnerID(r.Context(), id.Issuer, id.Subject)
	if err != nil {
		problem.Respond(w, r, h.log, err)
		return "", false
	}
	return owner, true
}

func (h *Handler) list(w http.ResponseWriter, r *http.Request) {
	req, err := page.Parse(r.URL.Query())
	if err != nil {
		problem.Respond(w, r, h.log, err)
		return
	}
	owner, ok := h.owner(w, r)
	if !ok {
		return
	}
	p, err := h.svc.List(r.Context(), owner, req)
	if err != nil {
		problem.Respond(w, r, h.log, err)
		return
	}
	out := pageResponse{Items: make([]noteResponse, 0, len(p.Items)), NextCursor: p.Next}
	for _, n := range p.Items {
		out.Items = append(out.Items, toResponse(n))
	}
	web.JSON(w, http.StatusOK, out)
}

func (h *Handler) create(w http.ResponseWriter, r *http.Request) {
	obj, err := input.Decode(w, r)
	if err != nil {
		problem.Respond(w, r, h.log, err)
		return
	}
	title, body := obj.String("title"), obj.String("body")
	if err := obj.Close(); err != nil {
		problem.Respond(w, r, h.log, err)
		return
	}
	owner, ok := h.owner(w, r)
	if !ok {
		return
	}
	n, err := h.svc.Create(r.Context(), owner, title, body)
	if err != nil {
		problem.Respond(w, r, h.log, err)
		return
	}
	w.Header().Set("Location", "/v1/notes/"+n.ID)
	web.JSON(w, http.StatusCreated, toResponse(n))
}

func (h *Handler) get(w http.ResponseWriter, r *http.Request) {
	owner, ok := h.owner(w, r)
	if !ok {
		return
	}
	n, err := h.svc.Get(r.Context(), owner, r.PathValue("id"))
	if err != nil {
		problem.Respond(w, r, h.log, err)
		return
	}
	web.JSON(w, http.StatusOK, toResponse(n))
}

func (h *Handler) update(w http.ResponseWriter, r *http.Request) {
	obj, err := input.Decode(w, r)
	if err != nil {
		problem.Respond(w, r, h.log, err)
		return
	}
	change := Change{Title: obj.String("title"), Body: obj.String("body")}
	if err := obj.Close(); err != nil {
		problem.Respond(w, r, h.log, err)
		return
	}
	owner, ok := h.owner(w, r)
	if !ok {
		return
	}
	n, err := h.svc.Update(r.Context(), owner, r.PathValue("id"), change)
	if err != nil {
		problem.Respond(w, r, h.log, err)
		return
	}
	web.JSON(w, http.StatusOK, toResponse(n))
}

func (h *Handler) remove(w http.ResponseWriter, r *http.Request) {
	owner, ok := h.owner(w, r)
	if !ok {
		return
	}
	if err := h.svc.Delete(r.Context(), owner, r.PathValue("id")); err != nil {
		problem.Respond(w, r, h.log, err)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}
