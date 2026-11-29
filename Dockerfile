ARG UBUNTU_VERSION=26.04

FROM --platform=$BUILDPLATFORM golang:1-alpine AS shfmt-builder
ARG TARGETOS=linux
ARG TARGETARCH=amd64
ARG TARGETVARIANT=""
RUN apk add --no-cache git ca-certificates && \
    SHFMT_TAG="$(git ls-remote --tags --refs --sort='v:refname' https://github.com/mvdan/sh.git 'v3.*' | tail -n1 | sed 's/.*\///')" && \
    echo "Compilando shfmt version: ${SHFMT_TAG} (${TARGETOS}/${TARGETARCH}${TARGETVARIANT})" && \
    git clone --depth 1 --branch "${SHFMT_TAG}" https://github.com/mvdan/sh.git /src && \
    cd /src && \
    GOARM_VAL="${TARGETVARIANT#v}" && \
    CGO_ENABLED=0 GOOS="${TARGETOS}" GOARCH="${TARGETARCH}" GOARM="${GOARM_VAL}" \
      go build -trimpath -ldflags="-s -w -X main.version=${SHFMT_TAG}" -o /out/shfmt ./cmd/shfmt

FROM ubuntu:${UBUNTU_VERSION}
LABEL org.opencontainers.image.authors="Jesus Palencia <sinfallas@gmail.com> (Creado en Tecno Consultores)"
LABEL org.opencontainers.image.description="Entorno de QA automatizado para Bash"

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update -qq && apt-get -y dist-upgrade && apt-get -y install --no-install-recommends --no-install-suggests bats shellcheck kcov curl wget git nano jq ca-certificates tzdata && apt-get clean && apt-get -y autoremove --purge && rm -rf /var/lib/apt/lists/* /var/cache/apt/archives/* /tmp/*
COPY --from=shfmt-builder --chmod=0755 /out/shfmt /usr/local/bin/shfmt

RUN mkdir -p /opt/bats-libs && \
    # Función para extraer el último tag de Git sin descargar todo el repositorio
    get_latest_tag() { git ls-remote --tags --refs --sort="v:refname" "$1" | tail -n1 | sed 's/.*\///'; } && \
    \
    SUPPORT_TAG=$(get_latest_tag "https://github.com/bats-core/bats-support.git") && \
    echo "bats-support tag: $SUPPORT_TAG" && \
    git clone --depth 1 --branch "$SUPPORT_TAG" https://github.com/bats-core/bats-support.git /opt/bats-libs/bats-support && \
    \
    ASSERT_TAG=$(get_latest_tag "https://github.com/bats-core/bats-assert.git") && \
    echo "bats-assert tag: $ASSERT_TAG" && \
    git clone --depth 1 --branch "$ASSERT_TAG" https://github.com/bats-core/bats-assert.git /opt/bats-libs/bats-assert && \
    \
    FILE_TAG=$(get_latest_tag "https://github.com/bats-core/bats-file.git") && \
    echo "bats-file tag: $FILE_TAG" && \
    git clone --depth 1 --branch "$FILE_TAG" https://github.com/bats-core/bats-file.git /opt/bats-libs/bats-file && \
    \
    git clone --depth 1 https://github.com/grayhemp/bats-mock.git /opt/bats-libs/bats-mock && \
    rm -rf /opt/bats-libs/*/.git

WORKDIR /app

RUN groupadd -g 10001 appgroup \
    && useradd -u 10001 -g appgroup -m -d /home/appuser -s /usr/sbin/nologin appuser \
    && chmod -R a+rX /opt/bats-libs /usr/local/bin \
    && chown -R 10001:10001 /app /home/appuser

ENV HOME=/tmp
USER 10001:10001
CMD ["bats", "test/"]
ARG BUILD_DATE
LABEL org.opencontainers.image.created=$BUILD_DATE
