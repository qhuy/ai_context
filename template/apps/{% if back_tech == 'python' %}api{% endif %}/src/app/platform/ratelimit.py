"""Per-client rate limit of the sensitive endpoints (AUT-7, stack-auth.md).

A token bucket of ``burst`` calls refilled over ``window``. A client that keeps
calling once refused is blocked progressively longer (the refill time plus 2, 4,
8... seconds, at most five minutes): the slowdown asked by stack-auth.md. The
state is per instance and only protective: losing it on a restart never breaks a
request.
"""

import ipaddress
import math
import time
from collections.abc import Callable
from dataclasses import dataclass
from typing import Final

_MAX_CLIENTS: Final = 10_000
_MAX_BLOCK: Final = 300.0


@dataclass(slots=True)
class _Bucket:
    tokens: float
    last: float
    blocked_until: float = 0.0
    strikes: int = 0


class RateLimiter:
    """Bounds the calls of each client."""

    def __init__(self, burst: int, window_s: float, clock: Callable[[], float] = time.monotonic) -> None:
        self.burst = float(burst)
        self.per_second = burst / window_s
        self._clock = clock
        self._clients: dict[str, _Bucket] = {}

    def allow(self, client: str) -> tuple[bool, int]:
        """Take one call of ``client``; when refused, also the seconds to wait."""
        now = self._clock()
        bucket = self._clients.get(client)
        if bucket is None:
            if len(self._clients) >= _MAX_CLIENTS:
                self._prune(now)
            bucket = _Bucket(tokens=self.burst, last=now)
            self._clients[client] = bucket
        bucket.tokens = min(self.burst, bucket.tokens + (now - bucket.last) * self.per_second)
        bucket.last = now
        if now < bucket.blocked_until or bucket.tokens < 1:
            bucket.strikes += 1
            refill = max(0.0, 1 - bucket.tokens) / self.per_second
            block = min(refill + 2.0 ** min(bucket.strikes, 16), _MAX_BLOCK)
            bucket.blocked_until = now + block
            return False, max(1, math.ceil(block))
        bucket.strikes = 0
        bucket.tokens -= 1
        return True, 0

    def _prune(self, now: float) -> None:
        """Forget the clients whose bucket is full again; start over under a flood of addresses."""
        for key, b in list(self._clients.items()):
            if now >= b.blocked_until and b.tokens + (now - b.last) * self.per_second >= self.burst:
                del self._clients[key]
        if len(self._clients) >= _MAX_CLIENTS:
            self._clients.clear()


def client_address(peer: str | None, header_value: str | None) -> str:
    """The client of a request: the last value of the trusted proxy header when well formed, else the peer."""
    if header_value:
        candidate = header_value.split(",")[-1].strip()
        try:
            return str(ipaddress.ip_address(candidate))
        except ValueError:
            pass
    return peer or "unknown"
