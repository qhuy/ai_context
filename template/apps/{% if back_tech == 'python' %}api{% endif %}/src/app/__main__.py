"""Entry point of the back: ``python -m app`` serves the API, ``python -m app migrate`` migrates.

The configuration is read and validated once, here; every failure is one JSON
event on the standard output and a non-zero exit code. Migrations are a separate
step, never run at start-up (DAT-1): ``migrate`` hands over to Alembic with the
database settings only.
"""

import asyncio
import logging
import os
import sys
from pathlib import Path
from typing import Final

from app.main import create_app
from app.platform.config import ConfigurationError, Settings, load_migration_settings, load_settings
from app.platform.logging import configure_logging
from app.platform.metrics import Registry
from app.platform.routing import write_inventory
from app.platform.server import Listener, bind, serve

_ALEMBIC_INI: Final = Path(__file__).resolve().parents[2] / "alembic.ini"


async def _serve(settings: Settings, log: logging.Logger) -> None:
    metrics = Registry() if settings.metrics_enabled else None
    app = create_app(settings, log, metrics)
    if settings.routes_file:
        write_inventory(app, settings.routes_file)
    listeners = [Listener(app, bind(settings.listen_host, settings.port), lifespan=True)]
    if metrics is not None:
        host, _, port = settings.metrics_addr.rpartition(":")
        listeners.append(Listener(metrics, bind(host.strip("[]"), int(port)), lifespan=False))
    await serve(listeners, settings.shutdown_grace.total_seconds(), log, on_ready="api listening")


def _stopped(log: logging.Logger, error: BaseException) -> int:
    """One JSON event; the message only for errors that carry no value of the configuration."""
    if isinstance(error, ConfigurationError | OSError):
        log.error("api stopped", extra={"error": str(error)})
    else:
        log.error("api stopped", exc_info=error)
    return 1


def main(args: list[str]) -> int:
    """Run ``serve`` (the default) or ``migrate``."""
    command = args[0] if args else "serve"
    if command not in ("serve", "migrate"):
        configure_logging("info").error("api stopped", extra={"error": f"unknown command {command!r} (serve, migrate)"})
        return 2
    if command == "migrate":
        try:
            load_migration_settings(os.environ)
        except ConfigurationError as err:
            return _stopped(configure_logging("info"), err)
        alembic = [sys.executable, "-m", "alembic", "-c", str(_ALEMBIC_INI), "upgrade", "head"]
        os.execv(sys.executable, alembic)  # noqa: S606 — a fixed command: this interpreter running Alembic
    try:
        settings = load_settings(os.environ)
    except ConfigurationError as err:
        return _stopped(configure_logging("info"), err)
    log = configure_logging(settings.log_level)
    try:
        asyncio.run(_serve(settings, log))
    except Exception as err:  # noqa: BLE001 — the edge of the process: one JSON event, then exit 1
        return _stopped(log, err)
    log.info("api stopped")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
