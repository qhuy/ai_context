"""Routes of the contract: an explicit access rule on each one, deny by default (AUT-2, ARC-3).

``add_route`` is the only way a route is registered. Its access rule is either
``PUBLIC`` or the rule of ``app.auth`` that requires a role; a route without
one is refused when the application is built (``verify_routes``), so it can
never be public by omission. The rule runs first, then the declared query
parameters (any other one, or a repeated one, is ``400``), then the route.
The served routes are written to ``ROUTES_FILE`` for the conformance suite.
"""

import json
from abc import ABC, abstractmethod
from collections.abc import Callable, Sequence
from pathlib import Path
from typing import Any, Final

from fastapi import APIRouter, Depends, FastAPI
from fastapi.dependencies.models import Dependant
from fastapi.responses import JSONResponse
from fastapi.routing import APIRoute, iter_route_contexts
from pydantic import BaseModel
from starlette.requests import Request
from starlette.responses import Response

from app.platform.errors import BAD_REQUEST, RATE_LIMITED, MalformedRequestError, ProblemError
from app.platform.pagination import PageRequest, parse_page
from app.platform.ratelimit import client_address


class AccessRule(ABC):
    """The access rule of a route: ``PUBLIC``, or a rule of ``app.auth`` that requires ``role``."""

    role: str | None = None

    @abstractmethod
    async def __call__(self, request: Request) -> object:
        """Enforce the rule on ``request`` (raise to refuse); the value is what the route may read."""


class _Public(AccessRule):
    async def __call__(self, request: Request) -> None:
        """Anyone may call a public route."""


PUBLIC: Final[AccessRule] = _Public()


class Port[T]:
    """A dependency declared by its consumer and provided by ``create_app`` (``dependency_overrides``).

    A domain never imports another one (ARC-2): it declares what it needs as a
    ``Protocol`` and a port; the single composition point wires the provider.
    """

    __slots__ = ("name",)

    def __init__(self, name: str) -> None:
        self.name = name

    def __call__(self) -> T:
        msg = f"port {self.name} is not wired in create_app"
        raise RuntimeError(msg)


def access_role(rule: object) -> str | None:
    """The role an access rule requires (None: public); anything else is refused."""
    if not isinstance(rule, AccessRule):
        msg = f"{rule!r} is not an access rule (PUBLIC or a rule of app.auth)"
        raise TypeError(msg)
    if rule is not PUBLIC and not rule.role:
        msg = "a protected route requires a role name"
        raise TypeError(msg)
    return rule.role


def _declared_query(allowed: Sequence[str]) -> Callable[[Request], None]:
    names = frozenset(allowed)

    def check(request: Request) -> None:
        seen: set[str] = set()
        for name, _ in request.query_params.multi_items():
            if name not in names or name in seen:
                raise MalformedRequestError(BAD_REQUEST)
            seen.add(name)

    return check


def _rate_limit(name: str) -> Callable[[Request], None]:
    def limit(request: Request) -> None:
        state = request.state
        peer = request.client.host if request.client else None
        header = state.client_ip_header
        allowed, wait = state.limiters[name].allow(
            client_address(peer, request.headers.get(header) if header else None)
        )
        if not allowed:
            raise ProblemError(RATE_LIMITED, headers=(("Retry-After", str(wait)),))

    return limit


def add_route(
    router: APIRouter,
    method: str,
    path: str,
    endpoint: Callable[..., Any],
    *,
    access: AccessRule,
    query: Sequence[str] = (),
    limit: str | None = None,
    status_code: int = 200,
    response_model: type[BaseModel] | None = None,
    exclude_none: bool = False,
) -> None:
    """Register one operation of the contract with its access rule (mandatory)."""
    access_role(access)
    dependencies = [Depends(access)]
    if limit is not None:
        dependencies.insert(0, Depends(_rate_limit(limit)))
    dependencies.append(Depends(_declared_query(query)))
    router.add_api_route(
        path,
        endpoint,
        methods=[method],
        dependencies=dependencies,
        status_code=status_code,
        response_model=response_model,
        response_model_exclude_none=exclude_none,
        response_class=JSONResponse if response_model is not None else Response,
    )


def page_request(request: Request) -> PageRequest:
    """The validated page of a list route (``Depends``)."""
    return parse_page(request.query_params.multi_items())


def route_rule(route: APIRoute) -> str | None:
    """The role required by ``route`` (None: public); a route without exactly one rule is refused."""
    rules = [d.dependency for d in route.dependencies if isinstance(d.dependency, AccessRule)]
    if len(rules) != 1:
        msg = f"route {sorted(route.methods or ())} {route.path} has {len(rules)} access rules, exactly one is required"
        raise RuntimeError(msg)
    return access_role(rules[0])


def operations(app: FastAPI) -> list[APIRoute]:
    """The routes of ``app``, routers included; anything but an operation is refused."""
    found = []
    for context in iter_route_contexts(app.router.routes):
        route = context.original_route
        if not isinstance(route, APIRoute):
            msg = f"route {route!r} is not an operation of the contract"
            raise RuntimeError(msg)
        found.append(route)
    return found


def served_routes(app: FastAPI) -> list[tuple[str, str, str | None]]:
    """Every served operation: method, path in the syntax of the contract, required role."""
    served = []
    for route in operations(app):
        rule = route_rule(route)
        served += [(method, route.path, rule) for method in sorted(route.methods or ())]
    return sorted(served)


def _ports(dependant: Dependant) -> set[Port[Any]]:
    found = {dependant.call} if isinstance(dependant.call, Port) else set()
    for inner in dependant.dependencies:
        found |= _ports(inner)
    return found


def verify_routes(app: FastAPI) -> None:
    """Refuse an application with a route without access rule, a route registered twice, or a port not wired."""
    served = served_routes(app)
    keys = [(method, path) for method, path, _ in served]
    if len(set(keys)) != len(keys):
        msg = "a route is registered twice"
        raise RuntimeError(msg)
    for route in operations(app):
        for port in _ports(route.dependant):
            if port not in app.dependency_overrides:
                msg = f"port {port.name} used by {route.path} is not wired in create_app"
                raise RuntimeError(msg)


def write_inventory(app: FastAPI, file: str) -> None:
    """One JSON line per served route ({"method":"GET","path":"/v1/notes/{id}"})."""
    lines = [json.dumps({"method": m, "path": p}, separators=(",", ":")) for m, p, _ in served_routes(app)]
    Path(file).write_text("".join(line + "\n" for line in lines), encoding="utf-8")
