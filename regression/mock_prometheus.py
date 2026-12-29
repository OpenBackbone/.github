#!/usr/bin/env python3
"""Minimal loopback Prometheus instant-query stub for live ecosystem e2e tests."""

import argparse
import http.server
import json
import pathlib
import sys

LOOPBACK_HOST = "127.0.0.1"
PROMETHEUS_QUERY_PATH = "/api/v1/query"
CONTENT_TYPE_HEADER = "Content-Type"
CONTENT_TYPE_JSON = "application/json"
HTTP_OK = 200
HTTP_NOT_FOUND = 404
EMPTY_VECTOR_PAYLOAD = json.dumps(
    {
        "status": "success",
        "data": {"resultType": "vector", "result": []},
    }
).encode("utf-8")


class PrometheusStubHandler(http.server.BaseHTTPRequestHandler):
    """Serves empty Prometheus instant-query vectors on loopback."""

    def do_GET(self):
        path_only = self.path.split("?", 1)[0]
        if path_only != PROMETHEUS_QUERY_PATH:
            self.send_response(HTTP_NOT_FOUND)
            self.end_headers()
            return
        self.send_response(HTTP_OK)
        self.send_header(CONTENT_TYPE_HEADER, CONTENT_TYPE_JSON)
        self.send_header("Content-Length", str(len(EMPTY_VECTOR_PAYLOAD)))
        self.end_headers()
        self.wfile.write(EMPTY_VECTOR_PAYLOAD)

    def log_message(self, message_format, *args):
        del message_format, args
        return


def parse_arguments(argv: list[str]) -> argparse.Namespace:
    """Parse command-line options for the stub server."""
    parser = argparse.ArgumentParser(description="Loopback Prometheus stub server.")
    parser.add_argument(
        "--port-file",
        required=True,
        help="File to write the bound ephemeral TCP port into once listening.",
    )
    return parser.parse_args(argv)


def main(argv: list[str]) -> int:
    """Bind an ephemeral loopback port, record it, and serve until terminated."""
    args = parse_arguments(argv)
    server = http.server.ThreadingHTTPServer((LOOPBACK_HOST, 0), PrometheusStubHandler)
    port = server.server_address[1]
    pathlib.Path(args.port_file).write_text(f"{port}\n", encoding="utf-8")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
