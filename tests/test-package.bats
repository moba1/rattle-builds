#!/usr/bin/env bats

setup() {
  root="$BATS_TEST_DIRNAME/.."
  bin="$BATS_TEST_TMPDIR/bin"
  dist="$BATS_TEST_TMPDIR/dist"
  install_root="$BATS_TEST_TMPDIR/root"
  log="$BATS_TEST_TMPDIR/commands.log"
  mkdir -p "$bin" "$dist" "$install_root/usr/bin"
  export RATTLE_DIST_DIR="$dist"
  export RATTLE_INSTALL_ROOT="$install_root"
  export TEST_COMMAND_LOG="$log"
  export TEST_INSTALL_ROOT="$install_root"
  export PATH="$bin:$PATH"
  printf 'synthetic-rattle\n' >"$install_root/usr/bin/rattle"
  printf 'notice\n' >"$install_root/usr/share-doc-placeholder"
  mkdir -p "$install_root/usr/share/doc/rattle/notices"
  cp "$install_root/usr/share-doc-placeholder" "$install_root/usr/share/doc/rattle/copyright"
  cp "$install_root/usr/share-doc-placeholder" "$install_root/usr/share/doc/rattle/notices/NOTICE"
  printf 'deb\n' >"$dist/test.deb"
  printf 'rpm\n' >"$dist/test.rpm"
  tar -czf "$dist/rattle-linux-x86_64.tar.gz" -C "$install_root/usr/bin" rattle

  cat >"$bin/dpkg" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf 'dpkg %s\n' "$*" >>"$TEST_COMMAND_LOG"
if [[ $1 == -r ]]; then rm "$TEST_INSTALL_ROOT/usr/bin/rattle"; fi
MOCK
  cat >"$bin/rpm" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf 'rpm %s\n' "$*" >>"$TEST_COMMAND_LOG"
if [[ $1 == -e ]]; then rm "$TEST_INSTALL_ROOT/usr/bin/rattle"; fi
MOCK
  cat >"$bin/rattle" <<'MOCK'
#!/usr/bin/env bash
exit 0
MOCK
  chmod +x "$bin"/*
}

@test "installs verifies and removes a deb package" {
  run "$root/scripts/test-package.sh" deb dpkg rpm rattle
  [ "$status" -eq 0 ]
  grep -Fx "dpkg -i $dist/test.deb" "$log"
  grep -Fx 'dpkg -r rattle' "$log"
}

@test "installs verifies and removes an rpm package" {
  run "$root/scripts/test-package.sh" rpm dpkg rpm rattle
  [ "$status" -eq 0 ]
  grep -Fx "rpm -i --nosignature $dist/test.rpm" "$log"
  grep -Fx 'rpm -e rattle' "$log"
}

@test "stops when package installation fails" {
  cat >"$bin/dpkg" <<'MOCK'
#!/usr/bin/env bash
exit 1
MOCK
  run "$root/scripts/test-package.sh" deb dpkg rpm rattle
  [ "$status" -eq 1 ]
  run grep -q 'dpkg -r rattle' "$log"
  [ "$status" -ne 0 ]
}

@test "rejects an unsupported package format" {
  run "$root/scripts/test-package.sh" apk dpkg rpm rattle
  [ "$status" -eq 2 ]
}
