"""The web sign-in (AUT-6): ``/auth/login``, ``/auth/callback``, ``/auth/logout``, ``/auth/session``.

Public routes of the contract, each one rate limited. The sign-in is
Authorization Code + PKCE (S256) with ``state`` and ``nonce``, bound to the
browser by an HttpOnly cookie; the answer of the provider is checked before
anything else, then the code is exchanged and both tokens are checked.
"""

from dataclasses import replace
from datetime import timedelta
from types import MappingProxyType
from typing import Annotated, Final
from urllib.parse import urlencode

from fastapi import APIRouter, Depends
from pydantic import BaseModel, ConfigDict, Field
from starlette.requests import Request
from starlette.responses import Response

from app.auth.dependencies import ACCOUNTS, AccountDirectory, current_session
from app.auth.identity import ACCESS_DENIED, LOGIN_FAILED, LOGIN_SUCCEEDED, SESSION_REVOKED, security_event
from app.auth.sessions import (
    LOGIN_COOKIE,
    LOGIN_TTL,
    SESSION_COOKIE,
    WebSessions,
    digest,
    pkce_challenge,
    random_token,
    same_secret,
    set_cookie,
)
from app.auth.store import LoginRequest, Session
from app.auth.verifier import CLOCK_SKEW, InvalidTokenError
from app.platform.errors import BAD_REQUEST, CSRF_FAILED, ProblemError
from app.platform.routing import PUBLIC, add_route

# The only parameters /auth/callback accepts, and their longest length (contract).
_CALLBACK_BOUNDS: Final = MappingProxyType({"code": 2048, "state": 512, "iss": 2048, "session_state": 512})


class SessionRead(BaseModel):
    """The Session schema of the contract: never a token nor the session value."""

    model_config = ConfigDict(extra="forbid")

    authenticated: bool
    csrf_token: str | None = Field(default=None, serialization_alias="csrfToken")
    user: dict[str, object] | None = None


def _sessions(request: Request) -> WebSessions:
    sessions: WebSessions = request.state.sessions
    return sessions


def _redirect(location: str) -> Response:
    return Response(status_code=302, headers={"Location": location})


async def start_login(request: Request) -> Response:
    """Start the sign-in at the provider.

    ``max_age`` asks the provider for an authentication younger than
    SESSION_IDLE_TTL: a provider session still open after the back session
    ended signs nobody in without a new authentication (ASVS V3.3.2).
    """
    s = _sessions(request)
    doc = await s.provider.metadata()
    state, verifier, nonce = random_token(32), random_token(32), random_token(16)
    await s.store.save_login(digest(state), LoginRequest(code_verifier=verifier, nonce=nonce), s.now() + LOGIN_TTL)
    query = urlencode(
        {
            "response_type": "code",
            "client_id": s.settings.client_id,
            "redirect_uri": s.settings.callback_url,
            "scope": "openid",
            "state": state,
            "nonce": nonce,
            "max_age": str(int(s.settings.idle_ttl.total_seconds())),
            "code_challenge": pkce_challenge(verifier),
            "code_challenge_method": "S256",
        }
    )
    separator = "&" if "?" in doc.authorization_endpoint else "?"
    response = _redirect(doc.authorization_endpoint + separator + query)
    set_cookie(response, LOGIN_COOKIE, state, LOGIN_TTL)
    return response


async def finish_login(request: Request) -> Response:
    """Check the answer of the provider, exchange the code, check both tokens and open the session."""
    s = _sessions(request)

    def fail(reason: str) -> ProblemError:
        security_event(s.log, LOGIN_FAILED, reason=reason)
        return ProblemError(BAD_REQUEST)

    params = dict(request.query_params.multi_items())
    if any(len(value) > _CALLBACK_BOUNDS[name] for name, value in params.items()):
        raise fail("parameter too long")
    if "iss" in params and params["iss"] != s.verifier.issuer:  # RFC 9207
        raise fail("issuer mismatch")
    state, code = params.get("state", ""), params.get("code", "")
    cookie = request.cookies.get(LOGIN_COOKIE)
    if not state or not code or not same_secret(cookie, state):
        raise fail("state not bound to this browser")
    pending = await s.store.take_login(digest(state))
    if pending is None:
        raise fail("unknown or expired state")
    tokens = await s.provider.token_request(
        {
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": s.settings.callback_url,
            "client_id": s.settings.client_id,
            "code_verifier": pending.code_verifier,
        }
    )
    if tokens is None:
        raise fail("code refused by the provider")
    try:
        access = await s.verifier.verify(tokens.access, s.settings.audience)
    except InvalidTokenError:
        raise fail("access token refused") from None
    try:
        id_token = await s.verifier.verify(tokens.id, s.settings.client_id)
    except InvalidTokenError:
        raise fail("id token refused") from None
    if not same_secret(id_token.nonce, pending.nonce) or id_token.identity.subject != access.identity.subject:
        raise fail("id token refused")
    # OpenID Connect Core § 3.1.2.1 and § 3.1.3.7: a provider that honours
    # max_age states auth_time; an older authentication is refused. A token
    # without auth_time is accepted: the freshness then rests on the provider.
    if id_token.auth_time is not None and s.now() - id_token.auth_time > s.settings.idle_ttl + timedelta(
        seconds=CLOCK_SKEW
    ):
        raise fail("authentication older than max_age")
    session_id = random_token(32)
    now = s.now()
    await s.store.create_session(
        Session(
            id_hash=digest(session_id),
            csrf_token=random_token(32),
            identity=replace(access.identity, via_session=True),
            refresh_token=tokens.refresh,
            access_expires=s.access_expiry(tokens, access.expires),
            expires=now + s.settings.ttl,
            last_seen=now,
        )
    )
    security_event(s.log, LOGIN_SUCCEEDED)
    response = _redirect(s.settings.web_app_url + "/")
    set_cookie(response, LOGIN_COOKIE, "", None)
    set_cookie(response, SESSION_COOKIE, session_id, s.settings.ttl)
    return response


async def logout(request: Request) -> Response:
    """Close the session of the cookie (CSRF token required) and revoke its refresh token."""
    s = _sessions(request)
    cookie = request.cookies.get(SESSION_COOKIE)
    if cookie:
        closed = await s.end(digest(cookie), request.headers.get("x-csrf-token"))
        if closed is False:
            security_event(s.log, ACCESS_DENIED, status=403, code=CSRF_FAILED, reason="csrf token missing or wrong")
            raise ProblemError(CSRF_FAILED)
        if closed:
            security_event(s.log, SESSION_REVOKED)
    response = Response(status_code=204)
    set_cookie(response, SESSION_COOKIE, "", None)
    return response


async def session_info(
    session: Annotated[Session | None, Depends(current_session)],
    accounts: Annotated[AccountDirectory, Depends(ACCOUNTS)],
) -> SessionRead:
    """Whether the page is signed in, with the CSRF token to send back on changes.

    The session comes first: its dependency is resolved before the one of the
    accounts, which borrows the connection of the request.
    """
    if session is None:
        return SessionRead(authenticated=False)
    user = await accounts.profile(session.identity)
    return SessionRead(authenticated=True, csrf_token=session.csrf_token, user=user)


def build_router() -> APIRouter:
    """The routes of the web session."""
    router = APIRouter()
    add_route(router, "GET", "/auth/login", start_login, access=PUBLIC, limit="login", status_code=302)
    add_route(
        router,
        "GET",
        "/auth/callback",
        finish_login,
        access=PUBLIC,
        limit="callback",
        query=tuple(_CALLBACK_BOUNDS),
        status_code=302,
    )
    add_route(router, "POST", "/auth/logout", logout, access=PUBLIC, limit="public", status_code=204)
    add_route(
        router,
        "GET",
        "/auth/session",
        session_info,
        access=PUBLIC,
        limit="public",
        response_model=SessionRead,
        exclude_none=True,
    )
    return router
