#!/usr/bin/env bash
set -euo pipefail

# Adapt the upstream driver without changing its compiler flags or comparison.
# Parameters
#   $1 selects prepare or finish. Reads bootstrap.sh in the upstream directory.
# Returns
#   Writes the selected driver to stdout.
# Errors
#   Fails if the expected stage boundaries are missing, repeated or reordered.
write_driver() {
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

# Run one part of the upstream bootstrap in a fresh checkout.
# Parameters
#   $1 is prepare or finish, $2 is the Rattle directory.
#   $3 is the downloaded stage 1 executable for finish only.
# Returns
#   Produces build/stage1/bootstrap or build/rattle.
# Errors
#   Rejects missing inputs and propagates upstream failures.
main() {
  case "${1:-}" in
  prepare) [[ $# == 2 ]] || return 2 ;;
  finish)
    [[ $# == 3 && -f $3 && ! -L $3 ]] || return 2
    STAGE_ONE=$(realpath "$3")
    export STAGE_ONE
    ;;
  *) return 2 ;;
  esac

  cd "$2"
  driver=$(mktemp ./split-bootstrap.XXXXXXXX)
  trap 'rm -f -- "$driver"' EXIT
  if ! write_driver "$1" >"$driver"; then
    echo 'Unsupported upstream bootstrap.sh stage boundaries' >&2
    return 1
  fi
  bash "$driver"
}

main "$@"
