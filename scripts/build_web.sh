#!/usr/bin/env bash
# Build the Web release export into build/web/.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${GODOT:-godot}"
OUT_DIR="${ROOT_DIR}/build/web"

cd "${ROOT_DIR}"

if ! command -v "${GODOT_BIN}" >/dev/null 2>&1; then
	echo "error: Godot binary '${GODOT_BIN}' not found; set GODOT=/path/to/godot" >&2
	exit 1
fi

rm -rf "${OUT_DIR}"
mkdir -p "${OUT_DIR}"

"${GODOT_BIN}" --headless --path "${ROOT_DIR}" --import
"${GODOT_BIN}" --headless --path "${ROOT_DIR}" --export-release "Web" "${OUT_DIR}/index.html"

for file in index.html index.js index.wasm index.pck; do
	if [[ ! -f "${OUT_DIR}/${file}" ]]; then
		echo "error: web export missing ${file}" >&2
		exit 1
	fi
done

echo "Web export written to ${OUT_DIR}"
