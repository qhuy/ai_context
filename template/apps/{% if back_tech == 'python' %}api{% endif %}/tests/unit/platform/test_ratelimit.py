"""Per-client rate limit with progressive slowdown (AUT-7)."""

from app.platform.ratelimit import RateLimiter, client_address
from tests.conftest import Clock


def test_rate_limit_slows_down_progressively() -> None:
    clock = Clock()
    limiter = RateLimiter(3, 60.0, clock.monotonic)
    assert [limiter.allow("a")[0] for _ in range(3)] == [True, True, True]
    allowed, wait = limiter.allow("a")
    assert not allowed and wait >= 2
    allowed, longer = limiter.allow("a")
    assert not allowed and longer > wait  # a client that insists waits longer
    assert limiter.allow("b")[0]  # another client keeps its budget
    clock.advance(seconds=600)
    assert limiter.allow("a")[0]  # refilled after the block


def test_the_slowdown_is_bounded() -> None:
    clock = Clock()
    limiter = RateLimiter(1, 60.0, clock.monotonic)
    limiter.allow("a")
    waits = [limiter.allow("a")[1] for _ in range(40)]
    assert max(waits) <= 300


def test_client_address() -> None:
    assert client_address("10.0.0.1", None) == "10.0.0.1"
    assert client_address("10.0.0.1", "203.0.113.7, 198.51.100.2") == "198.51.100.2"  # the value the proxy appended
    assert client_address("10.0.0.1", "not-an-address") == "10.0.0.1"
    assert client_address(None, None) == "unknown"
