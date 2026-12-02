"""Errors shared by every domain (tech-python.md: one root, ``DomainError``).

Services raise them; ``app.platform.problems`` translates them into HTTP answers,
in one place. This module knows nothing of HTTP nor of the database driver.
"""

from collections.abc import Sequence
from dataclasses import dataclass
from typing import Final

# Error codes of the contract (components.schemas.ErrorCode).
BAD_REQUEST: Final = "bad_request"
INVALID_CURSOR: Final = "invalid_cursor"
UNAUTHENTICATED: Final = "unauthenticated"
FORBIDDEN: Final = "forbidden"
CSRF_FAILED: Final = "csrf_failed"
NOT_FOUND: Final = "not_found"
METHOD_NOT_ALLOWED: Final = "method_not_allowed"
PAYLOAD_TOO_LARGE: Final = "payload_too_large"
UNSUPPORTED_MEDIA_TYPE: Final = "unsupported_media_type"
VALIDATION_FAILED: Final = "validation_failed"
RATE_LIMITED: Final = "rate_limited"
INTERNAL_ERROR: Final = "internal_error"
UNAVAILABLE: Final = "unavailable"


@dataclass(frozen=True, slots=True)
class FieldError:
    """One invalid input field (``errors`` of a ``validation_failed`` problem)."""

    field: str
    message: str


class DomainError(Exception):
    """Root of the errors the back answers on purpose."""


class NotFoundError(DomainError):
    """The resource does not exist, or belongs to another user."""


class InvalidInputError(DomainError):
    """The input breaks a rule: ``422 validation_failed`` with the fields."""

    def __init__(self, fields: Sequence[FieldError]) -> None:
        super().__init__("invalid input: " + "; ".join(f"{f.field}: {f.message}" for f in fields))
        self.fields: tuple[FieldError, ...] = tuple(fields)


class MalformedRequestError(DomainError):
    """The request cannot be read at all; ``code`` is an ErrorCode of the contract."""

    def __init__(self, code: str) -> None:
        super().__init__("malformed request: " + code)
        self.code = code


class UnavailableError(DomainError):
    """A dependency (database, identity provider) cannot be reached."""


class ProblemError(DomainError):
    """A refusal decided at the boundary (authentication, rights, rate limit).

    ``headers`` are added to the answer (``Retry-After``, ``Allow``).
    """

    def __init__(self, code: str, headers: tuple[tuple[str, str], ...] = ()) -> None:
        super().__init__(code)
        self.code = code
        self.headers = headers
