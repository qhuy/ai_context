"""Configuration of the back, read once at start-up from environment variables.

``load_settings`` validates every value before anything else runs and reports
every problem at once, never with the value itself (``DATABASE_URL`` holds a
password). Nothing reads the environment afterwards: the settings are passed on.
"""

import ipaddress
import re
from collections.abc import Mapping
from datetime import timedelta
from types import MappingProxyType
from typing import Annotated, Final, Literal
from urllib.parse import parse_qsl, urlsplit

from pydantic import Field, SecretStr, ValidationError, field_validator, model_validator
from pydantic_settings import BaseSettings, NoDecode, PydanticBaseSettingsSource, SettingsConfigDict

_DURATION: Final = re.compile(r"^(?:(\d+(?:\.\d+)?)(h|ms|m|s))+$")
_DURATION_PART: Final = re.compile(r"(\d+(?:\.\d+)?)(h|ms|m|s)")
_UNIT_SECONDS: Final = MappingProxyType({"h": 3600.0, "m": 60.0, "s": 1.0, "ms": 0.001})
# Query parameters of DATABASE_URL that asyncpg understands; any other one
# would reach PostgreSQL as a setting and fail every connection.
_DSN_PARAMS: Final = frozenset(
    {
        "sslmode",
        "sslrootcert",
        "sslcert",
        "sslkey",
        "sslcrl",
        "sslpassword",
        "ssl_min_protocol_version",
        "ssl_max_protocol_version",
        "application_name",
        "connect_timeout",
        "target_session_attrs",
        "krbsrvname",
        "gsslib",
        "gssencmode",
        "service",
        "passfile",
    }
)
_SSL_MODES: Final = frozenset({"disable", "allow", "prefer", "require", "verify-ca", "verify-full"})


class ConfigurationError(Exception):
    """The configuration is invalid; the message lists every problem, without any value."""


def parse_duration(value: str) -> timedelta:
    """Read a duration written like ``10h``, ``30m``, ``1m30s`` or ``500ms``."""
    text = value.strip()
    if not _DURATION.fullmatch(text):
        msg = "a duration such as 30m, 10h or 8s"
        raise ValueError(msg)
    seconds = sum(float(n) * _UNIT_SECONDS[unit] for n, unit in _DURATION_PART.findall(text))
    return timedelta(seconds=seconds)


def _is_http_url(value: str) -> bool:
    parts = urlsplit(value)
    return parts.scheme in ("http", "https") and bool(parts.hostname) and parts.username is None


def check_database_url(value: str) -> None:
    """Refuse a DATABASE_URL that asyncpg cannot use, without echoing it."""
    try:
        parts = urlsplit(value)
        port = parts.port
    except ValueError as err:
        msg = "cannot be parsed"
        raise ValueError(msg) from err
    if parts.scheme not in ("postgres", "postgresql") or not parts.hostname or port == 0:
        msg = "must be a postgres:// URL with a host"
        raise ValueError(msg)
    for name, param in parse_qsl(parts.query, keep_blank_values=True):
        if name not in _DSN_PARAMS:
            msg = f"unsupported parameter {name!r}"
            raise ValueError(msg)
        if name == "sslmode" and param not in _SSL_MODES:
            msg = "sslmode must be disable, allow, prefer, require, verify-ca or verify-full"
            raise ValueError(msg)
        if name == "connect_timeout" and not param.isdigit():
            msg = "connect_timeout must be a number of seconds"
            raise ValueError(msg)


def _is_origin(value: str) -> bool:
    parts = urlsplit(value)
    return (
        parts.scheme in ("http", "https")
        and bool(parts.hostname)
        and parts.path == ""
        and not parts.query
        and not parts.fragment
        and parts.username is None
        and "*" not in value
    )


class _GivenValuesOnly(BaseSettings):
    """Settings read from the mapping given to ``load_settings`` only, never from the process behind it."""

    @classmethod
    def settings_customise_sources(
        cls,
        settings_cls: type[BaseSettings],
        init_settings: PydanticBaseSettingsSource,
        env_settings: PydanticBaseSettingsSource,
        dotenv_settings: PydanticBaseSettingsSource,
        file_secret_settings: PydanticBaseSettingsSource,
    ) -> tuple[PydanticBaseSettingsSource, ...]:
        return (init_settings,)


class Settings(_GivenValuesOnly):
    """The validated configuration of the API (variables of .env.example)."""

    model_config = SettingsConfigDict(
        env_ignore_empty=True, extra="ignore", frozen=True, case_sensitive=True, validate_default=True
    )

    port: int = Field(default=8000, ge=1, le=65535, alias="PORT")
    listen_host: str = Field(default="127.0.0.1", alias="LISTEN_HOST")
    database_url: SecretStr = Field(alias="DATABASE_URL")
    oidc_issuer: str = Field(alias="OIDC_ISSUER")
    oidc_audience: str = Field(alias="OIDC_AUDIENCE", min_length=1)
    oidc_client_id: str = Field(alias="OIDC_CLIENT_ID", min_length=1)
    oidc_jwks_url: str | None = Field(default=None, alias="OIDC_JWKS_URL")
    # Where the back reads the discovery document; empty: OIDC_ISSUER +
    # /.well-known/openid-configuration. It differs only when the back reaches
    # the provider by another address than the browser (the toolchain container).
    oidc_discovery_url: str | None = Field(default=None, alias="OIDC_DISCOVERY_URL")
    public_base_url: str = Field(default="http://localhost:8000", alias="PUBLIC_BASE_URL")
    web_app_url: str = Field(default="http://localhost:3000", alias="WEB_APP_URL")
    cors_allowed_origins: Annotated[tuple[str, ...], NoDecode] = Field(default=(), alias="CORS_ALLOWED_ORIGINS")
    metrics_enabled: bool = Field(default=False, alias="METRICS_ENABLED")
    metrics_addr: str = Field(default="127.0.0.1:9090", alias="METRICS_ADDR")
    routes_file: str | None = Field(default=None, alias="ROUTES_FILE")
    log_level: Literal["debug", "info", "warn", "error"] = Field(default="info", alias="LOG_LEVEL")
    client_ip_header: str | None = Field(default=None, alias="CLIENT_IP_HEADER")
    session_ttl: Annotated[timedelta, NoDecode] = Field(default=timedelta(hours=10), alias="SESSION_TTL")
    session_idle_ttl: Annotated[timedelta, NoDecode] = Field(default=timedelta(minutes=30), alias="SESSION_IDLE_TTL")
    shutdown_grace: Annotated[timedelta, NoDecode] = Field(default=timedelta(seconds=8), alias="SHUTDOWN_GRACE")

    @field_validator("log_level", mode="before")
    @classmethod
    def _lower_level(cls, value: object) -> object:
        return value.strip().lower() if isinstance(value, str) else value

    @field_validator("listen_host")
    @classmethod
    def _ip_address(cls, value: str) -> str:
        try:
            ipaddress.ip_address(value)
        except ValueError as err:
            msg = "must be an IP address (127.0.0.1, 0.0.0.0)"
            raise ValueError(msg) from err
        return value

    @field_validator("database_url")
    @classmethod
    def _database_url(cls, value: SecretStr) -> SecretStr:
        check_database_url(value.get_secret_value().strip())
        return SecretStr(value.get_secret_value().strip())

    @field_validator("oidc_issuer", "oidc_jwks_url", "oidc_discovery_url", "public_base_url", "web_app_url")
    @classmethod
    def _http_url(cls, value: str | None) -> str | None:
        if value is not None and not _is_http_url(value.strip()):
            msg = "must be an absolute http or https URL"
            raise ValueError(msg)
        return value.strip() if value is not None else None

    @field_validator("public_base_url", "web_app_url")
    @classmethod
    def _no_trailing_slash(cls, value: str) -> str:
        return value.rstrip("/")

    @field_validator("cors_allowed_origins", mode="before")
    @classmethod
    def _origins(cls, value: object) -> object:
        if not isinstance(value, str):
            return value
        origins = tuple(o.strip() for o in value.split(",") if o.strip())
        for origin in origins:
            if not _is_origin(origin):
                msg = f"{origin!r} is not an origin (scheme://host[:port], never *)"
                raise ValueError(msg)
        return origins

    @field_validator("session_ttl", "session_idle_ttl", "shutdown_grace", mode="before")
    @classmethod
    def _duration(cls, value: object) -> object:
        return parse_duration(value) if isinstance(value, str) else value

    @field_validator("metrics_addr")
    @classmethod
    def _host_port(cls, value: str) -> str:
        host, sep, port = value.rpartition(":")
        if not sep or not host or not port.isdigit() or not 1 <= int(port) <= 65535:
            msg = "must be host:port"
            raise ValueError(msg)
        return value

    @model_validator(mode="after")
    def _lifetimes(self) -> Settings:
        if self.session_ttl < timedelta(minutes=1):
            msg = "SESSION_TTL must be a duration of at least 1m"
            raise ValueError(msg)
        if not timedelta(minutes=1) <= self.session_idle_ttl <= self.session_ttl:
            msg = "SESSION_IDLE_TTL must be a duration of at least 1m, at most SESSION_TTL"
            raise ValueError(msg)
        if self.shutdown_grace <= timedelta(0):
            msg = "SHUTDOWN_GRACE must be a positive duration"
            raise ValueError(msg)
        return self


class MigrationSettings(_GivenValuesOnly):
    """Configuration of the migrate command: the database and the log level only.

    A deployment migrates before the API has the rest of its settings.
    """

    model_config = SettingsConfigDict(env_ignore_empty=True, extra="ignore", frozen=True, case_sensitive=True)

    database_url: SecretStr = Field(alias="DATABASE_URL")
    log_level: Literal["debug", "info", "warn", "error"] = Field(default="info", alias="LOG_LEVEL")

    @field_validator("log_level", mode="before")
    @classmethod
    def _lower_level(cls, value: object) -> object:
        return value.strip().lower() if isinstance(value, str) else value

    @field_validator("database_url")
    @classmethod
    def _database_url(cls, value: SecretStr) -> SecretStr:
        check_database_url(value.get_secret_value().strip())
        return SecretStr(value.get_secret_value().strip())


def _describe(err: ValidationError) -> str:
    """Every problem of ``err``, named by variable, never with the value given."""
    problems = []
    for e in err.errors(include_input=False, include_url=False, include_context=False):
        name = ".".join(str(part) for part in e["loc"]) or "configuration"
        message = e["msg"].removeprefix("Value error, ")
        problems.append(f"{name}: {message}" if e["type"] != "missing" else f"{name} is required")
    return "; ".join(problems)


def _present(environ: Mapping[str, str]) -> dict[str, str]:
    """The variables that carry a value: an empty one means unset (its default)."""
    return {k: v.strip() for k, v in environ.items() if k.isupper() and v.strip()}


def load_settings(environ: Mapping[str, str]) -> Settings:
    """Read and validate the API configuration from ``environ``."""
    try:
        return Settings.model_validate(_present(environ))
    except ValidationError as err:
        raise ConfigurationError(_describe(err)) from None


def load_migration_settings(environ: Mapping[str, str]) -> MigrationSettings:
    """Read and validate the migrate command configuration from ``environ``."""
    try:
        return MigrationSettings.model_validate(_present(environ))
    except ValidationError as err:
        raise ConfigurationError(_describe(err)) from None
