package users

import (
	"context"
	"log/slog"
	"net/http"
	"time"

	"api/internal/auth"
	"api/internal/platform/problem"
	"api/internal/platform/web"
)

// userResponse is the User schema of the contract, distinct from the domain
// type: changing the storage never changes the API.
type userResponse struct {
	ID        string   `json:"id"`
	Issuer    string   `json:"issuer"`
	Subject   string   `json:"subject"`
	Roles     []string `json:"roles"`
	CreatedAt string   `json:"createdAt"`
}

func toResponse(u User, roles []string) userResponse {
	if roles == nil {
		roles = []string{}
	}
	return userResponse{ID: u.ID, Issuer: u.Issuer, Subject: u.Subject, Roles: roles, CreatedAt: u.CreatedAt.UTC().Format(time.RFC3339Nano)}
}

// Handler serves /v1/me.
type Handler struct {
	svc *Service
	log *slog.Logger
}

// NewHandler returns the handlers of the account.
func NewHandler(svc *Service, log *slog.Logger) *Handler {
	return &Handler{svc: svc, log: log}
}

// Routes lists the routes of the account; both require the role user.
func (h *Handler) Routes() []web.Route {
	return []web.Route{
		{Method: http.MethodGet, Path: "/v1/me", Access: web.Role("user"), Handler: h.getMe},
		{Method: http.MethodDelete, Path: "/v1/me", Access: web.Role("user"), Handler: h.deleteMe},
	}
}

func (h *Handler) getMe(w http.ResponseWriter, r *http.Request) {
	id, _ := auth.FromContext(r.Context())
	u, err := h.svc.Register(r.Context(), id.Issuer, id.Subject)
	if err != nil {
		problem.Respond(w, r, h.log, err)
		return
	}
	web.JSON(w, http.StatusOK, toResponse(u, id.Roles))
}

func (h *Handler) deleteMe(w http.ResponseWriter, r *http.Request) {
	id, _ := auth.FromContext(r.Context())
	if err := h.svc.Delete(r.Context(), id.Issuer, id.Subject); err != nil {
		problem.Respond(w, r, h.log, err)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}

// Profile is the account shown by GET /auth/session (auth.Accounts).
func (h *Handler) Profile(ctx context.Context, id auth.Identity) (any, error) {
	u, err := h.svc.Register(ctx, id.Issuer, id.Subject)
	if err != nil {
		return nil, err
	}
	return toResponse(u, id.Roles), nil
}
