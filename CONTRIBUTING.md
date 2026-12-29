# Contributing to OpenBackbone

## Prerequisites

- Rust toolchain pinned by each repository's `rust-toolchain.toml` (`rustfmt`
  and `clippy` components included).
- Optional: `cargo-deny` for local license, ban, source, and advisory checks
  (`cargo deny check`).
- Optional: Docker for local container smoke tests.

## Standards

- CI runs with `RUSTFLAGS=-D warnings` and `RUSTDOCFLAGS=-D warnings`.
- Tests live under `tests/` and exercise the public API only; CI fails if
  `#[cfg(test)]` or `#[test]` appears under `src/`.
- Every bug fix must include a regression test that fails without the fix and
  passes with it.
- Keep all examples, fixtures, and test data synthetic—never commit private
  hostnames, domains, credentials, or logs.

## Local verification

```sh
cargo fmt --all --check
cargo clippy --all-targets --locked
cargo test --locked
cargo doc --no-deps --locked
cargo deny check
```

Add `--workspace` in multi-crate repositories.
