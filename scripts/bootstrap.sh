#!/usr/bin/env bash
set -euo pipefail

# Adapt the upstream driver without changing its compiler flags or comparison.
# Parameters
#   $1 selects prepare, finish or notices. Reads bootstrap.sh in the upstream directory.
# Returns
#   Writes the selected driver to stdout.
# Errors
#   Fails if the expected stage boundaries are missing, repeated or reordered.
write_bootstrap_driver() {
  awk -v phase="$1" '
    /^  compile_with_antt build\/stage1\/bootstrap$/ {
      builds++
      if (phase == "finish") {
        print "  install -m 755 -- \"$STAGE_ONE\" build/stage1/bootstrap"
        next
      }
    }
    /^echo "Stage 2"$/ {
      if (builds != 1) exit 1
      boundaries++
      if (phase == "prepare") print "exit 0"
    }
    { print }
    END { if (builds != 1 || boundaries != 1) exit 1 }
  ' bootstrap.sh
}

# Reuse AnTT's lockfile so Cargo can resolve yanked crates during metadata queries.
# Parameters
#   None. Reads bootstrap/notices.sh in the Rattle directory.
# Returns
#   Writes the adjusted script to stdout.
# Errors
#   Fails if the metadata command is missing or ambiguous.
write_notices_driver() {
  awk '
    /^  manifest=\$\(cargo metadata / {
      matches++
      print "  install -m 644 Cargo.lock \"$work/fetch/Cargo.lock\""
    }
    { print }
    END { if (matches != 1) exit 1 }
  ' bootstrap/notices.sh
}

# Run the selected upstream script from its original directory.
# Parameters
#   $1 is prepare, finish or notices, $2 is the Rattle directory.
#   $3 is the downloaded stage 1 executable for finish only.
# Returns
#   Produces build/stage1/bootstrap, build/rattle or build/notices.
# Errors
#   Rejects missing inputs and propagates upstream failures.
main() {
  local writer=write_bootstrap_driver template=./split-bootstrap.XXXXXXXX
  case "${1:-}" in
  notices)
    [[ $# == 2 ]] || return 2
    writer=write_notices_driver
    template=bootstrap/locked-notices.XXXXXXXX
    ;;
  prepare) [[ $# == 2 ]] || return 2 ;;
  finish)
    [[ $# == 3 && -f $3 && ! -L $3 ]] || return 2
    STAGE_ONE=$(realpath "$3")
    export STAGE_ONE
    ;;
  *) return 2 ;;
  esac

  cd "$2"
  driver=$(mktemp "$template")
  trap 'rm -f -- "$driver"' EXIT
  if ! "$writer" "$1" >"$driver"; then
    echo "Unsupported upstream script for $1" >&2
    return 1
  fi
  bash "$driver"
}

main "$@"
