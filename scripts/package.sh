#!/usr/bin/env bash
set -euo pipefail

readonly archive_name=rattle-linux-x86_64.tar.gz
readonly repository_root=$PWD
work_dir=

# Remove the temporary package workspace.
# Parameters
#   None.
# Returns
#   None.
# Errors
#   Reports rm failures and may change the exit status.
cleanup() {
  if [[ -n $work_dir ]]; then
    rm -rf -- "$work_dir"
  fi
}

# Print an error and stop the packaging task.
# Parameters
#   $1 is the error message.
# Returns
#   None. Writes the message to stderr.
# Errors
#   Exits the script with status 1.
fail() {
  printf 'error: %s\n' "$1" >&2
  exit 1
}

# Check the workflow inputs and required archive.
# Parameters
#   None. Reads GITHUB_RUN_NUMBER and UPSTREAM_SHA from the environment.
# Returns
#   None.
# Errors
#   Calls fail when an input is missing or invalid, the archive is absent,
#   or the output directory already exists.
validate_inputs() {
  [[ -n ${GITHUB_RUN_NUMBER:-} ]] || fail 'GITHUB_RUN_NUMBER is required'
  [[ ${UPSTREAM_SHA:-} =~ ^[[:xdigit:]]{40}$ ]] ||
    fail 'UPSTREAM_SHA must be a 40-character commit SHA'
  [[ -f $repository_root/$archive_name ]] ||
    fail "archive not found: $repository_root/$archive_name"
  [[ ! -e $repository_root/dist ]] ||
    fail "output directory already exists: $repository_root/dist"
}

# Extract the archive and prepare package metadata.
# Parameters
#   None. Uses repository_root, archive_name, and work_dir.
# Returns
#   Writes extracted files and copyright text under work_dir/package.
# Errors
#   Extraction, file access, or notice validation failure stops the script.
prepare_package_files() {
  local file
  mkdir "$work_dir/package"
  tar -xzf "$repository_root/$archive_name" -C "$work_dir/package"
  [[ -x $work_dir/package/rattle ]] ||
    fail 'archive does not contain an executable rattle'
  [[ -d $work_dir/package/notices ]] ||
    fail 'archive does not contain notices'

  while IFS= read -r -d '' file; do
    printf '\n=== %s ===\n' "${file#"$work_dir/package/notices/"}"
    cat "$file"
  done < <(find "$work_dir/package/notices" -type f -print0 | LC_ALL=C sort -z) \
    >"$work_dir/package/copyright"
}

# Build deb and rpm packages in the temporary workspace.
# Parameters
#   None. Uses UPSTREAM_SHA, repository_root, and work_dir.
# Returns
#   Writes deb, rpm, and source archive under work_dir/dist.
# Errors
#   Copy or nFPM failure stops the script.
build_packages() {
  local format
  export UPSTREAM_SHORT=${UPSTREAM_SHA:0:12}
  mkdir "$work_dir/dist"
  cd "$work_dir"
  cp -- "$repository_root/$archive_name" "$work_dir/dist/"
  for format in deb rpm; do
    nfpm package \
      --config "$repository_root/nfpm.yaml" \
      --packager "$format" \
      --target "$work_dir/dist/"
  done
}

# Run the packaging steps and publish their output directory.
# Parameters
#   None.
# Returns
#   Creates dist/ in repository_root.
# Errors
#   Propagates validation, extraction, packaging, and move failures.
main() {
  validate_inputs
  work_dir=$(mktemp -d)
  trap cleanup EXIT
  prepare_package_files
  build_packages
  mv -- "$work_dir/dist" "$repository_root/dist"
}

main "$@"
