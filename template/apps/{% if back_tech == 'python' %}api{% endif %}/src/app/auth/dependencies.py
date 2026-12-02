"""Access rules of the protected routes (AUT-2, AUT-3) and the ports ``app.auth`` consumes.

``requires(role)`` is the access rule of a protected route: an anonymous caller
or an invalid token gets 401, a change through the session cookie without its
CSRF token gets 403 ``csrf_failed``, a caller without the role gets 403
``forbidden``. A bearer token wins over the cookie. The value of the rule is the
caller (``Identity``), read by the route with ``Depends`` on the same rule.
"""

import logging
from typing import Final, NoReturn, Protocol

from starlette.requests import Request

from app.auth.identity import ACCESS_DENIED, Identity, security_event
from app.auth.sessions import WebSessions, same_secret
from app.auth.store import Session
from app.auth.verifier import InvalidTokenError, Verifier
from app.platform.errors import CSRF_FAILED, FORBIDDEN, UNAUTHENTICATED, ProblemError
from app.platform.routing import AccessRule, Port

_SAFE_METHODS: Final = frozenset({"GET", "HEAD", "OPTIONS"})


class Guard:
    """Authenticates the caller of a protected route and enforces its role."""

    def __init__(self, verifier: Verifier, audience: str, sessions: WebSessions, log: logging.Logger) -> None:
        self._verifier = verifier
        self._audience = audience
        self._sessions = sessions
        self._log = log

    async def check(self, request: Request, role: str) -> Identity:
        """The caller of ``request`` if it may use a route that requires ``role``."""
        identity, session = await self._authenticate(request)
        if identity is None:
            self._deny(UNAUTHENTICATED, "no credentials")
        changes = request.method not in _SAFE_METHODS
        if session is not None and changes and not same_secret(request.headers.get("x-csrf-token"), session.csrf_token):
            self._deny(CSRF_FAILED, "csrf token missing or wrong")
        if not identity.has_role(role):
            self._deny(FORBIDDEN, "role missing")
        return identity

    async def _authenticate(self, request: Request) -> tuple[Identity | None, Session | None]:
        header = request.headers.get("authorization")
        if header is not None:
            scheme, _, token = header.partition(" ")
            if scheme.lower() != "bearer" or not token.strip():
                self._deny(UNAUTHENTICATED, "invalid token")
            try:
                verified = await self._verifier.verify(token.strip(), self._audience)
            except InvalidTokenError as err:
                self._log.debug("bearer token refused", extra={"reason": str(err)})
                self._deny(UNAUTHENTICATED, "invalid token")
            return verified.identity, None
        session = await self._sessions.from_request(request)
        return (session.identity, session) if session is not None else (None, None)

    def _deny(self, code: str, reason: str) -> NoReturn:
        status = 401 if code == UNAUTHENTICATED else 403
        security_event(self._log, ACCESS_DENIED, status=status, code=code, reason=reason)
        raise ProblemError(code)


class RoleRule(AccessRule):
    """The access rule of a route that requires an authenticated caller holding ``role``."""

    def __init__(self, role: str) -> None:
        self.role = role
        self._required = role

    async def __call__(self, request: Request) -> Identity:
        """The caller, or a refusal (401, 403)."""
        guard: Guard = request.state.guard
        return await guard.check(request, self._required)


def requires(role: str) -> RoleRule:
    """The access rule that requires ``role`` (read in the ``roles`` claim of the token)."""
    return RoleRule(role)


async def current_session(request: Request) -> Session | None:
    """The web session of the request (``Depends``), read before any dependency that borrows a connection.

    Session reads use short transactions of their own; resolved first, they never
    wait for a connection while the request already holds one (a pool of N would
    otherwise freeze under N concurrent calls).
    """
    sessions: WebSessions = request.state.sessions
    return await sessions.from_request(request)


class AccountDirectory(Protocol):
    """The account of a caller, shown by ``GET /auth/session`` (provided by the users domain)."""

    async def profile(self, identity: Identity) -> dict[str, object]:
        """The User of the contract for ``identity``, registered at its first request."""


ACCOUNTS: Final = Port[AccountDirectory]("auth.accounts")
