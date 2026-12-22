#!/usr/bin/env bash
set -euo pipefail

# Create a local tag or verify its existing target without moving it.
# Parameters
#   $1 is the release tag name. $2 is the expected commit SHA.
# Returns
#   Zero when the tag resolves to the expected commit.
# Errors
#   Rejects conflicting tags and propagates Git failures.
prepare_tag() {
  local tag=$1 sha=$2 target
  if git show-ref --verify --quiet "refs/tags/$tag"; then
    target=$(git rev-parse --verify "refs/tags/$tag^{commit}")
    if [[ $target != "$sha" ]]; then
      printf 'error: tag %s points to %s, expected %s\n' "$tag" "$target" "$sha" >&2
      return 1
    fi
  else
    git tag -- "$tag" "$sha"
  fi
}

# Prepare the release tag for the checked-out workflow commit.
# Parameters
#   Reads GORELEASER_CURRENT_TAG and GITHUB_SHA from the environment.
# Returns
#   Zero when the release tag is ready.
# Errors
#   Stops on missing inputs, a different checkout, or tag preparation failure.
main() {
  : "${GORELEASER_CURRENT_TAG:?GORELEASER_CURRENT_TAG is required}"
  : "${GITHUB_SHA:?GITHUB_SHA is required}"
  local head
  head=$(git rev-parse --verify HEAD)
  if [[ $head != "$GITHUB_SHA" ]]; then
    printf 'error: HEAD does not match GITHUB_SHA\n' >&2
    return 1
  fi
  prepare_tag "$GORELEASER_CURRENT_TAG" "$GITHUB_SHA"
}

main "$@"
