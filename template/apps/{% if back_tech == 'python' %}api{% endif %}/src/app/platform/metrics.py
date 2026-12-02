"""HTTP traffic of the back in the Prometheus text format, on a separate address (OBS-1).

Labels carry the route pattern, never the raw path, a token or a personal value.
The registry belongs to one application: ``create_app`` builds it when metrics
are enabled, nothing is kept at module level.
"""

import resource
import sys
from collections import Counter
from pathlib import Path
from typing import Final

from starlette.types import Receive, Scope, Send

_METHODS: Final = frozenset({"GET", "HEAD", "POST", "PATCH", "DELETE", "OPTIONS", "PUT"})


def resident_memory_bytes() -> int:
    """Resident memory of this process (the idle memory reference, PRF-3)."""
    statm = Path("/proc/self/statm")
    if statm.exists():
        pages = int(statm.read_text().split()[1])
        return pages * resource.getpagesize()
    usage = resource.getrusage(resource.RUSAGE_SELF).ru_maxrss
    return usage if sys.platform == "darwin" else usage * 1024


class Registry:
    """Counters of answered requests."""

    def __init__(self) -> None:
        self._requests: Counter[tuple[str, str, int]] = Counter()

    def observe(self, method: str, route: str, status: int) -> None:
        """Count one answer; an unexpected method is folded into OTHER."""
        self._requests[(method if method in _METHODS else "OTHER", route, status)] += 1

    def render(self) -> bytes:
        """The text exposition format, version 0.0.4."""
        lines = [
            "# HELP http_requests_total HTTP requests answered by the API.",
            "# TYPE http_requests_total counter",
        ]
        for (method, route, status), count in sorted(
            self._requests.items(), key=lambda kv: (kv[0][1], kv[0][0], kv[0][2])
        ):
            lines.append(f'http_requests_total{{method="{method}",route="{route}",status="{status}"}} {count}')
        lines += [
            "# HELP process_resident_memory_bytes Resident memory of the process.",
            "# TYPE process_resident_memory_bytes gauge",
            f"process_resident_memory_bytes {resident_memory_bytes()}",
        ]
        return ("\n".join(lines) + "\n").encode()

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        """ASGI application of the metrics address: GET /metrics, 404 otherwise."""
        if scope["type"] == "lifespan":
            message = await receive()
            while message["type"] != "lifespan.shutdown":
                await send({"type": message["type"] + ".complete"})
                message = await receive()
            await send({"type": "lifespan.shutdown.complete"})
            return
        if scope["type"] != "http":
            return
        found = scope["path"] == "/metrics" and scope["method"] in ("GET", "HEAD")
        body = self.render() if found else b"not found\n"
        content_type = b"text/plain; version=0.0.4; charset=utf-8" if found else b"text/plain; charset=utf-8"
        headers = [
            (b"content-type", content_type),
            (b"content-length", str(len(body)).encode()),
            (b"cache-control", b"no-store"),
            (b"x-content-type-options", b"nosniff"),
        ]
        await send({"type": "http.response.start", "status": 200 if found else 404, "headers": headers})
        await send({"type": "http.response.body", "body": body if scope["method"] != "HEAD" else b""})
