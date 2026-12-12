#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Jesus Palencia <sinfallas@gmail.com> (Creado en Tecno Consultores)

set -euo pipefail

add_numbers() {
  local a="${1:?missing first operand}"
  local b="${2:?missing second operand}"
  printf '%d\n' "$((a + b))"
}

format_summary_json() {
  local label="${1:?missing label}"
  local total="${2:?missing total}"
  jq -cn --arg label "$label" --argjson total "$total" '{label: $label, total: $total}'
}

get_remote_tag() {
  "${CURL_BIN:-curl}" -fsSL "$1"
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  sum="$(add_numbers "${1:-2}" "${2:-3}")"
  format_summary_json "sum" "$sum"
fi
