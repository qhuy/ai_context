"""Architecture checks of the back, run by ``make lint`` (ARC-3, SEC-2, AUT-2, MOD-1, ASVS V3.2.2).

Static checks on the sources (abstract syntax trees) and on the application
built by ``create_app``; the boundaries between packages are ``lint-imports``.
"""

import ast
from collections.abc import Iterator
from pathlib import Path
from typing import Any

import pytest
import yaml

from app.auth.sessions import random_token
from app.platform.routing import PUBLIC, add_route, route_rule, served_routes
from tests.conftest import API_ROOT, settings_for

SOURCES = API_ROOT / "src" / "app"
MIGRATIONS = API_ROOT / "migrations"
CONTRACT = API_ROOT / "openapi.yaml"
_SQL_METHODS = frozenset(
    {
        "execute",
        "executemany",
        "fetch",
        "fetchrow",
        "fetchval",
        "prepare",
        "cursor",
        "copy_from_query",
        "exec_driver_sql",
    }
)
_MUTABLE_NODES = (ast.List, ast.Dict, ast.Set, ast.ListComp, ast.DictComp, ast.SetComp, ast.GeneratorExp)
_MUTABLE_CALLS = frozenset({"list", "dict", "set", "bytearray", "defaultdict", "Counter", "deque", "OrderedDict"})
# What a module may build at import: immutable values and the immutable objects of the back.
_ALLOWED_CALLS = frozenset(
    {
        "frozenset",
        "MappingProxyType",
        "compile",
        "ContextVar",
        "Port",
        "requires",
        "Path",
        "resolve",
        "TypeVar",
        "tuple",
        "timedelta",
        "_Public",
    }
)
# Immutable wrappers: the literal they are given is copied, never shared.
_WRAPPERS = frozenset({"frozenset", "MappingProxyType", "tuple"})


def python_files(*roots: Path) -> Iterator[Path]:
    for root in roots:
        yield from sorted(p for p in root.rglob("*.py") if "__pycache__" not in p.parts)


def _callee(call: ast.Call) -> str:
    func = call.func
    while isinstance(func, ast.Subscript):
        func = func.value
    if isinstance(func, ast.Attribute):
        return func.attr
    return func.id if isinstance(func, ast.Name) else ""


def _value_issues(node: ast.AST, where: str, wrapped: bool = False) -> Iterator[str]:
    """What makes a value built at import mutable: a container that is not wrapped, a call to a builder of state."""
    if isinstance(node, ast.Call):
        name = _callee(node)
        if name in _MUTABLE_CALLS or (where == "module" and name not in _ALLOWED_CALLS):
            yield f"builds {name}() at import"
        for argument in [*node.args, *(k.value for k in node.keywords)]:
            yield from _value_issues(argument, where, wrapped=name in _WRAPPERS)
        return
    if isinstance(node, _MUTABLE_NODES) and not wrapped:
        yield "holds a mutable container"
    for child in ast.iter_child_nodes(node):
        yield from _value_issues(child, where)


def _mutable_state(path: Path) -> list[str]:
    tree = ast.parse(path.read_text(), filename=str(path))
    found = [f"{path.name}:{n.lineno}: global statement" for n in ast.walk(tree) if isinstance(n, ast.Global)]
    bodies: list[tuple[str, list[ast.stmt]]] = [("module", tree.body)]
    bodies += [(f"class {n.name}", n.body) for n in ast.walk(tree) if isinstance(n, ast.ClassDef)]
    for where, body in bodies:
        for stmt in body:
            if isinstance(stmt, ast.Assign | ast.AnnAssign | ast.AugAssign):
                targets = stmt.targets if isinstance(stmt, ast.Assign) else [stmt.target]
                value = stmt.value
                if value is None:
                    continue
                if where == "module" and any(not isinstance(t, ast.Name) for t in targets):
                    found.append(f"{path.name}:{stmt.lineno}: {where} sets an attribute or an item at import")
                if isinstance(stmt, ast.AugAssign):
                    found.append(f"{path.name}:{stmt.lineno}: {where} changes a value at import")
                found += [f"{path.name}:{stmt.lineno}: {where} {issue}" for issue in _value_issues(value, where)]
                is_final = isinstance(stmt, ast.AnnAssign) and "Final" in ast.unparse(stmt.annotation)
                if (
                    where == "module"
                    and not is_final
                    and not all(isinstance(t, ast.Name) and t.id.startswith("__") for t in targets)
                ):
                    found.append(f"{path.name}:{stmt.lineno}: module-level name without Final")
    return found


def test_no_mutable_global_state() -> None:
    """ARC-3: no global variable changes after import (dependencies are born in create_app)."""
    found = [issue for path in python_files(SOURCES) for issue in _mutable_state(path)]
    assert not found, "mutable global state:\n" + "\n".join(found)


def _constants(tree: ast.Module) -> dict[str, ast.expr]:
    found: dict[str, ast.expr] = {}
    for stmt in tree.body:
        if isinstance(stmt, ast.AnnAssign) and isinstance(stmt.target, ast.Name) and stmt.value is not None:
            found[stmt.target.id] = stmt.value
        elif isinstance(stmt, ast.Assign) and len(stmt.targets) == 1 and isinstance(stmt.targets[0], ast.Name):
            found[stmt.targets[0].id] = stmt.value
    return found


def _constant_sql(node: ast.expr) -> bool:
    return isinstance(node, ast.Constant) and isinstance(node.value, str)


def _loop_sources(tree: ast.Module) -> dict[str, str]:
    """Loop variables bound to a module constant: ``for statement in _UP``."""
    loops: dict[str, str] = {}
    for node in ast.walk(tree):
        if isinstance(node, ast.For) and isinstance(node.target, ast.Name) and isinstance(node.iter, ast.Name):
            loops[node.target.id] = node.iter.id
    return loops


def _sql_issues(path: Path) -> list[str]:
    tree = ast.parse(path.read_text(), filename=str(path))
    constants, loops = _constants(tree), _loop_sources(tree)

    def constant(node: ast.expr) -> bool:
        if _constant_sql(node):
            return True
        if isinstance(node, ast.Name) and node.id in constants:
            value = constants[node.id]
            return _constant_sql(value) or (isinstance(value, ast.Tuple) and all(_constant_sql(e) for e in value.elts))
        if isinstance(node, ast.Name) and node.id in loops:
            return constant(ast.Name(id=loops[node.id]))
        return False

    issues = []
    for node in ast.walk(tree):
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Attribute) and node.func.attr in _SQL_METHODS:
            query = (
                node.args[0] if node.args else next((k.value for k in node.keywords if k.arg in ("query", "sql")), None)
            )
            if query is None or not constant(query):
                issues.append(f"{path.relative_to(API_ROOT)}:{node.lineno}: {ast.unparse(node)[:100]}")
    return issues


def test_no_sql_built_by_concatenation() -> None:
    """SEC-2: every SQL text is a constant of the module; values always travel as parameters."""
    issues = [i for path in python_files(SOURCES, MIGRATIONS) for i in _sql_issues(path)]
    assert not issues, "SQL that is not a constant of its module:\n" + "\n".join(issues)


def test_random_values_come_only_from_the_cryptographic_generator() -> None:
    """ASVS V3.2.2, V3.2.4, V6.3.1: every secret value (session, CSRF, state, PKCE, nonce) comes from ``secrets``."""
    for path in python_files(SOURCES):
        tree = ast.parse(path.read_text())
        for node in ast.walk(tree):
            names = []
            if isinstance(node, ast.Import):
                names = [a.name for a in node.names]
            elif isinstance(node, ast.ImportFrom):
                names = [node.module or ""]
            assert not any(n.split(".")[0] == "random" for n in names), f"{path.name}: the random module"
    sessions = ast.parse((SOURCES / "auth" / "sessions.py").read_text())
    function = next(n for n in ast.walk(sessions) if isinstance(n, ast.FunctionDef) and n.name == "random_token")
    returns = [n for n in ast.walk(function) if isinstance(n, ast.Return)]
    assert len(returns) == 1 and ast.unparse(returns[0].value or ast.Constant(None)) == "secrets.token_urlsafe(size)", (
        "random_token must return secrets.token_urlsafe(size)"
    )
    values = {random_token(32) for _ in range(500)}
    assert len(values) == 500 and all(len(v) >= 43 for v in values)  # 256 bits each
    assert all(len(random_token(16)) >= 22 for _ in range(10))  # 128 bits at least
    # Every caller asks for 128 bits at least, written as a literal (V3.2.2).
    calls = [
        (path.name, node)
        for path in python_files(SOURCES)
        for node in ast.walk(ast.parse(path.read_text()))
        if isinstance(node, ast.Call) and _callee(node).rsplit(".", 1)[-1] == "random_token"
    ]
    assert calls, "no caller of random_token found"
    for name, call in calls:
        size = call.args[0] if len(call.args) == 1 and not call.keywords else None
        assert isinstance(size, ast.Constant) and isinstance(size.value, int) and size.value >= 16, (
            f"{name}:{call.lineno}: random_token takes a literal of 16 bytes at least"
        )


# ── Routes and rights of the contract (AUT-2, ARC-3, MOD-1) ───────────────────


def contract_access(contract: dict[str, Any]) -> dict[tuple[str, str], str | None]:
    """The role each operation of the contract requires (None: public), read from its ``security``."""

    def role(requirements: Any, where: str) -> str | None:
        if requirements == []:
            return None
        roles: set[str] = {
            r for requirement in requirements or [] for scopes in requirement.values() for r in scopes or []
        }
        if len(roles) != 1:
            msg = f"{where}: one role expected in the security requirement, found {sorted(roles)}"
            raise ValueError(msg)
        return roles.pop()

    default = contract.get("security")
    access: dict[tuple[str, str], str | None] = {}
    for path, item in (contract.get("paths") or {}).items():
        for method, operation in item.items():
            if method in ("get", "put", "post", "delete", "options", "head", "patch", "trace"):
                where = f"{method.upper()} {path}"
                access[(method.upper(), path)] = role(operation.get("security", default), where)
    return access


@pytest.mark.parametrize(
    ("text", "expected"),
    [
        ("security: [{bearerAuth: [user]}]\npaths: {/a: {get: {}}}", "user"),
        (
            "security:\n  - bearerAuth:\n      - admin\n  - sessionCookie:\n      - admin\npaths:\n  /a:\n    get: {}",
            "admin",
        ),
        ("security: [{bearerAuth: [user]}]\npaths: {/a: {get: {security: []}}}", None),
        ("paths:\n  /a:\n    get:\n      security:\n        - bearerAuth: [editor]", "editor"),
    ],
)
def test_contract_access_reads_each_operation(text: str, expected: str | None) -> None:
    """The reader of rights accepts every YAML form of a security requirement."""
    assert contract_access(yaml.safe_load(text)) == {("GET", "/a"): expected}


def test_single_entry_point_wires_the_contract() -> None:
    """create_app is the only composition point; every route and right is the contract's, every port is wired."""
    import logging  # noqa: PLC0415

    from app.main import create_app  # noqa: PLC0415 — built here: a port not wired fails this test, not the import

    app = create_app(settings_for(), logging.getLogger("api.test"))
    served = {(m, p): r for m, p, r in served_routes(app)}
    contract = contract_access(yaml.safe_load(CONTRACT.read_text()))
    assert set(served) == set(contract), (
        f"served routes differ from the contract: served only {sorted(set(served) - set(contract))}, "
        f"in the contract only {sorted(set(contract) - set(served))}"
    )
    differ = sorted(
        f"{m} {p}: served {served[(m, p)]!r}, contract {contract[(m, p)]!r}"
        for m, p in served
        if served[(m, p)] != contract[(m, p)]
    )
    assert not differ, "access rule differs from the contract:\n" + "\n".join(differ)
    for path in python_files(SOURCES):
        text = path.read_text()
        if path.name != "main.py":
            assert "FastAPI(" not in text and "include_router" not in text, f"{path.name}: composition outside main.py"
            assert "dependency_overrides[" not in text, f"{path.name}: a port wired outside create_app"


def test_routes_are_registered_with_an_access_rule() -> None:
    """A route without a rule cannot be registered, and a route with two cannot be served."""
    from fastapi import APIRouter, Depends  # noqa: PLC0415
    from fastapi.routing import APIRoute  # noqa: PLC0415

    async def endpoint() -> None:
        return None

    router = APIRouter()
    with pytest.raises(TypeError, match="not an access rule"):
        add_route(router, "GET", "/x", endpoint, access=object())  # type: ignore[arg-type]  # the mistake under test
    add_route(router, "GET", "/x", endpoint, access=PUBLIC)
    route = router.routes[0]
    assert isinstance(route, APIRoute)
    assert route_rule(route) is None
    route.dependencies.append(Depends(PUBLIC))
    with pytest.raises(RuntimeError, match="exactly one is required"):
        route_rule(route)
