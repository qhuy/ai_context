"""Authentication of the back (stack-auth.md): access tokens of the OpenID Connect
provider checked at every request, deny by default with roles read from the
token, and the web session carried by an HttpOnly cookie with CSRF protection.
It depends on no domain.
"""

import logging
from dataclasses import dataclass, field
from typing import Final

# Security log events (stack-auth.md): written by the request that causes them,
# with its request id, never with a token or a personal value.
LOGIN_SUCCEEDED: Final = "auth.login.succeeded"
LOGIN_FAILED: Final = "auth.login.failed"
TOKEN_REFRESHED: Final = "auth.token.refreshed"  # noqa: S105 — an event name, not a credential
SESSION_REVOKED: Final = "auth.session.revoked"
ACCESS_DENIED: Final = "auth.access.denied"


@dataclass(frozen=True, slots=True)
class Identity:
    """The authenticated caller: issuer and subject identify the user; roles come from the ``roles`` claim only."""

    issuer: str
    subject: str
    roles: tuple[str, ...] = field(default=())
    via_session: bool = False

    def has_role(self, role: str) -> bool:
        """Whether the caller holds ``role``."""
        return role in self.roles


def security_event(log: logging.Logger, name: str, **fields: object) -> None:
    """Write a security event of the current request."""
    log.info("security", extra={"event": name, **fields})
