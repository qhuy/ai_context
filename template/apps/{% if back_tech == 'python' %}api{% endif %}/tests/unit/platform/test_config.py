"""Configuration read once and validated at start-up (contenu minimal § 7, SEC-5)."""

from datetime import timedelta

import pytest

from app.platform.config import ConfigurationError, load_migration_settings, load_settings, parse_duration

BASE = {
    "DATABASE_URL": "postgres://app:s3cret-pw@db.example:5432/app?sslmode=require",
    "OIDC_ISSUER": "https://idp.example/realms/app",
    "OIDC_AUDIENCE": "app-api",
    "OIDC_CLIENT_ID": "app",
}


def test_reads_and_validates_the_settings() -> None:
    settings = load_settings(
        {
            **BASE,
            "PORT": "8081",
            "CORS_ALLOWED_ORIGINS": " http://a.test , https://b.test:8443 ",
            "SESSION_TTL": "1h30m",
            "SESSION_IDLE_TTL": "15m",
            "LOG_LEVEL": "WARN",
            "PUBLIC_BASE_URL": "https://api.test/",
            "METRICS_ENABLED": "true",
            "OIDC_JWKS_URL": "",
            "lowercase": "ignored",
        }
    )
    assert settings.port == 8081
    assert settings.cors_allowed_origins == ("http://a.test", "https://b.test:8443")
    assert settings.session_ttl == timedelta(hours=1, minutes=30)
    assert settings.session_idle_ttl == timedelta(minutes=15)
    assert settings.log_level == "warn"
    assert settings.public_base_url == "https://api.test"
    assert settings.metrics_enabled is True
    assert settings.oidc_jwks_url is None  # an empty value means unset
    assert settings.listen_host == "127.0.0.1"
    assert settings.shutdown_grace == timedelta(seconds=8)
    assert "s3cret-pw" not in repr(settings)


@pytest.mark.parametrize(
    "origin", ["*", "http://a.test/path", "http://a.test?x=1", "ftp://a.test", "http://user@a.test", "a.test"]
)
def test_refuses_what_is_not_an_origin(origin: str) -> None:
    with pytest.raises(ConfigurationError, match="CORS_ALLOWED_ORIGINS"):
        load_settings({**BASE, "CORS_ALLOWED_ORIGINS": f"http://ok.test,{origin}"})


def test_reports_every_problem_at_once() -> None:
    with pytest.raises(ConfigurationError) as error:
        load_settings({"PORT": "0", "LISTEN_HOST": "localhost", "METRICS_ADDR": "9090", "LOG_LEVEL": "loud"})
    message = str(error.value)
    for expected in (
        "DATABASE_URL is required",
        "OIDC_ISSUER is required",
        "OIDC_AUDIENCE is required",
        "PORT",
        "LISTEN_HOST",
        "METRICS_ADDR",
        "LOG_LEVEL",
    ):
        assert expected in message


@pytest.mark.parametrize(
    "url",
    [
        "mysql://app:s3cret-pw@db/app",
        "postgres://app:s3cret-pw@/app",
        "postgres://app:s3cret-pw@db:99999/app",
        "postgres://app:s3cret-pw@db/app?pool_max_conns=4",
        "postgres://app:s3cret-pw@db/app?sslmode=sometimes",
        "postgres://app:s3cret-pw@db/app?connect_timeout=soon",
    ],
)
def test_a_database_url_that_cannot_be_used_is_reported_without_its_password(url: str) -> None:
    with pytest.raises(ConfigurationError, match="DATABASE_URL") as error:
        load_settings({**BASE, "DATABASE_URL": url})
    assert "s3cret-pw" not in str(error.value)


@pytest.mark.parametrize(
    ("values", "expected"),
    [
        ({"SESSION_TTL": "30s"}, "SESSION_TTL"),
        ({"SESSION_IDLE_TTL": "11h"}, "SESSION_IDLE_TTL"),
        ({"SHUTDOWN_GRACE": "0s"}, "SHUTDOWN_GRACE"),
        ({"SESSION_TTL": "ten hours"}, "SESSION_TTL"),
        ({"OIDC_ISSUER": "idp.example"}, "OIDC_ISSUER"),
        ({"WEB_APP_URL": "http://user:pw@web.example"}, "WEB_APP_URL"),
    ],
)
def test_refuses_unusable_lifetimes_and_addresses(values: dict[str, str], expected: str) -> None:
    with pytest.raises(ConfigurationError, match=expected):
        load_settings({**BASE, **values})


def test_durations() -> None:
    assert parse_duration("1h30m") == timedelta(minutes=90)
    assert parse_duration("500ms") == timedelta(milliseconds=500)
    with pytest.raises(ValueError, match="duration"):
        parse_duration("5")


def test_migration_settings_need_the_database_only() -> None:
    settings = load_migration_settings({"DATABASE_URL": BASE["DATABASE_URL"]})
    assert settings.log_level == "info"
    with pytest.raises(ConfigurationError, match="DATABASE_URL is required"):
        load_migration_settings({})
    with pytest.raises(ConfigurationError, match="LOG_LEVEL"):
        load_migration_settings({**BASE, "LOG_LEVEL": "chatty"})


def test_reads_only_the_values_it_is_given(monkeypatch: pytest.MonkeyPatch) -> None:
    """The settings come from the mapping given, never from the environment of the process behind it."""
    monkeypatch.setenv("DATABASE_URL", BASE["DATABASE_URL"])
    monkeypatch.setenv("OIDC_AUDIENCE", "from-the-environment")
    with pytest.raises(ConfigurationError, match="DATABASE_URL is required"):
        load_settings({k: v for k, v in BASE.items() if k != "DATABASE_URL"})
    with pytest.raises(ConfigurationError, match="DATABASE_URL is required"):
        load_migration_settings({})
    assert load_settings(BASE).oidc_audience == "app-api"
