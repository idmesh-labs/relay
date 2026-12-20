# Pinned V release. The project needs the json2 module (weekly.2026.50+).
# Check https://github.com/vlang/v/releases for available releases.
#
# BASE_IMAGE can point at a locally available mirror, for example:
#   docker build --build-arg BASE_IMAGE=docker.arvancloud.ir/library/ubuntu:24.04 .
ARG V_VERSION=weekly.2026.50
ARG BASE_IMAGE=debian:bookworm-slim

FROM ${BASE_IMAGE} AS build
ARG V_VERSION
RUN apt-get update \
 && apt-get install -y --no-install-recommends curl unzip ca-certificates gcc libc6-dev libsqlite3-dev pkg-config \
 && rm -rf /var/lib/apt/lists/*
RUN curl -fsSL "https://github.com/vlang/v/releases/download/${V_VERSION}/v_linux.zip" -o /tmp/v.zip \
 && unzip -q /tmp/v.zip -d /opt \
 && rm /tmp/v.zip \
 && /opt/v/v version
WORKDIR /src
COPY . .
RUN VJOBS=1 /opt/v/v -prod -o /out/relayd cmd/relayd

FROM ${BASE_IMAGE}
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates libsqlite3-0 tzdata passwd \
 && rm -rf /var/lib/apt/lists/* \
 && useradd --system --uid 10003 --home-dir /data --shell /usr/sbin/nologin idmesh \
 && mkdir -p /data && chown -R idmesh:idmesh /data
COPY --from=build /out/relayd /usr/local/bin/relayd
USER idmesh
VOLUME /data
EXPOSE 8090
ENTRYPOINT ["relayd"]
CMD ["--config", "/data/config.toml"]
