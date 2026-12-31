# Changelog

All notable changes to `sinfallas/base-bash-qa` are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] - 2026-12-31

### Added
- Added standalone Docker Hub overview (`DOCKERHUB.md`).

### Security
- Pruned unused Canonical `/usr/bin/pebble` binary embedded in `ubuntu:26.04` (Go `1.27.3`) to prevent 6 `HIGH` Go stdlib CVEs (`CVE-2026-97044`..`97053`).

### Changed
- Bumped `X_NET_PATCH` to `v0.65.0` when building `docker-compose`.
- Migrated legacy `changelog` to Keep a Changelog format (`CHANGELOG.md`).

### Fixed
- Filtered out `rc`/`alpha`/`beta` prerelease tags when resolving `bats-support`, `bats-assert`, `bats-file`, `shfmt`, and `actionlint` in `Dockerfile`.
- Pinned `grayhemp/bats-mock` to commit `48fce74482a4d2bb879b904ccab31b6bc98e3224` instead of unpinned `HEAD`.
- Added `timestamp()` fallback for `BUILD_DATE` in `docker-bake.hcl`.
- Restored executable mode (`+x`) on `build.sh` and `example/src/math_utils.sh`.

## [2026-12-02]

### Added
- Added `docker-bake.hcl`, `example/` BATS/ShellCheck/yamllint/actionlint/docker-compose validation suite (with negative fixtures), local Trivy `HIGH,CRITICAL = 0` gate, and dual README documentation.

### Fixed
- Fixed cross-compilation of `shfmt` per `TARGETARCH` (`amd64`, `arm64`, `arm/v7`).

## [2026-09-25]

### Added
- Initial release of `sinfallas/base-bash-qa` non-root Ubuntu Bash & DevOps QA runner.
