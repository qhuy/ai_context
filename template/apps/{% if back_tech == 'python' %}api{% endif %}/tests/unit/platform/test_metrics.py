"""Metrics on their own address, by route pattern, switchable off (OBS-1)."""

import httpx

from app.platform.metrics import Registry, resident_memory_bytes
from tests.conftest import running, settings_for


async def test_metrics_count_by_route_and_never_by_raw_path() -> None:
    async with running(settings_for(), metrics=True) as api:
        await api.client.get("/healthz")
        await api.client.get("/v1/me", headers={"Authorization": "Bearer secret-token-value"})
        await api.client.get("/secret-path-of-a-user")
        assert api.metrics is not None
        async with httpx.AsyncClient(
            transport=httpx.ASGITransport(app=api.metrics), base_url="http://m.test"
        ) as metrics:
            page = await metrics.get("/metrics")
            other = await metrics.get("/other")
    text = page.text
    assert page.status_code == 200 and page.headers["content-type"].startswith("text/plain; version=0.0.4")
    assert 'http_requests_total{method="GET",route="/healthz",status="200"} 1' in text
    assert 'route="/v1/me",status="401"' in text
    assert 'route="unmatched",status="404"' in text
    assert "secret-path" not in text and "secret-token-value" not in text and "Bearer" not in text
    assert "process_resident_memory_bytes " in text
    assert other.status_code == 404


async def test_metrics_can_be_switched_off() -> None:
    async with running(settings_for(METRICS_ENABLED="false")) as api:
        assert api.metrics is None
        assert (await api.client.get("/metrics")).status_code == 404


def test_registry_folds_unexpected_methods() -> None:
    registry = Registry()
    registry.observe("BREW", "unmatched", 405)
    assert 'method="OTHER"' in registry.render().decode()
    assert resident_memory_bytes() > 0
