#!/usr/bin/env bats

setup() {
  cp Taskfile.yml "$BATS_TEST_TMPDIR/"
  ln -s "$PWD/scripts" "$BATS_TEST_TMPDIR/scripts"
  cd "$BATS_TEST_TMPDIR" || return 1
  root=$BATS_TEST_TMPDIR/upstream
  mkdir -p "$root/rattle/bootstrap" "$root/antt"
  echo license >"$root/LICENSE"
  echo notice >"$root/NOTICE"
  echo locked >"$root/antt/Cargo.lock"
  driver=$root/rattle/bootstrap/notices.sh
  cat >"$driver" <<'SCRIPT'
set -eu
cd "$(dirname "$0")/.."
mkdir -p build/notices
touch build/rattle
work=$PWD/build
mkdir "$work/fetch"
cd ../antt
cargo() {
  cmp Cargo.lock "$work/fetch/Cargo.lock" || return 1
  echo dependency
}
copy_crate() {
  manifest=$(cargo metadata --quiet)
  echo "$manifest" >"$work/notices/dependency"
}
copy_crate
SCRIPT
}

@test "uses the lockfile and includes upstream and dependency notices" {
  task archive
  tar -xzf rattle-linux-x86_64.tar.gz
  test -f rattle
  notices=$PWD/notices
  cmp "$root/LICENSE" "$notices/LICENSE"
  cmp "$root/NOTICE" "$notices/NOTICE"
  grep -qx dependency "$notices/dependency"
  [ -z "$(find "$root/rattle/bootstrap" -name 'locked-notices.*')" ]
}

@test "rejects a missing metadata command before executing the driver" {
  sed -i '/manifest=/d' "$driver"
  run scripts/bootstrap.sh notices "$root/rattle"
  [ "$status" -eq 1 ]
  [ ! -d "$root/rattle/build" ]
}

@test "rejects ambiguous metadata commands" {
  sed -i '/manifest=/p' "$driver"
  run scripts/bootstrap.sh notices "$root/rattle"
  [ "$status" -eq 1 ]
  [ ! -d "$root/rattle/build" ]
}

@test "propagates notice collection errors" {
  echo 'exit 7' >>"$driver"
  run scripts/bootstrap.sh notices "$root/rattle"
  [ "$status" -eq 7 ]
  [ ! -e "$root/rattle/build/notices/LICENSE" ]
}

@test "fails if an upstream document is missing" {
  rm "$root/NOTICE"
  run task archive
  [ "$status" -ne 0 ]
}
