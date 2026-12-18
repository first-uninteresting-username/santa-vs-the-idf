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

# Inject the visible launch-page credits/license overlay into the exported page.
if [[ ! -f "${ROOT_DIR}/deploy/launch_credits.html" ]]; then
	echo "error: missing deploy/launch_credits.html" >&2
	exit 1
fi
python3 - "${OUT_DIR}/index.html" "${ROOT_DIR}/deploy/launch_credits.html" <<'PY'
import sys
from pathlib import Path
index_path = Path(sys.argv[1])
credits_path = Path(sys.argv[2])
html = index_path.read_text(encoding="utf-8")
snippet = credits_path.read_text(encoding="utf-8")
if 'id="svti-launch-credits"' not in html:
    marker = "</body>"
    if marker not in html:
        raise SystemExit("error: exported index.html has no closing body tag")
    html = html.replace(marker, snippet + "\n" + marker, 1)
    index_path.write_text(html, encoding="utf-8")
PY

echo "Web export written to ${OUT_DIR}"
