#!/usr/bin/env bash
# Export the Web build and build the runtime container image.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IMAGE="${IMAGE:-localhost/santa-vs-the-idf:dev}"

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

"${ROOT_DIR}/scripts/build_web.sh"
"${ENGINE}" build -f "${ROOT_DIR}/Containerfile" -t "${IMAGE}" "${ROOT_DIR}"
echo "Built ${IMAGE}"
