#!/usr/bin/env bats

setup() {
  script="$BATS_TEST_DIRNAME/../scripts/prepare-release-tag.sh"
  unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_PREFIX
  export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
  cd "$BATS_TEST_TMPDIR" || return 1
  git init -q
  git config user.name Test
  git config user.email test@example.invalid
  git commit -qm initial --allow-empty
  GITHUB_SHA=$(git rev-parse HEAD)
  export GITHUB_SHA GORELEASER_CURRENT_TAG=v0.0.0-test
}

@test "creates the missing release tag at HEAD" {
  bash "$script"
  [ "$(git rev-parse refs/tags/v0.0.0-test)" = "$GITHUB_SHA" ]
}

@test "accepts repeated runs for the same commit" {
  bash "$script"
  bash "$script"
  [ "$(git rev-parse refs/tags/v0.0.0-test)" = "$GITHUB_SHA" ]
}

@test "preserves an annotated tag for the same commit" {
  git tag -a "$GORELEASER_CURRENT_TAG" -m release
  original=$(git rev-parse "$GORELEASER_CURRENT_TAG")
  bash "$script"
  [ "$(git rev-parse "$GORELEASER_CURRENT_TAG")" = "$original" ]
}

@test "rejects a conflicting tag without moving it" {
  original=$GITHUB_SHA
  git tag "$GORELEASER_CURRENT_TAG"
  git commit -qm next --allow-empty
  GITHUB_SHA=$(git rev-parse HEAD)
  run bash "$script"
  [ "$status" -eq 1 ]
  [[ "$output" == *"points to $original"* ]]
  [ "$(git rev-parse "$GORELEASER_CURRENT_TAG")" = "$original" ]
}

@test "rejects a different checkout before creating a tag" {
  git commit -qm next --allow-empty
  run bash "$script"
  [ "$status" -eq 1 ]
  [[ "$output" == *"HEAD does not match"* ]]
  [ -z "$(git tag --list)" ]
}

@test "requires the tag and workflow commit" {
  for key in GORELEASER_CURRENT_TAG GITHUB_SHA; do
    run env -u "$key" bash "$script"
    [ "$status" -ne 0 ]
    [[ "$output" == *"$key is required"* ]]
  done
}

@test "propagates git tag creation failures" {
  GORELEASER_CURRENT_TAG=invalid..tag run bash "$script"
  [ "$status" -ne 0 ]
  [ -z "$(git tag --list)" ]
}
