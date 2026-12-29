#!/usr/bin/env bash
set -euo pipefail

# Verifies schema and config.example render parity between otti-platform and otti-infra.
# Usage: check-schema-render-parity.sh <otti-platform-dir> <otti-infra-dir> <otti-infra-bin>

if [ "$#" -ne 3 ]; then
  echo "usage: $0 <otti-platform-dir> <otti-infra-dir> <otti-infra-bin>" >&2
  exit 2
fi

platform_dir="$1"
infra_dir="$2"
infra_bin="$3"

platform_schema_dir="${platform_dir}/platform/render/schema"
infra_schema_dir="${infra_dir}/schema"
example_config_dir="${platform_dir}/config.example"

[ -d "$platform_schema_dir" ] || { echo "missing ${platform_schema_dir}" >&2; exit 1; }
[ -d "$infra_schema_dir" ] || { echo "missing ${infra_schema_dir}" >&2; exit 1; }
[ -d "$example_config_dir" ] || { echo "missing ${example_config_dir}" >&2; exit 1; }
[ -x "$infra_bin" ] || { echo "otti-infra binary not executable: ${infra_bin}" >&2; exit 1; }

echo "Checking schema parity: ${platform_schema_dir} vs ${infra_schema_dir}"
diff -ru "$platform_schema_dir" "$infra_schema_dir"

tmp_dir="$(mktemp -d)"
cleanup() {
  rm -rf "$tmp_dir"
}
trap cleanup EXIT

render_out="${tmp_dir}/rendered"
echo "Rendering otti-platform/config.example"
python3 "${platform_dir}/platform/render/render.py" \
  --config "$example_config_dir" \
  --out "$render_out" >/dev/null
rendered_count="$(find "$render_out" -type f | wc -l | tr -d ' ')"
if [ "$rendered_count" -eq 0 ]; then
  echo "error: render.py produced zero files" >&2
  exit 1
fi

echo "Validating otti-platform/config.example with otti-infra"
"$infra_bin" validate --config "$example_config_dir"

targets_json="$("$infra_bin" list-targets --config "$example_config_dir" --all-workloads)"
printf '%s\n' "$targets_json" | jq -e 'length > 0 and any(.[]; .kind == "workload")' >/dev/null

echo "Schema and render parity verified (${rendered_count} rendered files)."
