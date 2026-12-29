# Contributing

## Issues and pull requests

Before submitting a pull request, find an existing issue or open one using
the **Bug report** or **Feature request** template.

Link the issue in your pull request and check the box to confirm that you
agree to the terms in this document.

## Local checks and CI

Install [mise](https://mise.jdx.dev/), then run these commands from the
repository root.

```sh
mise install --locked
```

After installing the tools, mise runs `prek install` to register the
pre-commit hook. It runs the following checks.

- `markdownlint-cli2` checks staged Markdown files except `LICENSE.md`.
- `actionlint` checks staged GitHub Actions workflows.
- `shfmt` checks formatting and ShellCheck lints shell scripts and Bats tests.
  Run `mise exec -- shfmt -w -i 2 path/to/script.sh` to format a file.
- Bats runs the suite under `tests/` when shell scripts or tests change.
- Gitleaks scans the commit history for secrets. Staged changes are outside
  the scope of this scan until you commit them.

On pull requests, CI lints all tracked files and scans the commit history.
To run the same checks locally, use `mise exec -- prek run --all-files`.

After updating tool versions in `mise.toml`, run `mise lock` from the
repository root to update the lockfiles. Then run `mise install --locked`
to verify the changes.

Review the changes to `mise.lock` and `.mise/locks/` and commit them
along with `mise.toml`.

## Commits

We encourage signing commits. You can use
[gitsign](https://github.com/sigstore/gitsign).

Use [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/)
for each commit.

```text
feat: add Linux arm64 builds
fix: include the license in release archives
docs: explain how to verify a release
```

### Signing with gitsign

With Git and [mise](https://mise.jdx.dev/) installed, run these commands
from the repository root to install the pinned tools and configure Git
for this repository. This replaces any local Git signing program for X.509.

```sh
mise install --locked
git config --local gpg.format x509
git config --local gpg.x509.program "$(mise which gitsign)"
```

After staging your changes, run `git commit -S` and sign in through the
browser. Sigstore records your signing identity in a public transparency log.

To verify a commit signed by moba1 through GitHub, run the following command.
For another signer, use their expected certificate identity and issuer.
Replace `HEAD` with the commit you want to check.

```sh
mise exec -- gitsign verify \
  --certificate-identity=10000486+moba1@users.noreply.github.com \
  --certificate-oidc-issuer=https://github.com/login/oauth HEAD
```

Check that the Git signature, Rekor entry, and certificate claims all
validate.

## Licensing

By contributing to this project, you agree that:

- Your contributions are licensed under the Apache License 2.0.
- You grant the project maintainers and their successors the right to
  sublicense and relicense your contributions.
- To the extent permitted by applicable law, you agree not to exercise
  your moral rights in relation to your contributions.

## Security

See [SECURITY.md](SECURITY.md) to report a vulnerability privately.
