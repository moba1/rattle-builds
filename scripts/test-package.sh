#!/usr/bin/env bash
set -euo pipefail

readonly package_format=${1:-}
: "${RATTLE_DIST_DIR:?Set RATTLE_DIST_DIR to the mounted package directory}"
: "${RATTLE_INSTALL_ROOT:?Set RATTLE_INSTALL_ROOT to the package installation root}"
readonly dist_dir=$RATTLE_DIST_DIR
readonly install_root=$RATTLE_INSTALL_ROOT
readonly dpkg_command=${2:-dpkg}
readonly rpm_command=${3:-rpm}
readonly rattle_command=${4:-rattle}

fail() {
  printf 'error: %s\n' "$1" >&2
  exit 2
}

install_package() {
  case "$package_format" in
  deb)
    "$dpkg_command" -i "$dist_dir"/*.deb
    test -s "$install_root/usr/share/doc/rattle/copyright"
    ;;
  rpm)
    "$rpm_command" -i --nosignature "$dist_dir"/*.rpm
    test -s "$install_root/usr/share/doc/rattle/notices/NOTICE"
    ;;
  *)
    fail 'usage: test-package.sh deb|rpm [dpkg] [rpm] [rattle]'
    ;;
  esac
}

verify_installed_package() {
  local expected_digest
  expected_digest=$(tar -xOzf "$dist_dir/rattle-linux-x86_64.tar.gz" rattle | sha256sum)
  printf '%s  %s\n' "${expected_digest%% *}" "$install_root/usr/bin/rattle" |
    sha256sum -c -
  "$rattle_command" --help >/dev/null
}

remove_package() {
  case "$package_format" in
  deb) "$dpkg_command" -r rattle ;;
  rpm) "$rpm_command" -e rattle ;;
  esac
  test ! -e "$install_root/usr/bin/rattle"
}

main() {
  install_package
  verify_installed_package
  remove_package
}

main "$@"
