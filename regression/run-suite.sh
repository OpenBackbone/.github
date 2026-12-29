#!/usr/bin/env bash
set -euo pipefail

# Dispatches fetch and run phases for ecosystem-regression matrix suites.
# Usage: run-suite.sh <fetch|run> <suite-name>

if [ "$#" -ne 2 ]; then
  echo "usage: $0 <fetch|run> <suite-name>" >&2
  exit 2
fi

phase="$1"
suite="$2"
script_dir="$(cd "$(dirname "$0")" && pwd)"
work_root="${RUNNER_TEMP:-${TMPDIR:-/tmp}}"

otti_ref="${OTTI_REF:-main}"
dashboard_ref="${OTTI_DASHBOARD_REF:-main}"
infra_ref="${OTTI_INFRA_REF:-main}"
platform_ref="${OTTI_PLATFORM_REF:-main}"
pudu_ref="${PUDU_REF:-main}"

fetch_suite() {
  case "$suite" in
    schema-render-parity)
      "${script_dir}/clone-repo.sh" otti-platform "$platform_ref" otti-platform
      "${script_dir}/clone-repo.sh" otti-infra "$infra_ref" otti-infra
      python3 -m pip install -q pyyaml 'jsonschema>=4.10,<5'
      ;;
    live-stack-e2e)
      "${script_dir}/clone-repo.sh" otti "$otti_ref" otti
      "${script_dir}/clone-repo.sh" otti-dashboard "$dashboard_ref" otti-dashboard
      "${script_dir}/clone-repo.sh" otti-infra "$infra_ref" otti-infra
      ;;
    otti-upgrade-rollback)
      "${script_dir}/clone-repo.sh" otti "$otti_ref" otti-new --full-tags
      local all_tags latest_tag
      all_tags="$(git -C otti-new tag -l 'v*.*.*' --sort=-v:refname)"
      latest_tag="$(printf '%s\n' "$all_tags" | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | head -n 1 || true)"
      if [ -z "$latest_tag" ]; then
        echo "error: no stable vX.Y.Z release tags found in OpenBackbone/otti" >&2
        exit 1
      fi
      echo "Using baseline release tag: ${latest_tag}"
      git -C otti-new worktree add --detach ../otti-old "$latest_tag"
      ;;
    pudu-real-embed)
      "${script_dir}/clone-repo.sh" pudu "$pudu_ref" pudu
      ;;
    *)
      echo "error: unknown suite: ${suite}" >&2
      exit 2
      ;;
  esac
}

run_suite() {
  case "$suite" in
    schema-render-parity)
      cargo build --manifest-path otti-infra/Cargo.toml --locked --bin otti-infra
      "${script_dir}/check-schema-render-parity.sh" \
        otti-platform \
        otti-infra \
        otti-infra/target/debug/otti-infra
      ;;
    live-stack-e2e)
      cargo build --manifest-path otti/Cargo.toml --locked --bin otti-server --bin otti
      cargo build --manifest-path otti-dashboard/Cargo.toml --locked --bin otti-dashboard
      cargo build --manifest-path otti-infra/Cargo.toml --locked --bin otti-infra
      "${script_dir}/run-live-stack-e2e.sh" \
        otti/target/debug/otti-server \
        otti/target/debug/otti \
        otti-dashboard/target/debug/otti-dashboard \
        otti-infra/target/debug/otti-infra \
        otti \
        otti-infra \
        "${work_root}/live-stack-e2e"
      ;;
    otti-upgrade-rollback)
      cargo build --manifest-path otti-old/Cargo.toml --locked --bin otti-server
      cargo build --manifest-path otti-new/Cargo.toml --locked --bin otti-server --bin otti
      ./otti-new/scripts/upgrade-rollback-test.sh \
        otti-old/target/debug/otti-server \
        otti-new/target/debug/otti-server \
        otti-new/target/debug/otti \
        "${work_root}/otti-upgrade-rollback"
      ;;
    pudu-real-embed)
      cargo build --manifest-path pudu/Cargo.toml --locked --bin pudu
      "${script_dir}/run-pudu-real-embed.sh" \
        pudu/target/debug/pudu \
        pudu
      ;;
    *)
      echo "error: unknown suite: ${suite}" >&2
      exit 2
      ;;
  esac
}

case "$phase" in
  fetch) fetch_suite ;;
  run) run_suite ;;
  *)
    echo "error: phase must be 'fetch' or 'run' (got '${phase}')" >&2
    exit 2
    ;;
esac
