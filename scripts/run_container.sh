#!/usr/bin/env bash
# Run the built web container in the foreground on PORT (default 8080).
set -euo pipefail

IMAGE="${IMAGE:-localhost/santa-vs-the-idf:dev}"
PORT="${PORT:-8080}"

if [[ -n "${CONTAINER_ENGINE:-}" ]]; then
	ENGINE="${CONTAINER_ENGINE}"
elif command -v podman >/dev/null 2>&1; then
	ENGINE="podman"
elif command -v docker >/dev/null 2>&1; then
	ENGINE="docker"
else
	echo "error: podman or docker not found; set CONTAINER_ENGINE" >&2
	exit 1
fi

exec "${ENGINE}" run --rm -p "${PORT}:8080" "${IMAGE}"
