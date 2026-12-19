# Pomology's APNs push and Live Activity server.
# Build from the Server directory (or set build context to Server in Dokploy):
#
#   docker build -f Server/Dockerfile -t pomology-server Server
#   docker run -p 8080:8080 -e POMOLOGY_ADMIN_TOKEN=change-me -v pomology-data:/data pomology-server
#
# The server runs as the unprivileged `pomology` user (uid 10001) and needs no capabilities.
# Only the files named in Server/Dockerfile.dockerignore reach the build.

ARG SWIFT_IMAGE=swift:6.4-noble
ARG RUN_IMAGE=ubuntu:noble

# MARK: - Build

FROM ${SWIFT_IMAGE} AS build
WORKDIR /src

COPY Package.swift Package.resolved ./
COPY Sources Sources
COPY Tests Tests

# .build lives in a cache mount that outlasts each build, so a change only recompiles what it touches.
# Package.resolved is used as committed, so a deploy never spends time resolving and never picks up a new dependency.
RUN --mount=type=cache,id=pomology-server-build-v1,target=/src/.build \
	swift build -c release --product App --static-swift-stdlib --force-resolved-versions \
	&& bin="$(swift build -c release --show-bin-path --force-resolved-versions)" \
	&& mkdir /staging \
	&& cp "$bin/App" /staging/ \
	&& find -L "$bin" -maxdepth 1 \( -name '*.bundle' -o -name '*.resources' \) -exec cp -RL {} /staging/ \;

# MARK: - Run

FROM ${RUN_IMAGE}

# ca-certificates is required for outbound TLS connections to Apple's APNs servers.
RUN apt-get update \
	&& apt-get install -y --no-install-recommends ca-certificates tzdata \
	&& rm -rf /var/lib/apt/lists/*

RUN groupadd --system --gid 10001 pomology \
	&& useradd --system --uid 10001 --gid pomology --home-dir /nonexistent --no-create-home --shell /usr/sbin/nologin pomology

# Device and Live Activity tokens are saved in /data (POMOLOGY_DATA_DIR), mounted as the `pomology-data` volume.
RUN mkdir -p /data && chown pomology:pomology /data && chmod 0700 /data

WORKDIR /app
COPY --from=build /staging /app

ENV POMOLOGY_DATA_DIR=/data

USER pomology:pomology
VOLUME /data
EXPOSE 8080

ENTRYPOINT ["/app/App"]
CMD ["serve", "--env", "production", "--hostname", "0.0.0.0", "--port", "8080"]
