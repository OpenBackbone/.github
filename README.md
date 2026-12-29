# OpenBackbone `.github`

Organization-wide defaults, reusable GitHub Actions workflows, and cross-repo
regression checks for [OpenBackbone](https://github.com/OpenBackbone).

## Contents

- `profile/README.md` — Organization profile page.
- `CONTRIBUTING.md`, `SECURITY.md`, `.github/PULL_REQUEST_TEMPLATE.md` — Default
  community health files inherited by repositories without local overrides.
- `.github/workflows/rust-ci.yml` — Reusable Rust CI (`fmt`, `test-layout`,
  `clippy`, `test`, optional `macos-latest`, `cargo doc`, `cargo-deny`).
- `.github/workflows/container-publish.yml` — Reusable container smoke test and
  multi-arch GHCR publish workflow (with SBOM and build provenance).
- `.github/workflows/advisories.yml` — Reusable weekly `cargo-deny` advisory
  check with deduplicated issue reporting.
- `.github/workflows/scorecard.yml` — Reusable OpenSSF Scorecard workflow.
- `.github/workflows/regression-test-check.yml` — Reusable bug-fix PR check that
  replays changed tests on the base commit and expects failure.
- `.github/workflows/mutation-check.yml` — Reusable diff-scoped mutation check
  (`cargo-mutants` / `mutmut`).
- `.github/workflows/ecosystem-regression.yml` and `regression/` — Nightly and
  on-demand cross-repo regression suite (`schema-render-parity`,
  `live-stack-e2e`, `otti-upgrade-rollback`, `pudu-real-embed`).
- `cliff.toml` — Shared Conventional Commits changelog config for `git-cliff`.
- `.github/dependabot.yml` — Weekly dependency update config for Actions pins.

New Rust repositories start from
[OpenBackbone/repo-template](https://github.com/OpenBackbone/repo-template).
