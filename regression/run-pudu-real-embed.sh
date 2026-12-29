#!/usr/bin/env bash
set -euo pipefail

# Runs pudu with real FastEmbed embeddings enabled against tests/data/tree.
# Usage: run-pudu-real-embed.sh <pudu-bin> <pudu-dir>

if [ "$#" -ne 2 ]; then
  echo "usage: $0 <pudu-bin> <pudu-dir>" >&2
  exit 2
fi

pudu_bin="$1"
pudu_dir="$2"
fixture_tree="${pudu_dir}/tests/data/tree"

[ -x "$pudu_bin" ] || { echo "pudu binary not executable: ${pudu_bin}" >&2; exit 1; }
[ -d "$fixture_tree" ] || { echo "missing fixture tree: ${fixture_tree}" >&2; exit 1; }

tmp_dir="$(mktemp -d)"
cleanup() {
  rm -rf "$tmp_dir"
}
trap cleanup EXIT

stdout_file="${tmp_dir}/pudu.json"
stderr_file="${tmp_dir}/pudu.err"

exit_code=0
"$pudu_bin" "$fixture_tree" --format json >"$stdout_file" 2>"$stderr_file" || exit_code=$?

if [ "$exit_code" -ne 1 ]; then
  echo "error: expected pudu exit code 1 (findings detected), got ${exit_code}" >&2
  cat "$stderr_file" >&2 || true
  exit 1
fi

jq -e '.summary.embedded_blocks > 0 and .summary.errors >= 3 and (.findings | length) >= 3' "$stdout_file" >/dev/null
embedded_count="$(jq -r '.summary.embedded_blocks' "$stdout_file")"
finding_count="$(jq -r '.findings | length' "$stdout_file")"
echo "pudu real-embed regression passed (${embedded_count} embedded blocks, ${finding_count} findings)."
