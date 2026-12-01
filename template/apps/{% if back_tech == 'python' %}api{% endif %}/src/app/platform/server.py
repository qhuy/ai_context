"""The HTTP servers of the back (uvicorn): timeouts, bounded headers, stop on signal.

The API and, when enabled, the metrics run in one event loop, on sockets bound
before anything starts (a port already taken stops the start at once). SIGTERM
or SIGINT stops both: no new connection, the requests in flight are waited for
at most SHUTDOWN_GRACE, then the process exits with code 0 (PRF-1, PRF-5).
"""

import asyncio
import contextlib
import logging
import signal
import socket
from collections.abc import Iterator, Sequence
from dataclasses import dataclass
from typing import override

import uvicorn
from starlette.types import ASGIApp


@dataclass(frozen=True, slots=True)
class Listener:
    """One ASGI application on one bound socket."""

    app: ASGIApp
    sock: socket.socket
    lifespan: bool


def bind(host: str, port: int) -> socket.socket:
    """A listening TCP socket on ``host:port``."""
    family = socket.AF_INET6 if ":" in host else socket.AF_INET
    sock = socket.socket(family, socket.SOCK_STREAM)
    sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    try:
        sock.bind((host, port))
    except OSError:
        sock.close()
        raise
    return sock


class _Server(uvicorn.Server):
    """uvicorn without its own signal handling: ``serve`` stops every server, and nothing re-raises the signal."""

    @override
    @contextlib.contextmanager
    def capture_signals(self) -> Iterator[None]:
        yield


async def serve(listeners: Sequence[Listener], grace_s: float, log: logging.Logger, on_ready: str) -> None:
    """Serve every listener until SIGTERM or SIGINT, then stop gracefully."""
    servers = [
        _Server(
            uvicorn.Config(
                listener.app,
                lifespan="on" if listener.lifespan else "off",
                log_config=None,
                access_log=False,
                server_header=False,
                proxy_headers=False,
                http="h11",
                loop="asyncio",
                ws="none",
                timeout_keep_alive=5,
                timeout_graceful_shutdown=max(1, round(grace_s)),
                h11_max_incomplete_event_size=32 * 1024,
            )
        )
        for listener in listeners
    ]
    loop = asyncio.get_running_loop()

    def stop() -> None:
        for server in servers:
            server.should_exit = True

    for sig in (signal.SIGTERM, signal.SIGINT):
        loop.add_signal_handler(sig, stop)

    async def announce() -> None:
        while not all(s.started for s in servers):
            if any(s.should_exit for s in servers):
                return
            await asyncio.sleep(0.005)
        log.info(on_ready)

    try:
        async with asyncio.TaskGroup() as group:
            group.create_task(announce())
            for server, listener in zip(servers, listeners, strict=True):
                group.create_task(_run(server, listener.sock, stop))
    finally:
        for sig in (signal.SIGTERM, signal.SIGINT):
            loop.remove_signal_handler(sig)
    if not all(s.started for s in servers):
        msg = "start-up failed (see the event above)"
        raise RuntimeError(msg)


async def _run(server: _Server, sock: socket.socket, stop_all: object) -> None:
    try:
        await server.serve(sockets=[sock])
    finally:
        if callable(stop_all):
            stop_all()  # the first server to stop stops the other
