#!/usr/bin/env bats

setup() {
  root=$BATS_TEST_TMPDIR
  cat >"$root/bootstrap.sh" <<'SCRIPT'
set -eu
mkdir -p build/stage1
if [[ -n ${1:-} ]]; then
  exit 2
else
  compile_with_antt() {
    echo compiler >"$1"
    chmod +x "$1"
    touch compiled
  }
  compile_with_antt build/stage1/bootstrap
fi
echo "Stage 2"
test -x build/stage1/bootstrap
grep -qx original build/stage1/bootstrap
exit "${COMPARE_STATUS:-0}"
SCRIPT
  echo original >"$root/download"
}

@test "prepare builds stage 1 without starting stage 2" {
  run scripts/bootstrap.sh prepare "$root"
  [ "$status" -eq 0 ]
  [ -x "$root/build/stage1/bootstrap" ]
  [ -f "$root/compiled" ]
  [[ "$output" != *"Stage 2"* ]]
}

@test "finish restores executable permissions without recompiling stage 1" {
  run scripts/bootstrap.sh finish "$root" "$root/download"
  [ "$status" -eq 0 ]
  [ ! -f "$root/compiled" ]
  [[ "$output" == *"Stage 2"* ]]
}

@test "finish propagates an upstream comparison failure" {
  COMPARE_STATUS=7 run scripts/bootstrap.sh finish "$root" "$root/download"
  [ "$status" -eq 7 ]
}

@test "finish rejects a missing stage 1 compiler" {
  run scripts/bootstrap.sh finish "$root" "$root/missing"
  [ "$status" -eq 2 ]
}

@test "prepare rejects changed stage boundaries before executing upstream" {
  sed -i '/^echo "Stage 2"/d' "$root/bootstrap.sh"
  run scripts/bootstrap.sh prepare "$root"
  [ "$status" -eq 1 ]
  [ ! -f "$root/compiled" ]
}
