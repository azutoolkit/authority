# The console: static files, so nothing of Node is in the image that runs.
FROM node:22-slim AS console
WORKDIR /console
RUN corepack enable
COPY frontend/package.json frontend/pnpm-lock.yaml ./
RUN pnpm install --frozen-lockfile --ignore-scripts
COPY frontend .
RUN pnpm nuxt prepare && pnpm generate

# Build stage: the same packages the CI job installs, then a release build.
FROM crystallang/crystal:1.22.3 AS build
RUN apt-get update \
 && apt-get install -y --no-install-recommends libreadline-dev libevent-dev libssl-dev libxml2-dev libyaml-dev libgmp-dev lld \
 && rm -rf /var/lib/apt/lists/*
# Link with lld: the image's binutils 2.46 `ld` overflows the symbol version index once the app exports more
# than 32767 Crystal symbols, and the binary then fails at start with `undefined symbol: environ`.
ENV CC="cc -fuse-ld=lld"
WORKDIR /app
COPY shard.yml shard.lock* ./
RUN shards install
COPY . .
RUN mkdir -p bin && crystal build --release --no-debug src/server.cr -o bin/authority

# Runtime stage: the shared libraries the binary links against, and the Redis that only config/render.sh starts.
FROM ubuntu:26.04
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl tzdata libssl3t64 libyaml-0-2 libevent-2.1-7t64 libpcre2-8-0 libgc1 libxml2-16 libgmp10 zlib1g redis-server \
 && rm -rf /var/lib/apt/lists/* \
 && useradd --system --uid 10001 --home-dir /app --shell /bin/bash app
# For a host that brings an SSH server of its own to the container, as Render does; the image has none. Such a server lets
# in only an account that has a shell, is not locked (`*` is "no password", which no password matches), and keeps its keys
# in a directory that nobody else can read.
RUN usermod --password '*' app && install -d -o app -m 0700 /app/.ssh
WORKDIR /app
COPY --from=build /app/bin/authority ./authority
COPY --from=build /app/public ./public
COPY --from=console /console/.output/public ./public/ui
# Only render.yaml runs it
COPY config/render.sh ./render.sh
USER app

# DATABASE_URL, REDIS_URL, AUTHORITY_URL, MAIL_URL, SESSION_SECRET and AUTHORITY_SECRETS_KEY are required:
# pass them with `docker run -e`; .dockerignore keeps .env* out of the image.
# TZ: Crystal cannot read the zone from /etc/localtime on this base image; override with `-e TZ=...`.
ENV CRYSTAL_ENV=production HOST=0.0.0.0 PORT=4000 TZ=UTC
EXPOSE 4000
HEALTHCHECK --interval=10s --timeout=3s --start-period=5s --retries=3 \
  CMD curl -fsS "http://127.0.0.1:${PORT}/health" || exit 1
# `./authority worker` sends the mail: run it as a second container with the same environment.
CMD ["./authority"]
