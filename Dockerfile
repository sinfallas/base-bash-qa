ARG UBUNTU_VERSION=26.04

FROM --platform=$BUILDPLATFORM golang:1-alpine AS builder
ARG BATS_MOCK_SHA="48fce74482a4d2bb879b904ccab31b6bc98e3224"
RUN apk add --no-cache git ca-certificates && \
    mkdir -p /opt/bats-libs && \
    get_latest_tag() { git ls-remote --tags --refs --sort="v:refname" "$1" | grep -vE '(rc|alpha|beta)' | tail -n1 | sed 's/.*\///'; } && \
    SUPPORT_TAG=$(get_latest_tag "https://github.com/bats-core/bats-support.git") && \
    echo "bats-support tag: $SUPPORT_TAG" && \
    git clone --depth 1 --branch "$SUPPORT_TAG" https://github.com/bats-core/bats-support.git /opt/bats-libs/bats-support && \
    ASSERT_TAG=$(get_latest_tag "https://github.com/bats-core/bats-assert.git") && \
    echo "bats-assert tag: $ASSERT_TAG" && \
    git clone --depth 1 --branch "$ASSERT_TAG" https://github.com/bats-core/bats-assert.git /opt/bats-libs/bats-assert && \
    FILE_TAG=$(get_latest_tag "https://github.com/bats-core/bats-file.git") && \
    echo "bats-file tag: $FILE_TAG" && \
    git clone --depth 1 --branch "$FILE_TAG" https://github.com/bats-core/bats-file.git /opt/bats-libs/bats-file && \
    git init /opt/bats-libs/bats-mock && \
    git -C /opt/bats-libs/bats-mock remote add origin https://github.com/grayhemp/bats-mock.git && \
    git -C /opt/bats-libs/bats-mock fetch --depth 1 origin "${BATS_MOCK_SHA}" && \
    git -C /opt/bats-libs/bats-mock checkout --detach FETCH_HEAD && \
    [ "$(git -C /opt/bats-libs/bats-mock rev-parse HEAD)" = "${BATS_MOCK_SHA}" ] && \
    rm -rf /opt/bats-libs/*/.git && \
    chmod -R a+rX /opt/bats-libs

ARG TARGETOS
ARG TARGETARCH
ARG TARGETVARIANT
RUN TARGETOS="${TARGETOS:-linux}" && \
    TARGETARCH="${TARGETARCH:-amd64}" && \
    TARGETVARIANT="${TARGETVARIANT:-}" && \
    SHFMT_TAG="$(git ls-remote --tags --refs --sort='v:refname' https://github.com/mvdan/sh.git 'v3.*' | grep -vE '(rc|alpha|beta)' | tail -n1 | sed 's/.*\///')" && \
    echo "Compilando shfmt version: ${SHFMT_TAG} (${TARGETOS}/${TARGETARCH}${TARGETVARIANT})" && \
    git clone --depth 1 --branch "${SHFMT_TAG}" https://github.com/mvdan/sh.git /src && \
    cd /src && \
    GOARM_VAL="${TARGETVARIANT#v}" && \
    CGO_ENABLED=0 GOOS="${TARGETOS}" GOARCH="${TARGETARCH}" GOARM="${GOARM_VAL}" \
      go build -trimpath -ldflags="-s -w -X main.version=${SHFMT_TAG}" -o /out/shfmt ./cmd/shfmt && \
    go version -m /out/shfmt | grep -Eq "GOARCH=${TARGETARCH}$" && \
    rm -rf /src

RUN TARGETOS="${TARGETOS:-linux}" && \
    TARGETARCH="${TARGETARCH:-amd64}" && \
    TARGETVARIANT="${TARGETVARIANT:-}" && \
    ACTIONLINT_TAG="$(git ls-remote --tags --refs --sort='v:refname' https://github.com/rhysd/actionlint.git 'v1.*' | grep -vE '(rc|alpha|beta)' | tail -n1 | sed 's/.*\///')" && \
    echo "Compilando actionlint version: ${ACTIONLINT_TAG} (${TARGETOS}/${TARGETARCH}${TARGETVARIANT})" && \
    git clone --depth 1 --branch "${ACTIONLINT_TAG}" https://github.com/rhysd/actionlint.git /src-actionlint && \
    cd /src-actionlint && \
    GOARM_VAL="${TARGETVARIANT#v}" && \
    CGO_ENABLED=0 GOOS="${TARGETOS}" GOARCH="${TARGETARCH}" GOARM="${GOARM_VAL}" \
      go build -trimpath -ldflags="-s -w -X github.com/rhysd/actionlint.version=${ACTIONLINT_TAG#v}" -o /out/actionlint ./cmd/actionlint && \
    go version -m /out/actionlint | grep -Eq "GOARCH=${TARGETARCH}$" && \
    rm -rf /src-actionlint

ARG X_NET_PATCH="v0.65.0"
RUN TARGETOS="${TARGETOS:-linux}" && \
    TARGETARCH="${TARGETARCH:-amd64}" && \
    TARGETVARIANT="${TARGETVARIANT:-}" && \
    COMPOSE_TAG="$(git ls-remote --tags --refs --sort='v:refname' https://github.com/docker/compose.git 'v[2-9].*' | grep -vE '(rc|alpha|beta)' | tail -n1 | sed 's/.*\///')" && \
    echo "Compilando docker-compose version: ${COMPOSE_TAG} (${TARGETOS}/${TARGETARCH}${TARGETVARIANT})" && \
    git clone --depth 1 --branch "${COMPOSE_TAG}" https://github.com/docker/compose.git /src-compose && \
    cd /src-compose && \
    go get "golang.org/x/net@${X_NET_PATCH}" && \
    go mod tidy && \
    COMPOSE_PKG="$(awk '/^module /{print $2; exit}' go.mod)" && \
    GOARM_VAL="${TARGETVARIANT#v}" && \
    CGO_ENABLED=0 GOOS="${TARGETOS}" GOARCH="${TARGETARCH}" GOARM="${GOARM_VAL}" \
      go build -trimpath -ldflags="-s -w -X ${COMPOSE_PKG}/internal.Version=${COMPOSE_TAG}" -o /out/docker-compose ./cmd && \
    go version -m /out/docker-compose | grep -Eq "GOARCH=${TARGETARCH}$" && \
    rm -rf /src-compose

FROM ubuntu:${UBUNTU_VERSION}
ARG BUILD_DATE=""
LABEL org.opencontainers.image.title="sinfallas/base-bash-qa" \
      org.opencontainers.image.authors="Jesus Palencia <sinfallas@gmail.com> (Creado en Tecno Consultores)" \
      org.opencontainers.image.description="Non-root ephemeral Bash & DevOps QA environment (Ubuntu 26.04 LTS + BATS + 4 libs + ShellCheck + shfmt + kcov + yamllint + actionlint + docker-compose + jq)" \
      org.opencontainers.image.source="https://github.com/sinfallas/base-bash-qa" \
      org.opencontainers.image.url="https://hub.docker.com/r/sinfallas/base-bash-qa" \
      org.opencontainers.image.licenses="GPL-2.0-only" \
      org.opencontainers.image.created="${BUILD_DATE}"

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update -qq && apt-get -y dist-upgrade && \
    apt-get -y install --no-install-recommends --no-install-suggests \
      bats shellcheck kcov yamllint curl wget git nano jq ca-certificates tzdata && \
    apt-get clean && apt-get -y autoremove --purge && \
    rm -rf /usr/bin/pebble /var/lib/pebble /var/lib/apt/lists/* /var/cache/apt/archives/* /tmp/*
COPY --from=builder --chmod=0755 /out/shfmt /usr/local/bin/shfmt
COPY --from=builder --chmod=0755 /out/actionlint /usr/local/bin/actionlint
COPY --from=builder --chmod=0755 /out/docker-compose /usr/local/bin/docker-compose
COPY --from=builder /opt/bats-libs /opt/bats-libs

WORKDIR /app

RUN groupadd -g 10001 appgroup \
    && useradd -u 10001 -g appgroup -M -d /home/appuser -s /usr/sbin/nologin appuser \
    && mkdir -p /app /home/appuser \
    && chmod 0755 /usr/local/bin \
    && chown 10001:10001 /app /home/appuser

ENV HOME=/tmp
USER 10001:10001
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
  CMD bats --version >/dev/null && shellcheck --version >/dev/null && shfmt --version >/dev/null && kcov --version >/dev/null && yamllint --version >/dev/null && actionlint --version >/dev/null && docker-compose version --short >/dev/null || exit 1
CMD ["bats", "test/"]
