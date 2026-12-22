#!/usr/bin/env bats

setup() {
  root="$BATS_TEST_DIRNAME/.."
  cd "$BATS_TEST_TMPDIR" || return 1
  cp "$root/nfpm.yaml" .
  export GITHUB_RUN_NUMBER=42 UPSTREAM_SHA=3237c1496bb7566637d2bacf51c67d8c984d4e56
  mkdir notices
  echo attribution >notices/NOTICE
  echo example >rattle
  chmod +x rattle
  tar -czf rattle-linux-x86_64.tar.gz rattle notices
}

@test "package the original archive and both Linux formats" {
  "$root/scripts/package.sh"
  cmp rattle-linux-x86_64.tar.gz dist/rattle-linux-x86_64.tar.gz
  [ -s dist/rattle_0.0.42-1.git3237c1496bb7_amd64.deb ]
  [ -s dist/rattle-0.0.42-1.git3237c1496bb7.x86_64.rpm ]
}

@test "missing notices prevent packaging" {
  tar -czf rattle-linux-x86_64.tar.gz rattle
  run "$root/scripts/package.sh"
  [ "$status" -ne 0 ]
  [ ! -e dist ]
}

@test "rejects an invalid upstream revision" {
  export UPSTREAM_SHA=not-a-commit
  run "$root/scripts/package.sh"
  [ "$status" -ne 0 ]
  [[ "$output" == *"40-character commit SHA"* ]]
}

@test "preserves an existing output directory" {
  mkdir -p dist
  touch dist/keep
  run "$root/scripts/package.sh"
  [ "$status" -ne 0 ]
  [ -e dist/keep ]
}
