#!/usr/bin/env bats
# SPDX-License-Identifier: GPL-2.0-only

setup() {
  load '/opt/bats-libs/bats-support/load.bash'
  load '/opt/bats-libs/bats-assert/load.bash'
  load '/opt/bats-libs/bats-file/load.bash'
  load '/opt/bats-libs/bats-mock/load.bash'
  # shellcheck source=../src/math_utils.sh
  source "${BATS_TEST_DIRNAME}/../src/math_utils.sh"
  WORK_TMP="$(mktemp -d /tmp/base-bash-qa-smoke.XXXXXX)"
}

teardown() {
  rm -rf "${WORK_TMP:-}"
}

@test "add_numbers sums positive and negative integers" {
  run add_numbers 17 25
  assert_success
  assert_output "42"

  run add_numbers -5 5
  assert_success
  assert_output "0"
}

@test "format_summary_json emits valid JSON via jq and writes to /tmp (bats-file)" {
  run format_summary_json "qa11x" 42
  assert_success
  assert_output '{"label":"qa11x","total":42}'

  local report="${WORK_TMP}/summary.json"
  printf '%s\n' "$output" >"$report"
  assert_file_exists "$report"
  assert_file_not_empty "$report"
}

@test "get_remote_tag uses mocked curl offline via bats-mock" {
  local mock_curl
  mock_curl="$(mock_create)"
  mock_set_output "$mock_curl" "v3.14.0"
  CURL_BIN="$mock_curl" run get_remote_tag "https://example.invalid/tag"
  assert_success
  assert_output "v3.14.0"
  assert_equal "$(mock_get_call_num "$mock_curl")" "1"
  assert_equal "$(mock_get_call_args "$mock_curl")" "-fsSL https://example.invalid/tag"
}

@test "math_utils.sh executes cleanly as CLI entrypoint" {
  run bash "${BATS_TEST_DIRNAME}/../src/math_utils.sh" 10 32
  assert_success
  assert_output '{"label":"sum","total":42}'
}
