"""Verification of the JWTs of the issuer with PyJWT (AUT-1, stack-auth.md).

Signature by a published key (asymmetric algorithms of the allow list only,
``none``, ``HS*`` and anything else refused before any key is looked up),
issuer and audience compared exactly, expiry, not-before, issued-at, and the
claims ``iss``, ``aud``, ``sub``, ``exp``, ``iat`` required. The same checks in
every environment: nothing can switch them off.
"""

from dataclasses import dataclass
from datetime import UTC, datetime
from typing import Final

import jwt

from app.auth.identity import Identity
from app.auth.keys import KeySet, NoUsableKeyError
from app.platform.errors import UnavailableError

ALLOWED_ALGORITHMS: Final = ("ES256", "RS256", "EdDSA")
CLOCK_SKEW: Final = 30  # seconds tolerated on exp, nbf and iat
_MAX_TOKEN: Final = 16 * 1024


class InvalidTokenError(Exception):
    """The token is refused (the reason stays in the server log)."""


@dataclass(frozen=True, slots=True)
class Verified:
    """The checked claims of a token."""

    identity: Identity
    nonce: str | None
    expires: datetime
    auth_time: datetime | None


class Verifier:
    """Checks the tokens of ``issuer`` against the keys of ``keys``."""

    def __init__(self, issuer: str, keys: KeySet) -> None:
        self.issuer = issuer
        self._keys = keys

    async def verify(self, raw: str, audience: str) -> Verified:
        """The claims of ``raw`` for ``audience``; ``InvalidTokenError`` otherwise."""
        if not raw or len(raw) > _MAX_TOKEN:
            msg = "token missing or too long"
            raise InvalidTokenError(msg)
        try:
            header = jwt.get_unverified_header(raw)
        except jwt.PyJWTError as err:
            msg = "malformed token"
            raise InvalidTokenError(msg) from err
        alg, kid = header.get("alg"), header.get("kid")
        if alg not in ALLOWED_ALGORITHMS:
            msg = "algorithm outside the allow list"
            raise InvalidTokenError(msg)
        if not isinstance(kid, str) or not kid:
            msg = "token without kid"
            raise InvalidTokenError(msg)
        try:
            key = await self._keys.key(kid, alg)
            claims = jwt.decode(
                raw,
                key,
                algorithms=[alg],
                audience=audience,
                issuer=self.issuer,
                leeway=CLOCK_SKEW,
                options={"require": ["iss", "aud", "sub", "exp", "iat"], "strict_aud": False},
            )
        except (NoUsableKeyError, UnavailableError, jwt.PyJWTError) as err:
            raise InvalidTokenError(type(err).__name__) from err
        subject, issued, expiry = claims.get("sub"), claims.get("iat"), claims.get("exp")
        if (
            not isinstance(subject, str)
            or not subject
            or not isinstance(issued, int | float)
            or not isinstance(expiry, int | float)
        ):
            msg = "sub, iat or exp missing or not a number"
            raise InvalidTokenError(msg)
        roles = claims.get("roles")
        names = tuple(r for r in roles if isinstance(r, str) and r) if isinstance(roles, list) else ()
        nonce = claims.get("nonce")
        auth_time = claims.get("auth_time")
        try:  # a date out of range refuses the token, never fails the request
            expires = datetime.fromtimestamp(expiry, UTC)
            authenticated = datetime.fromtimestamp(auth_time, UTC) if isinstance(auth_time, int | float) else None
        except (OverflowError, ValueError, OSError, TypeError) as err:
            msg = "date out of range"
            raise InvalidTokenError(msg) from err
        return Verified(
            identity=Identity(issuer=self.issuer, subject=subject, roles=names),
            nonce=nonce if isinstance(nonce, str) else None,
            expires=expires,
            auth_time=authenticated,
        )
