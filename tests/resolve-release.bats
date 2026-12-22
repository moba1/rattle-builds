#!/usr/bin/env bats

setup() {
  test_root=$(mktemp -d)
  output_file="$test_root/output"
  summary_file="$test_root/summary"
  command_log="$test_root/commands"

  cat >"$test_root/gh" <<'SCRIPT'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$COMMAND_LOG"
if [[ $2 == repos/*/commits/* ]]; then
  [[ ${COMMIT_STATUS:-0} -eq 0 ]] || exit "$COMMIT_STATUS"
  printf '%s\n' "${UPSTREAM_SHA:-0123456789abcdef0123456789abcdef01234567}"
elif [[ $2 == graphql ]]; then
  [[ ${RELEASE_STATUS:-0} -eq 0 ]] || exit "$RELEASE_STATUS"
  printf '%s\n' "${RELEASE_DRAFT:-missing}"
else
  exit 2
fi
SCRIPT
  chmod +x "$test_root/gh"

  export GH_BIN="$test_root/gh"
  export UPSTREAM_REPOSITORY=anthropics/rattle
  export UPSTREAM_REF=HEAD
  export TARGET_REPOSITORY=moba1/rattle-builds
  export GITHUB_OUTPUT="$output_file"
  export GITHUB_STEP_SUMMARY="$summary_file"
  export COMMAND_LOG="$command_log"
  : >"$output_file"
  : >"$summary_file"
}

teardown() {
  rm -rf "$test_root"
}

@test "requests a build and package when no release exists" {
  run bash scripts/resolve-release.sh

  [ "$status" -eq 0 ]
  grep -qx 'sha=0123456789abcdef0123456789abcdef01234567' "$output_file"
  grep -qx 'tag=v0.0.0-0123456789abcdef0123456789abcdef01234567' "$output_file"
  grep -qx 'needed=true' "$output_file"
  grep -Fq "release(tagName: \$tag)" "$command_log"
}

@test "skips a published release for the same upstream commit" {
  RELEASE_DRAFT=false run bash scripts/resolve-release.sh

  [ "$status" -eq 0 ]
  grep -qx 'sha=0123456789abcdef0123456789abcdef01234567' "$output_file"
  grep -qx 'tag=v0.0.0-0123456789abcdef0123456789abcdef01234567' "$output_file"
  run ! grep -q '^needed=' "$output_file"
  grep -q 'already exists for this upstream commit' "$summary_file"
}

@test "retries an existing draft release" {
  RELEASE_DRAFT=true run bash scripts/resolve-release.sh

  [ "$status" -eq 0 ]
  grep -qx 'needed=true' "$output_file"
}

@test "fails if the upstream commit lookup fails" {
  COMMIT_STATUS=1 run bash scripts/resolve-release.sh

  [ "$status" -eq 1 ]
  [[ "$output" == *'could not read the upstream commit'* ]]
}

@test "fails if the release lookup fails" {
  RELEASE_STATUS=1 run bash scripts/resolve-release.sh

  [ "$status" -eq 1 ]
  [[ "$output" == *'could not check the GitHub Release'* ]]
}

@test "rejects an invalid upstream SHA" {
  UPSTREAM_SHA=bad run bash scripts/resolve-release.sh

  [ "$status" -eq 1 ]
  [[ "$output" == *'upstream returned an invalid commit SHA'* ]]
}
