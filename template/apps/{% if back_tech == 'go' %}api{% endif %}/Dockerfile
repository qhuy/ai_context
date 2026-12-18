# Production image of the back (core/starter-go-api, EXP-1, SEC-7, PRF-3): a
# static binary (CGO_ENABLED=0) on a distroless base, run as an unprivileged
# user, with a read-only file system possible. Base images pinned by digest (D13).
# Migrations run from the same image, as a separate step: `docker run <image> migrate`.

FROM golang:1.27.5-alpine@sha256:116c17d8c68fa18fe4d06e6701246279c4640780f2b45d91282fa33b3bc8e3b1 AS build
WORKDIR /src
ENV CGO_ENABLED=0 GOFLAGS="-trimpath -buildvcs=false" GOTOOLCHAIN=local
COPY go.mod go.sum ./
COPY cmd ./cmd
COPY internal ./internal
COPY migrations ./migrations
RUN go build -ldflags="-s -w" -o /out/api ./cmd/api

FROM gcr.io/distroless/static-debian13:nonroot@sha256:8ce6dd87e9823c5b48dcfb2c8604714ccb351ce59607327bcc4957448da279b5
COPY --from=build /out/api /api
ENV LISTEN_HOST=0.0.0.0 PORT=8000
EXPOSE 8000
USER nonroot:nonroot
ENTRYPOINT ["/api"]
