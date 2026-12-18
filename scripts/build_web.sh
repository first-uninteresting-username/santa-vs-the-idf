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
INDEX_FILE="${OUT_DIR}/index.html"
if ! grep -q 'id="svti-launch-credits"' "${INDEX_FILE}"; then
	CREDITS_SNIPPET="$(<"${ROOT_DIR}/deploy/launch_credits.html")"
	TMP_INDEX="$(mktemp)"
	INSERTED=0
	while IFS= read -r line || [[ -n "${line}" ]]; do
		if [[ "${INSERTED}" -eq 0 && "${line}" == *"</body>"* ]]; then
			printf '%s\n' "${CREDITS_SNIPPET}" >> "${TMP_INDEX}"
			INSERTED=1
		fi
		printf '%s\n' "${line}" >> "${TMP_INDEX}"
	done < "${INDEX_FILE}"
	if [[ "${INSERTED}" -eq 0 ]]; then
		rm -f "${TMP_INDEX}"
		echo "error: exported index.html has no closing body tag" >&2
		exit 1
	fi
	mv "${TMP_INDEX}" "${INDEX_FILE}"
fi

if ! grep -q 'id="svti-launch-credits"' "${INDEX_FILE}"; then
	echo "error: failed to inject launch-page credits" >&2
	exit 1
fi

echo "Web export written to ${OUT_DIR}"
