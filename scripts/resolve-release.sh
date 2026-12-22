#!/usr/bin/env bash
set -euo pipefail

gh_bin=${GH_BIN:-gh}
upstream_repository=${UPSTREAM_REPOSITORY:-}
upstream_ref=${UPSTREAM_REF:-}
target_repository=${TARGET_REPOSITORY:-}
output_file=${GITHUB_OUTPUT:-}
summary_file=${GITHUB_STEP_SUMMARY:-}

# Check the release lookup inputs.
# Parameters
#   None. Reads repository names and GitHub output paths from the environment.
# Returns
#   None.
# Errors
#   Exits with status 1 when a required value is missing.
validate_inputs() {
  [[ -n $upstream_repository ]] || fail 'UPSTREAM_REPOSITORY is required'
  [[ -n $upstream_ref ]] || fail 'UPSTREAM_REF is required'
  [[ -n $target_repository ]] || fail 'TARGET_REPOSITORY is required'
  [[ -n $output_file ]] || fail 'GITHUB_OUTPUT is required'
  [[ -n $summary_file ]] || fail 'GITHUB_STEP_SUMMARY is required'
}

# Print an error and stop the lookup.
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

# Read upstream HEAD and determine whether its release is already published.
# Parameters
#   None. Uses repositories and output paths from the environment.
# Returns
#   Writes sha, tag, and needed values to GITHUB_OUTPUT.
# Errors
#   Exits when GitHub API calls fail or the upstream SHA is invalid.
resolve_release() {
  local sha tag owner name state
  sha=$("$gh_bin" api "repos/$upstream_repository/commits/$upstream_ref" --jq .sha) ||
    fail 'could not read the upstream commit'
  [[ $sha =~ ^[0-9a-f]{40}$ ]] || fail 'upstream returned an invalid commit SHA'

  tag="v0.0.0-$sha"
  owner=${target_repository%%/*}
  name=${target_repository#*/}
  state=$("$gh_bin" api graphql \
    -f "query=query(\$owner: String!, \$name: String!, \$tag: String!) { repository(owner: \$owner, name: \$name) { release(tagName: \$tag) { isDraft } } }" \
    -F "owner=$owner" \
    -F "name=$name" \
    -F "tag=$tag" \
    --jq 'if .data.repository.release == null then "missing" else (.data.repository.release.isDraft | tostring) end') ||
    fail 'could not check the GitHub Release'

  printf 'sha=%s\ntag=%s\n' "$sha" "$tag" >>"$output_file"
  printf '[Upstream commit](https://github.com/%s/commit/%s)\n' "$upstream_repository" "$sha" >>"$summary_file"
  if [[ $state == false ]]; then
    printf 'A published release already exists for this upstream commit. Skipping build and packaging.\n' >>"$summary_file"
    return
  fi
  printf 'needed=true\n' >>"$output_file"
}

# Validate inputs and resolve the release state.
# Parameters
#   None.
# Returns
#   Writes the workflow outputs and summary.
# Errors
#   Propagates validation and GitHub API failures.
main() {
  validate_inputs
  resolve_release
}

main "$@"
