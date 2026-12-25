# sinfallas/base-bash-qa

[![Docker Pulls](https://img.shields.io/docker/pulls/sinfallas/base-bash-qa?style=flat&logo=docker&color=blue)](https://hub.docker.com/r/sinfallas/base-bash-qa)
[![Multi-Arch](https://img.shields.io/badge/Arch-linux%2Famd64%20%7C%20linux%2Farm64%20%7C%20linux%2Farm%2Fv7-informational)](https://hub.docker.com/r/sinfallas/base-bash-qa)
[![Non-Root](https://img.shields.io/badge/User-10001%3A10001%20non--root-brightgreen)](https://hub.docker.com/r/sinfallas/base-bash-qa)
[![License: GPL-2.0-only](https://img.shields.io/badge/License-GPL--2.0--only-blue.svg)](https://github.com/sinfallas/base-bash-qa/blob/main/LICENSE)
[![Docs](https://img.shields.io/badge/Docs-EN%20%7C%20ES-0db7ed)](https://docs-11x.tecnoconsultores.net/qa-11x/docker-images/)

A ready-to-use, non-root, multi-architecture **Bash & Shell QA** container image on Ubuntu `26.04` LTS preloaded with **`bats-core`** (plus helper libraries), **`shellcheck`**, **`shfmt`**, **`kcov`**, **`yamllint`**, **`actionlint`**, and standalone **`docker-compose`** — so you can lint, format, test, and measure coverage for shell scripts and YAML/CI workflows without installing anything on your host.

**Works 100% standalone** in any local project or CI/CD pipeline. It is also used as an official execution image by the [QA-11X](https://docs-11x.tecnoconsultores.net/qa-11x/) ecosystem, though **no QA-11X setup is required**.

---

## Quick Start (Standalone Usage)

### 1. Run `shellcheck`, `shfmt`, and `bats` on your project

```bash
docker run --rm \
  -u "$(id -u):$(id -g)" \
  -v "$(pwd):/app:ro" \
  -w /app \
  sinfallas/base-bash-qa:latest \
  bash -euo pipefail -c "shellcheck -x src/*.sh && shfmt -i 2 -ci -d src/*.sh && bats test/"
```

### 2. Default entrypoint (runs `bats test/` directly)

```bash
docker run --rm -u "$(id -u):$(id -g)" -v "$(pwd):/app:ro" -w /app sinfallas/base-bash-qa:latest
```

### 3. Optional: Measure Bash line coverage with `kcov` offline

```bash
docker run --rm --restart=no --network none --read-only \
  --cap-drop=ALL --security-opt=no-new-privileges:true \
  --tmpfs /tmp:rw,exec,nosuid,nodev \
  -u "$(id -u):$(id -g)" \
  -e HOME=/tmp \
  -v "$(pwd):/app:ro" \
  -w /app \
  sinfallas/base-bash-qa:latest \
  kcov --bash-dont-parse-binary-dir --include-path=/app/src /tmp/kcov-out bats test/
```

---

## Supported Tags & Architectures

| Tag | Base OS | Architectures | Notes |
| :--- | :--- | :--- | :--- |
| `latest` | Ubuntu `26.04` LTS | `linux/amd64`, `linux/arm64`, `linux/arm/v7` | Multi-arch Bash & workflow QA toolchain |

---

## What's Included

- **Shell Testing & Coverage:** `bats` (`bats-core`, default `CMD ["bats", "test/"]`), BATS helper libraries in `/opt/bats-libs` (`bats-support`, `bats-assert`, `bats-file`, `bats-mock`), and `kcov` (Cobertura XML coverage).
- **Shell Linting & Formatting:** `shellcheck`, `shfmt` (v3).
- **Workflow, YAML & Compose Linters:** `yamllint`, `actionlint` (GitHub Actions), standalone `docker-compose` (for offline `docker-compose config -q` validation).
- **CLI Utilities:** `jq`, `git`, `curl`, `wget`, `nano`, `ca-certificates`, `tzdata`.
- **Container Defaults:** `USER 10001:10001` (`appuser`), `WORKDIR /app`, `HOME=/tmp`, fully compatible with `--network none --read-only` and arbitrary `-u "$(id -u):$(id -g)"`.

---

## Documentation, Source & Support

- **Full Standalone Guide, CI/CD & Compose Recipes:** [English](https://docs-11x.tecnoconsultores.net/qa-11x/docker-images/) · [Español](https://docs-11x.tecnoconsultores.net/es/qa-11x/docker-images/)
- **Docker Troubleshooting (UID/GID, caches & read-only tips):** [docs-11x.tecnoconsultores.net/qa-11x/docker-troubleshooting/](https://docs-11x.tecnoconsultores.net/qa-11x/docker-troubleshooting/)
- **Source Code, Dockerfile & Local Build Guide:** [github.com/sinfallas/base-bash-qa](https://github.com/sinfallas/base-bash-qa)
- **License:** [GPL-2.0-only](https://github.com/sinfallas/base-bash-qa/blob/main/LICENSE) — Copyright (C) 2026 Jesus Palencia (Tecno Consultores)
