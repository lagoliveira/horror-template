#!/usr/bin/env bash
# Headless validation of the template (S1-06).
#
# Runs import/compilation, initial scene boot, the test runner, and the focused
# smoke tests. Fails if any step returns a non-zero exit code or if the log
# contains ERROR/WARNING.
#
# Usage:
#   tools/validate.sh
#   GODOT_BIN=/path/to/godot tools/validate.sh

set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-/mnt/Xray256/Godot v4.8 stable/Godot v4.8 stable}"

if [[ ! -x "$GODOT_BIN" ]]; then
	echo "ERROR: Godot binary not found or not executable: $GODOT_BIN" >&2
	echo "Set GODOT_BIN to the correct path." >&2
	exit 1
fi

if [[ ! -f "$ROOT/project.godot" ]]; then
	echo "ERROR: project.godot not found in $ROOT" >&2
	exit 1
fi

LOG_DIR="$(mktemp -d "${TMPDIR:-/tmp}/horror_validate.XXXXXX")"
trap 'rm -rf "$LOG_DIR"' EXIT

FAILED=0

run_step() {
	local name="$1"
	shift

	local log="$LOG_DIR/${name}.log"
	"$GODOT_BIN" "$@" >"$log" 2>&1
	local code=$?
	local issues
	issues="$(grep -nE "ERROR|WARNING" "$log" || true)"

	if [[ $code -ne 0 || -n "$issues" ]]; then
		echo "FAILED: $name (exit $code)"
		if [[ -n "$issues" ]]; then
			echo "ERROR/WARNING occurrences:"
			echo "$issues" | head -20
		fi
		echo "Last log lines:"
		tail -20 "$log"
		FAILED=1
	else
		echo "OK: $name"
	fi
}

echo "Project: $ROOT"
echo "Godot:   $GODOT_BIN"
echo ""

run_step "editor_import" \
	--headless --path "$ROOT" --editor --quit

run_step "boot" \
	--headless --path "$ROOT" --quit-after 3

run_step "runner" \
	--headless --path "$ROOT" --script res://tests/runner.gd

run_step "audio_smoke" \
	--headless --path "$ROOT" --script res://tests/audio_smoke.gd

run_step "settings_smoke" \
	--headless --path "$ROOT" --script res://tests/settings_smoke.gd

run_step "localization_smoke" \
	--headless --path "$ROOT" --script res://tests/localization_smoke.gd

run_step "accessibility_smoke" \
	--headless --path "$ROOT" --script res://tests/accessibility_smoke.gd

run_step "ui_smoke" \
	--headless --path "$ROOT" --script res://tests/ui_smoke.gd

run_step "content_smoke" \
	--headless --path "$ROOT" --script res://tests/content_smoke.gd

echo ""

if [[ $FAILED -ne 0 ]]; then
	echo "Validation FAILED."
	exit 1
fi

echo "Validation OK: no ERROR/WARNING and all tests passed."
exit 0
