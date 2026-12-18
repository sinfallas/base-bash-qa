#!/usr/bin/env bash
# Made by Sinfallas <sinfallas@gmail.com>
# Licence: GPL-2.0-only

set -euo pipefail

if [[ "$EUID" -eq 0 ]]; then
  printf '\033[0;31mERROR: NO debe ejecutarse como root.\033[0m\n' >&2
  exit 1
fi

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

readonly IMAGE_NAME="sinfallas/base-bash-qa"
readonly BUILDER_NAME="container-builder"
readonly PLATFORMS="linux/arm64,linux/arm/v7,linux/amd64"
readonly BAKE_FILE="${SCRIPT_DIR}/docker-bake.hcl"
readonly TRIVY_IMAGE="aquasec/trivy:0.76.2@sha256:8f6bb947dbc528902e11f2f5be52f7b519f6a39d5d148f41166f2040499768fb"
readonly TRIVY_DB_REPOS="public.ecr.aws/aquasecurity/trivy-db:2,ghcr.io/aquasecurity/trivy-db:2,mirror.gcr.io/aquasec/trivy-db:2"
readonly TRIVY_JAVA_DB_REPOS="public.ecr.aws/aquasecurity/trivy-java-db:1,ghcr.io/aquasecurity/trivy-java-db:1,mirror.gcr.io/aquasec/trivy-java-db:1"

LOCAL_ONLY=0
VALIDATE_ONLY=0
ARM64_CHECK=0
PRINT_ONLY=0
CHECK_ONLY=0
BAKE_JOBS="${BAKE_JOBS:-2}"

usage() {
  printf 'Uso: %s [opciones]\n' "${BASH_SOURCE[0]}"
  printf '  --local          Compila en plataforma local, valida example/ + Trivy y etiqueta :latest local sin publicar.\n'
  printf '  --validate-only  Compila y valida example/ + Trivy sin etiquetar :latest ni publicar.\n'
  printf '  --arm64-check    Compila y valida linux/arm64 (verifica shfmt ELF/QEMU y example/) sin publicar.\n'
  printf '  --print          Muestra el plan resuelto de docker buildx bake y sale.\n'
  printf '  --check          Ejecuta docker buildx bake --check y trivy config sobre Dockerfile.\n'
  printf '  -j, --jobs N     Concurrencia máxima de Bake (actual: %s).\n' "$BAKE_JOBS"
  printf '  -h, --help       Muestra esta ayuda.\n'
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --local)
      LOCAL_ONLY=1
      shift
      ;;
    --validate-only)
      VALIDATE_ONLY=1
      shift
      ;;
    --arm64-check)
      ARM64_CHECK=1
      shift
      ;;
    --print)
      PRINT_ONLY=1
      shift
      ;;
    --check)
      CHECK_ONLY=1
      shift
      ;;
    -j | --jobs)
      if [[ $# -lt 2 || ! "$2" =~ ^[1-9][0-9]*$ ]]; then
        printf '\033[0;31mERROR: --jobs requiere un entero positivo.\033[0m\n' >&2
        exit 1
      fi
      BAKE_JOBS="$2"
      shift 2
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    *)
      printf '\033[0;31mERROR: Opción desconocida: %s\033[0m\n' "$1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

readonly LOCAL_ONLY VALIDATE_ONLY ARM64_CHECK PRINT_ONLY CHECK_ONLY BAKE_JOBS

case "$(uname -m)" in
  x86_64 | amd64)
    HOST_PLATFORM="linux/amd64"
    ;;
  aarch64 | arm64)
    HOST_PLATFORM="linux/arm64"
    ;;
  *)
    printf '\033[0;31mERROR: Arquitectura de host no soportada: %s.\033[0m\n' "$(uname -m)" >&2
    exit 1
    ;;
esac
readonly HOST_PLATFORM

CREATED_BUILDER=0
limpiar_recursos_temporales() {
  docker image rm -f "${IMAGE_NAME}:validate" "${IMAGE_NAME}:validate-arm64" >/dev/null 2>&1 || true
  if [[ "$CREATED_BUILDER" -eq 1 ]]; then
    docker buildx rm -f "$BUILDER_NAME" >/dev/null 2>&1 || true
    CREATED_BUILDER=0
  fi
}
trap limpiar_recursos_temporales EXIT

if ! docker info >/dev/null 2>&1; then
  printf '\033[0;31mERROR: El demonio de Docker no está disponible o el usuario no tiene permisos.\033[0m\n' >&2
  exit 1
fi

if ! docker buildx version >/dev/null 2>&1; then
  printf '\033[0;31mERROR: docker buildx no está disponible.\033[0m\n' >&2
  exit 1
fi

if [[ ! -f "${SCRIPT_DIR}/Dockerfile" || ! -f "$BAKE_FILE" ]]; then
  printf '\033[0;31mERROR: Faltan Dockerfile o docker-bake.hcl en %s.\033[0m\n' "$SCRIPT_DIR" >&2
  exit 1
fi

if [[ ! -f "${SCRIPT_DIR}/example/test/math_utils.bats" ]]; then
  printf '\033[0;31mERROR: Falta proyecto de validación en %s/example.\033[0m\n' "$SCRIPT_DIR" >&2
  exit 1
fi

CURRENT_DATE="$(date -u +'%Y-%m-%dT%H:%M:%SZ')"
readonly CURRENT_DATE

auditar_trivy_config() {
  printf '\033[1;33m==> Auditando Dockerfile con Trivy config...\033[0m\n'
  docker run --rm --restart=no --network none \
    -v "${SCRIPT_DIR}:/src:ro" \
    "$TRIVY_IMAGE" config \
    --file-patterns 'dockerfile:^Dockerfile.*$' \
    --severity HIGH,CRITICAL \
    --exit-code 1 \
    /src
}

if [[ "$PRINT_ONLY" -eq 1 ]]; then
  env IMAGE_NAME="$IMAGE_NAME" BUILD_DATE="$CURRENT_DATE" HOST_PLATFORM="$HOST_PLATFORM" PLATFORMS="$PLATFORMS" \
    docker buildx bake --file "$BAKE_FILE" --print validate validate-arm64 release
  exit 0
fi

if [[ "$CHECK_ONLY" -eq 1 ]]; then
  env IMAGE_NAME="$IMAGE_NAME" BUILD_DATE="$CURRENT_DATE" HOST_PLATFORM="$HOST_PLATFORM" PLATFORMS="$PLATFORMS" \
    docker buildx bake --file "$BAKE_FILE" --check validate release
  auditar_trivy_config
  exit 0
fi

asegurar_builder() {
  local platforms_info
  if ! docker buildx inspect "$BUILDER_NAME" >/dev/null 2>&1; then
    docker buildx create --name "$BUILDER_NAME" --driver docker-container --bootstrap >/dev/null
    CREATED_BUILDER=1
  fi
  platforms_info="$(docker buildx inspect --bootstrap "$BUILDER_NAME")"
  if [[ "$platforms_info" != *"linux/arm64"* || "$platforms_info" != *"linux/amd64"* ]]; then
    docker run --privileged --rm tonistiigi/binfmt --install all
    docker buildx inspect --bootstrap "$BUILDER_NAME" >/dev/null
  fi
}

validar_imagen() {
  local test_tag="$1"
  local expected_arch="${2:-}"
  local host_uid host_gid source_label
  host_uid="$(id -u)"
  host_gid="$(id -g)"

  printf '\033[1;33m==> Validando %s (UID 10001, read-only, --network none, example/ + negativos)...\033[0m\n' "$test_tag"
  source_label="$(docker image inspect --format '{{index .Config.Labels "org.opencontainers.image.source"}}' "$test_tag")"
  if [[ "$source_label" != "https://github.com/sinfallas/base-bash-qa" ]]; then
    printf '\033[0;31mERROR: Label oci.source inesperado: %s\033[0m\n' "$source_label" >&2
    exit 1
  fi

  docker run --rm --restart=no --network none --read-only \
    --tmpfs /tmp:rw,exec,nosuid,nodev \
    -e "EXPECTED_ARCH=${expected_arch}" \
    "$test_tag" bash -euo pipefail -c '
      [[ "$(id -u)" -eq 10001 ]]
      if [[ -n "${EXPECTED_ARCH}" ]]; then
        [[ "$(uname -m)" == "${EXPECTED_ARCH}" ]]
      fi
      bats --version >/dev/null
      shellcheck --version >/dev/null
      shfmt --version >/dev/null
      kcov --version >/dev/null
      yamllint --version >/dev/null
      actionlint --version >/dev/null
      docker-compose version --short >/dev/null
      jq --version >/dev/null
    '

  docker run --rm --restart=no --network none --read-only \
    --tmpfs /tmp:rw,exec,nosuid,nodev \
    -u "${host_uid}:${host_gid}" \
    -e HOME=/tmp \
    -v "${SCRIPT_DIR}/example:/src:ro" \
    "$test_tag" bash -euo pipefail -c '
      cp -a /src/. /tmp/work
      cd /tmp/work
      shellcheck -S warning src/math_utils.sh
      shfmt -d -i 2 -ci src/math_utils.sh
      bats test/math_utils.bats
      yamllint -d relaxed configs/valid.yml configs/workflow_valid.yml configs/docker-compose.valid.yml
      actionlint configs/workflow_valid.yml
      docker-compose -f configs/docker-compose.valid.yml config -q
      if shellcheck -S warning test/negative_fixtures/bad_shell.sh >/dev/null 2>&1; then
        echo "ERROR: shellcheck no falló con bad_shell.sh" >&2
        exit 1
      fi
      if shfmt -d -i 2 -ci test/negative_fixtures/unformatted.sh >/dev/null 2>&1; then
        echo "ERROR: shfmt no falló con unformatted.sh" >&2
        exit 1
      fi
      if yamllint -d relaxed test/negative_fixtures/bad_yaml.yml >/dev/null 2>&1; then
        echo "ERROR: yamllint no falló con bad_yaml.yml" >&2
        exit 1
      fi
      if actionlint test/negative_fixtures/bad_workflow.yml >/dev/null 2>&1; then
        echo "ERROR: actionlint no falló con bad_workflow.yml" >&2
        exit 1
      fi
      if docker-compose -f test/negative_fixtures/bad_compose.yml config -q >/dev/null 2>&1; then
        echo "ERROR: docker-compose config no falló con bad_compose.yml" >&2
        exit 1
      fi
    '

  # kcov coverage check (skip kcov under cross-arch QEMU emulation where ptrace is unsupported)
  if [[ -z "$expected_arch" || "$expected_arch" == "$(uname -m)" ]]; then
    if ! docker run --rm --restart=no --network none --read-only \
      --tmpfs /tmp:rw,exec,nosuid,nodev \
      -u "${host_uid}:${host_gid}" \
      -e HOME=/tmp \
      -v "${SCRIPT_DIR}/example:/src:ro" \
      "$test_tag" bash -euo pipefail -c '
        cp -a /src/. /tmp/work
        cd /tmp/work
        kcov --bash-dont-parse-binary-dir --include-path=/tmp/work/src --exclude-pattern=/usr,/opt,/tmp/kcov-out /tmp/kcov-out bats test/math_utils.bats
        cob="$(find /tmp/kcov-out -name cobertura.xml | head -n 1)"
        [[ -s "$cob" ]]
        grep -q "line-rate=\"1" "$cob" || grep -Eq "line-rate=\"0\.9[5-9]" "$cob"
      '; then
      printf '\033[1;33m==> Reintentando kcov con --security-opt seccomp=unconfined...\033[0m\n'
      docker run --rm --restart=no --network none --read-only \
        --security-opt seccomp=unconfined \
        --tmpfs /tmp:rw,exec,nosuid,nodev \
        -u "${host_uid}:${host_gid}" \
        -e HOME=/tmp \
        -v "${SCRIPT_DIR}/example:/src:ro" \
        "$test_tag" bash -euo pipefail -c '
          cp -a /src/. /tmp/work
          cd /tmp/work
          kcov --bash-dont-parse-binary-dir --include-path=/tmp/work/src --exclude-pattern=/usr,/opt,/tmp/kcov-out /tmp/kcov-out bats test/math_utils.bats
          cob="$(find /tmp/kcov-out -name cobertura.xml | head -n 1)"
          [[ -s "$cob" ]]
          grep -q "line-rate=\"1" "$cob" || grep -Eq "line-rate=\"0\.9[5-9]" "$cob"
        '
    fi
  fi

  printf '\033[1;33m==> Auditando %s con Trivy image (HIGH/CRITICAL = 0)...\033[0m\n' "$test_tag"
  docker run --rm --restart=no \
    -v /var/run/docker.sock:/var/run/docker.sock:ro \
    -v qa11x_trivy_cache:/root/.cache/trivy \
    "$TRIVY_IMAGE" image \
    --db-repository "$TRIVY_DB_REPOS" \
    --java-db-repository "$TRIVY_JAVA_DB_REPOS" \
    --severity HIGH,CRITICAL \
    --ignore-unfixed \
    --exit-code 1 \
    "$test_tag"
}

asegurar_builder
auditar_trivy_config

if [[ "$ARM64_CHECK" -eq 1 ]]; then
  printf '\033[1;34m==> [ARM64] Compilando y validando linux/arm64 (incluyendo shfmt ELF)...\033[0m\n'
  env IMAGE_NAME="$IMAGE_NAME" BUILD_DATE="$CURRENT_DATE" HOST_PLATFORM="$HOST_PLATFORM" PLATFORMS="$PLATFORMS" \
    docker buildx bake --builder "$BUILDER_NAME" --file "$BAKE_FILE" validate-arm64
  validar_imagen "${IMAGE_NAME}:validate-arm64" "aarch64"
  printf '\033[1;32m✔ Validación linux/arm64 completada con éxito.\033[0m\n'
  exit 0
fi

printf '\033[1;34m==> [1/3] Compilando %s para %s con docker buildx bake...\033[0m\n' "$IMAGE_NAME" "$HOST_PLATFORM"
env IMAGE_NAME="$IMAGE_NAME" BUILD_DATE="$CURRENT_DATE" HOST_PLATFORM="$HOST_PLATFORM" PLATFORMS="$PLATFORMS" \
  docker buildx bake --builder "$BUILDER_NAME" --file "$BAKE_FILE" validate

printf '\033[1;34m==> [2/3] Validando %s...\033[0m\n' "$IMAGE_NAME"
validar_imagen "${IMAGE_NAME}:validate"

if [[ "$LOCAL_ONLY" -eq 1 ]]; then
  docker tag "${IMAGE_NAME}:validate" "${IMAGE_NAME}:latest"
  printf '\033[1;32m✔ Imagen local certificada y etiquetada como %s:latest.\033[0m\n' "$IMAGE_NAME"
  exit 0
fi

if [[ "$VALIDATE_ONLY" -eq 1 ]]; then
  printf '\033[1;32m✔ Validación local completada (--validate-only).\033[0m\n'
  exit 0
fi

printf '\033[1;34m==> [2.5/3] Validación previa linux/arm64 antes de publicar...\033[0m\n'
env IMAGE_NAME="$IMAGE_NAME" BUILD_DATE="$CURRENT_DATE" HOST_PLATFORM="$HOST_PLATFORM" PLATFORMS="$PLATFORMS" \
  docker buildx bake --builder "$BUILDER_NAME" --file "$BAKE_FILE" validate-arm64
validar_imagen "${IMAGE_NAME}:validate-arm64" "aarch64"

printf '\033[1;34m==> [3/3] Publicando %s multi-arch (%s)...\033[0m\n' "$IMAGE_NAME" "$PLATFORMS"
env IMAGE_NAME="$IMAGE_NAME" BUILD_DATE="$CURRENT_DATE" HOST_PLATFORM="$HOST_PLATFORM" PLATFORMS="$PLATFORMS" \
  docker buildx bake --builder "$BUILDER_NAME" --file "$BAKE_FILE" --push release

printf '\033[1;32mfinalizado...\033[0m\n'
exit 0
