#!/usr/bin/env bash
set -euo pipefail

# Runs an end-to-end live integration test across otti-server, otti-cli,
# otti-dashboard, and otti-infra using real HTTP APIs and synthetic fixtures.
#
# Usage: run-live-stack-e2e.sh <otti-server-bin> <otti-cli-bin> <otti-dashboard-bin> <otti-infra-bin> <otti-dir> <otti-infra-dir> <work-dir>

if [ "$#" -ne 7 ]; then
  echo "usage: $0 <otti-server-bin> <otti-cli-bin> <otti-dashboard-bin> <otti-infra-bin> <otti-dir> <otti-infra-dir> <work-dir>" >&2
  exit 2
fi

otti_server_bin="$1"
otti_cli_bin="$2"
otti_dashboard_bin="$3"
otti_infra_bin="$4"
otti_dir="$5"
otti_infra_dir="$6"
work_dir="$7"

script_dir="$(cd "$(dirname "$0")" && pwd)"
report_fixture="${otti_dir}/crates/otti-api/tests/data/report.json"

for bin_path in "$otti_server_bin" "$otti_cli_bin" "$otti_dashboard_bin" "$otti_infra_bin"; do
  [ -x "$bin_path" ] || { echo "binary not executable: ${bin_path}" >&2; exit 1; }
done
[ -f "$report_fixture" ] || { echo "missing report fixture: ${report_fixture}" >&2; exit 1; }

mkdir -p "$work_dir"
run_dir="$(mktemp -d "${work_dir}/live-e2e.XXXXXX")"

otti_pid=""
prom_pid=""
dashboard_pid=""

stop_pid() {
  local pid="$1"
  if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
    kill -TERM "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
  fi
}

cleanup() {
  local status=$?
  stop_pid "$dashboard_pid"
  stop_pid "$prom_pid"
  stop_pid "$otti_pid"
  if [ "$status" -eq 0 ]; then
    rm -rf "$run_dir"
  else
    echo "live-stack-e2e failed; logs kept in ${run_dir}" >&2
    for log_file in "${run_dir}"/*.log; do
      if [ -f "$log_file" ]; then
        echo "=== ${log_file} ===" >&2
        tail -n 40 "$log_file" >&2 || true
      fi
    done
  fi
  exit "$status"
}
trap cleanup EXIT

allocate_port() {
  python3 - <<'PY'
import socket
with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
    sock.bind(("127.0.0.1", 0))
    print(sock.getsockname()[1])
PY
}

wait_for_url() {
  local url="$1"
  local attempts=100
  local i=0
  while [ "$i" -lt "$attempts" ]; do
    if curl --silent --fail --max-time 2 "$url" >/dev/null 2>&1; then
      return 0
    fi
    sleep 0.2
    i=$((i + 1))
  done
  echo "error: ${url} did not become ready" >&2
  return 1
}

state_dir="${run_dir}/otti-state"
cli_state_dir="${run_dir}/cli-state"
mkdir -p "$state_dir" "$cli_state_dir"

server_config="${run_dir}/otti-server.yaml"
printf 'format: 1\nbind_address: 127.0.0.1:0\nstate_dir: "%s"\n' "$state_dir" >"$server_config"

otti_log="${run_dir}/otti-server.log"
"$otti_server_bin" serve --config "$server_config" >"$otti_log" 2>&1 &
otti_pid=$!

otti_addr=""
for _ in $(seq 1 100); do
  if ! kill -0 "$otti_pid" 2>/dev/null; then
    echo "error: otti-server exited prematurely" >&2
    exit 1
  fi
  otti_addr="$(sed -n 's/^otti-server listening on //p' "$otti_log" | tail -n 1)"
  if [ -n "$otti_addr" ]; then
    break
  fi
  sleep 0.1
done
[ -n "$otti_addr" ] || { echo "error: otti-server did not report listening address" >&2; exit 1; }
otti_url="http://${otti_addr}"

admin_token="$(<"${state_dir}/admin.token")"
create_token() {
  local payload="$1"
  curl --silent --show-error --fail --max-time 5 \
    --request POST \
    --header "Authorization: Bearer ${admin_token}" \
    --header "Content-Type: application/json" \
    --data "$payload" \
    "${otti_url}/v1/tokens" | jq -er '.token'
}

synthetic_reporter_id="00000000000000000000000000000001"
collect_token="$(create_token "{\"scope\":\"collect\",\"reporter_id\":\"${synthetic_reporter_id}\"}")"
read_token="$(create_token '{"scope":"read"}')"
write_token="$(create_token '{"scope":"write"}')"

read_token_file="${run_dir}/read.token"
write_token_file="${run_dir}/write.token"
printf '%s' "$read_token" >"$read_token_file"
printf '%s' "$write_token" >"$write_token_file"
chmod 600 "$read_token_file" "$write_token_file"

echo "Submitting synthetic report to live otti-server (${otti_url})"
curl --silent --show-error --fail --max-time 5 \
  --request POST \
  --header "Authorization: Bearer ${collect_token}" \
  --header "Content-Type: application/json" \
  --data-binary "@${report_fixture}" \
  "${otti_url}/v1/reports" >/dev/null

echo "Verifying live graph via otti-cli"
"$otti_cli_bin" \
  --server "$otti_url" \
  --token-file "$read_token_file" \
  --state-dir "$cli_state_dir" \
  graph | jq -e 'any(.nodes[]; .public_id == "host-a")' >/dev/null

echo "Opening coordination change via otti-cli"
change_id="$("$otti_cli_bin" \
  --server "$otti_url" \
  --token-file "$write_token_file" \
  --state-dir "$cli_state_dir" \
  change open \
  --intent "ecosystem e2e regression" \
  --actor "ci-regression" \
  --touch "host-a" \
  --json | jq -er '.id')"

prom_port_file="${run_dir}/prom.port"
python3 "${script_dir}/mock_prometheus.py" --port-file "$prom_port_file" >"${run_dir}/prom.log" 2>&1 &
prom_pid=$!
for _ in $(seq 1 50); do
  [ -s "$prom_port_file" ] && break
  sleep 0.1
done
[ -s "$prom_port_file" ] || { echo "error: mock_prometheus did not bind a port" >&2; exit 1; }
prom_url="http://127.0.0.1:$(tr -d '\n' <"$prom_port_file")"

dashboard_port="$(allocate_port)"
dashboard_url="http://127.0.0.1:${dashboard_port}"
DASHBOARD_LISTEN="127.0.0.1:${dashboard_port}" \
DASHBOARD_OTTI_URL="$otti_url" \
DASHBOARD_OTTI_READ_TOKEN="$read_token" \
DASHBOARD_PROMETHEUS_URL="$prom_url" \
DASHBOARD_GRAFANA_URL="$prom_url" \
DASHBOARD_REFRESH_SECONDS="1" \
  "$otti_dashboard_bin" serve >"${run_dir}/dashboard.log" 2>&1 &
dashboard_pid=$!

wait_for_url "${dashboard_url}/readyz"

echo "Verifying live otti-dashboard endpoints reflect otti-server state"
for _ in $(seq 1 50); do
  if curl --silent --fail --max-time 3 "${dashboard_url}/api/status" \
    | jq -e 'any(.hosts[]; .id == "host-a")' >/dev/null 2>&1; then
    break
  fi
  sleep 0.2
done
curl --silent --show-error --fail --max-time 5 "${dashboard_url}/api/status" \
  | jq -e 'any(.hosts[]; .id == "host-a")' >/dev/null
curl --silent --show-error --fail --max-time 5 "${dashboard_url}/api/graph" \
  | jq -e 'any(.nodes[]; .id == "host-a")' >/dev/null
curl --silent --show-error --fail --max-time 5 "${dashboard_url}/api/changes" \
  | jq -e --arg id "$change_id" 'any(.changes[]; .id == $id)' >/dev/null

echo "Closing change via otti-cli and verifying otti-dashboard clears it"
"$otti_cli_bin" \
  --server "$otti_url" \
  --token-file "$write_token_file" \
  --state-dir "$cli_state_dir" \
  change close "$change_id" --json | jq -e '.state == "closed"' >/dev/null

cleared=0
for _ in $(seq 1 50); do
  if curl --silent --fail --max-time 3 "${dashboard_url}/api/changes" \
    | jq -e '(.changes | length) == 0' >/dev/null 2>&1; then
    cleared=1
    break
  fi
  sleep 0.2
done
if [ "$cleared" -ne 1 ]; then
  echo "error: otti-dashboard /api/changes did not clear closed change ${change_id}" >&2
  exit 1
fi

echo "Verifying otti-infra validate and list-targets"
"$otti_infra_bin" validate --config "${otti_infra_dir}/tests/data/config.example"
"$otti_infra_bin" list-targets --config "${otti_infra_dir}/tests/data/config.example" --all-workloads \
  | jq -e 'length > 0' >/dev/null

echo "Live ecosystem e2e passed!"
