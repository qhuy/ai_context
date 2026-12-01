# Production image of the back (core/starter-python-api, EXP-1, SEC-7, PRF-3).
# The Python of the official slim image, without the parts the API never loads,
# on a distroless base (glibc, OpenSSL, certificates: no shell, no package
# manager), run as an unprivileged user, with a read-only file system possible.
# The dependencies come from uv.lock only. Base images pinned by digest (D13).
# Migrations run from the same image, as a separate step: `docker run <image> migrate`.

FROM python:3.14.10-slim@sha256:f57c4c23b985d95deea5bc5249e2f9c8a512b4cc9d5d3fd31900cbd2f5f0a604 AS build
COPY --from=ghcr.io/astral-sh/uv:0.13.10@sha256:a3ea1357342c1a4bf9a0c53a3deb1b55379aefa037338d8113d5771efa01774f /uv /bin/uv
ENV UV_COMPILE_BYTECODE=1 UV_LINK_MODE=copy UV_PYTHON_DOWNLOADS=never UV_PROJECT_ENVIRONMENT=/app/.venv
# strip: the native extensions of the wheels keep their debug symbols (25 MB).
RUN apt-get update && apt-get install -y --no-install-recommends binutils=2.44-3 && rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY pyproject.toml uv.lock .python-version ./
RUN uv sync --frozen --no-dev --no-install-project --no-cache
COPY alembic.ini ./
COPY migrations ./migrations
COPY src ./src
# Bytecode written now: the image starts fast and never writes to its file system.
RUN python -m compileall -q src migrations \
 && cd /usr/local/lib/python3.14 \
 && rm -rf test idlelib tkinter turtledemo turtle.py ensurepip pydoc_data lib2to3 site-packages/pip \
      lib-dynload/_tkinter* lib-dynload/_curses* lib-dynload/readline* lib-dynload/_sqlite3* lib-dynload/_dbm* \
      lib-dynload/_gdbm* lib-dynload/_test* lib-dynload/xxlimited* \
 && find /usr/local/lib/python3.14 /app/.venv -name '*.pyi' -delete \
 && find /app/.venv -name '*.so*' -type f -exec strip --strip-unneeded {} + \
 && mkdir -p /out/lib \
 && for lib in libz.so.1 libffi.so.8 libbz2.so.1.0 liblzma.so.5 libzstd.so.1 libuuid.so.1; do \
      cp -L "/usr/lib/$(uname -m)-linux-gnu/$lib" /out/lib/; done

FROM gcr.io/distroless/cc-debian13:nonroot@sha256:29ee70762214fe8190cea04ef1c0a84a8365879e047ce8f911ae5a5ab2355fa2
COPY --from=build /usr/local/lib/libpython3.14.so.1.0 /usr/local/lib/
COPY --from=build /usr/local/lib/python3.14 /usr/local/lib/python3.14
COPY --from=build /usr/local/bin/python3.14 /usr/local/bin/python3.14
COPY --from=build /out/lib/ /usr/local/lib/
COPY --from=build /app /app
WORKDIR /app
ENV PATH=/app/.venv/bin:/usr/local/bin:/usr/bin:/bin LD_LIBRARY_PATH=/usr/local/lib PYTHONPATH=/app/src \
    PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 LISTEN_HOST=0.0.0.0 PORT=8000
EXPOSE 8000
USER 65532:65532
ENTRYPOINT ["/app/.venv/bin/python", "-m", "app"]
