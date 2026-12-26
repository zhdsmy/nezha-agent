# syntax=docker/dockerfile:1

# Rebuild the same release with Go's fixed x509 verifier.
# hadolint ignore=DL3029
FROM --platform=$BUILDPLATFORM golang:1.26.12-alpine3.25 AS builder
SHELL ["/bin/ash", "-eo", "pipefail", "-c"]
ARG TARGETARCH
ARG VERSION=2.13.0
ARG SOURCE_REVISION=b3c911719271688ea52306e591ac2852cd08b56d
ARG SOURCE_SHA256=571c7d49c7c8492190be873f5f322d67a5dffe889eca6c99d8bdf8afbfe1ef0e
RUN apk add --no-cache --upgrade ca-certificates ca-certificates-bundle
RUN wget -q -O /tmp/source.tar.gz "https://codeload.github.com/nezhahq/agent/tar.gz/${SOURCE_REVISION}" \
    && echo "${SOURCE_SHA256}  /tmp/source.tar.gz" | sha256sum -c -
RUN mkdir /src && tar -xzf /tmp/source.tar.gz --strip-components=1 -C /src
WORKDIR /src
RUN --mount=type=cache,target=/go/pkg/mod \
    --mount=type=cache,target=/root/.cache/go-build \
    CGO_ENABLED=0 GOTOOLCHAIN=local GOOS=linux GOARCH=${TARGETARCH} \
    go build -trimpath -ldflags="-s -w -X github.com/nezhahq/agent/pkg/monitor.Version=${VERSION} -X main.arch=${TARGETARCH}" -o /usr/bin/nezha-agent ./cmd/agent

FROM alpine:3.25 AS runtime

ARG VERSION=2.13.0

LABEL org.opencontainers.image.title="nezha-agent" \
      org.opencontainers.image.description="Docker image for Nezha Agent" \
      org.opencontainers.image.version="${VERSION}" \
      org.opencontainers.image.source="https://github.com/zhdsmy/nezha-agent" \
      org.opencontainers.image.licenses="Apache-2.0"

RUN apk upgrade --no-cache \
    && apk add --no-cache --upgrade ca-certificates ca-certificates-bundle docker-cli iproute2 iputils procps libcrypto3 libssl3

COPY --from=builder /usr/bin/nezha-agent /usr/bin/nezha-agent
COPY entrypoint.sh /usr/local/bin/entrypoint.sh

RUN mkdir -p /etc/nezha-agent /var/lib/nezha-agent \
    && chmod +x /usr/local/bin/entrypoint.sh \
    && nezha-agent --version

WORKDIR /var/lib/nezha-agent

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
