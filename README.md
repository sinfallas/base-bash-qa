# sinfallas/base-bash-qa

[![Docker Pulls](https://img.shields.io/docker/pulls/sinfallas/base-bash-qa?style=flat&logo=docker&color=blue)](https://hub.docker.com/r/sinfallas/base-bash-qa)
[![Image Size](https://img.shields.io/docker/image-size/sinfallas/base-bash-qa/latest?style=flat&logo=docker)](https://hub.docker.com/r/sinfallas/base-bash-qa)
[![Multi-Arch](https://img.shields.io/badge/Arch-linux%2Famd64%20%7C%20linux%2Farm64%20%7C%20linux%2Farm%2Fv7-informational)](https://hub.docker.com/r/sinfallas/base-bash-qa)
[![License: GPL-2.0-only](https://img.shields.io/badge/License-GPL--2.0--only-blue.svg)](https://github.com/sinfallas/base-bash-qa/blob/main/LICENSE)
[![QA-11X Rule Zero](https://img.shields.io/badge/QA--11X-Non--Root%20%7C%20Offline--Ready-0db7ed)](https://github.com/tecno-consultores/qa-11x)

## 1. Purpose and Technical Summary

`sinfallas/base-bash-qa` is a non-root ephemeral Docker image built on **Ubuntu 26.04 LTS** for automated Bash quality assurance under the **QA-11X** standard (`Rule Zero`: zero tools installed on the host OS). It runs as UID/GID `10001:10001` (`appuser`) by default, supports arbitrary host UID mapping (`-u "$(id -u):$(id -g)"`), and operates offline with `--network none --read-only --tmpfs /tmp:rw,exec,nosuid,nodev`.

## 2. Supported Tags and Architectures

| Tag | Base OS | Architectures | Notes / Channel |
| :--- | :--- | :--- | :--- |
| `latest` | Ubuntu `26.04` LTS | `linux/amd64`, `linux/arm64`, `linux/arm/v7` | Multi-arch QA-11X canonical Bash toolchain |

## 3. Preinstalled Toolchain and BATS Libraries

| Category | Tool / Library | Location / Usage |
| :--- | :--- | :--- |
| Unit & BDD Testing | `bats` (bats-core) | Default `CMD ["bats", "test/"]` |
| BATS Helper Libraries | `bats-support`, `bats-assert`, `bats-file`, `bats-mock` | `/opt/bats-libs/{bats-support,bats-assert,bats-file,bats-mock}` |
| Static Analysis | `shellcheck` | `shellcheck -x -S warning <scripts>` |
| Canonical Formatting | `shfmt` (v3, natively cross-compiled per `TARGETARCH`) | `/usr/local/bin/shfmt` (`shfmt -i 2 -ci -d`) |
| Line Coverage | `kcov` | Emits Cobertura XML for Bash scripts |
| YAML Linting | `yamllint` | `yamllint -d relaxed <files.yml>` |
| GitHub Actions Linting | `actionlint` (statically cross-compiled per `TARGETARCH`) | `/usr/local/bin/actionlint` (`actionlint .github/workflows/*.yml`) |
| Compose Validation | `docker-compose` (standalone static Go binary, offline) | `/usr/local/bin/docker-compose` (`docker-compose -f docker-compose.yml config -q`) |
| CLI & Utilities | `jq`, `curl`, `wget`, `git`, `nano`, `ca-certificates`, `tzdata` | JSON assertions and offline test helpers |

## 4. Environment Variables, Permissions, and HEALTHCHECK

| Setting | Value | Description |
| :--- | :--- | :--- |
| `USER` | `10001:10001` (`appuser`) | Non-root runtime; compatible with `-u "$(id -u):$(id -g)"` |
| `WORKDIR` | `/app` | Default mount point for host workspaces |
| `HOME` | `/tmp` | Read-only filesystem safe temporary home |
| `DEBIAN_FRONTEND` | `noninteractive` | Non-interactive APT build configuration |
| `HEALTHCHECK` | `bats`, `shellcheck`, `shfmt`, `kcov`, `yamllint`, `actionlint`, `docker-compose` | Interval `30s`, timeout `10s`, retries `3` |

## 5. Quickstart (`docker run` and `docker-compose.yml`)

### Air-Gapped Lint, Format, and BATS Execution

```bash
docker run --rm --restart=no --network none --read-only \
  --tmpfs /tmp:rw,exec,nosuid,nodev \
  -u "$(id -u):$(id -g)" \
  -e HOME=/tmp \
  -v "$(pwd):/app:ro" \
  -w /app \
  sinfallas/base-bash-qa:latest \
  bash -euo pipefail -c '
    shellcheck -x -S warning src/*.sh
    shfmt -i 2 -ci -d src/*.sh
    bats test/
  '
```

### Coverage with `kcov`

```bash
docker run --rm --restart=no --network none --read-only \
  --tmpfs /tmp:rw,exec,nosuid,nodev \
  -u "$(id -u):$(id -g)" \
  -e HOME=/tmp \
  -v "$(pwd):/app:ro" \
  -w /app \
  sinfallas/base-bash-qa:latest \
  kcov --bash-dont-parse-binary-dir --include-path=/app/src /tmp/kcov-out bats test/
```

### Minimal `docker-compose.yml` Service

```yaml
services:
  bash-qa:
    image: sinfallas/base-bash-qa:latest
    restart: "no"
    network_mode: none
    read_only: true
    cap_drop:
      - ALL
    security_opt:
      - no-new-privileges:true
    tmpfs:
      - /tmp:rw,exec,nosuid,nodev
    environment:
      HOME: /tmp
      TZ: ${TZ:-UTC}
    volumes:
      - .:/app:ro
    working_dir: /app
```

## 6. Local Build, Validation (`example/`), and Trivy Audit

This repository includes a self-contained `example/` suite (positive tests loading all 4 BATS libraries + `kcov >= 95%` + negative fixtures for `shellcheck` and `shfmt`) and `docker-bake.hcl`:

```bash
# Inspect resolved Bake targets and audit Dockerfile IaC
./build.sh --print
./build.sh --check

# Build for host platform, run positive + negative example/ checks + Trivy, tag :latest locally
./build.sh --local

# Validate without overwriting local :latest
./build.sh --validate-only

# Explicitly verify linux/arm64 (cross-compiled shfmt ELF + BATS under arm64)
./build.sh --arm64-check

# Run Trivy image scan directly (pinned digest)
docker run --rm --restart=no \
  -v /var/run/docker.sock:/var/run/docker.sock:ro \
  -v qa11x_trivy_cache:/root/.cache/trivy \
  aquasec/trivy:0.76.2@sha256:8f6bb947dbc528902e11f2f5be52f7b519f6a39d5d148f41166f2040499768fb \
  image --severity HIGH,CRITICAL --ignore-unfixed --exit-code 1 sinfallas/base-bash-qa:latest
```

## 7. Source Code, Support, Author, and License

* **GitHub Repository:** [https://github.com/sinfallas/base-bash-qa](https://github.com/sinfallas/base-bash-qa)
* **Docker Hub:** [https://hub.docker.com/r/sinfallas/base-bash-qa](https://hub.docker.com/r/sinfallas/base-bash-qa)
* **QA-11X Blueprints:** [https://github.com/tecno-consultores/qa-11x](https://github.com/tecno-consultores/qa-11x)
* **Author:** Copyright (C) 2026 Jesus Palencia `<sinfallas@gmail.com>` (Creado en Tecno Consultores)
* **License:** [GNU General Public License v2.0 only (GPL-2.0-only)](https://github.com/sinfallas/base-bash-qa/blob/main/LICENSE)
