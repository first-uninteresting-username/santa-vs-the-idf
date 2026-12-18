#!/usr/bin/env bash
# Import assets and run the headless smoke test.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${GODOT:-godot}"

if ! command -v "${GODOT_BIN}" >/dev/null 2>&1; then
	echo "error: Godot binary '${GODOT_BIN}' not found; set GODOT=/path/to/godot" >&2
	exit 1
fi

cd "${ROOT_DIR}"
"${GODOT_BIN}" --headless --path "${ROOT_DIR}" --import
"${GODOT_BIN}" --headless --path "${ROOT_DIR}" --script res://tests/smoke_test.gd
"${GODOT_BIN}" --headless --path "${ROOT_DIR}" --script res://tests/m1_movement_test.gd
"${GODOT_BIN}" --headless --path "${ROOT_DIR}" --script res://tests/m1_scene_test.gd
"${GODOT_BIN}" --headless --path "${ROOT_DIR}" --script res://tests/m1_course_playthrough_test.gd
