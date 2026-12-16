#!/usr/bin/env bash
# Linux/X11 release export with isolated staging (S1-07).
#
# The development project contains the godot_ai addon and the
# _mcp_game_helper autoload. This script builds a clean staging directory,
# removes those tools, and exports only the game. It then validates the exported
# binary with the `-- --release-smoke` mode, built into the game and inert
# without that argument.
#
# Usage:
#   tools/export_release.sh
#   GODOT_BIN=/path/to/godot tools/export_release.sh
#   GODOT_TEMPLATES_TPZ=/path/Godot_v4.8-stable_export_templates.tpz \
#       tools/export_release.sh
#
# Output:
#   build/linux/HorrorTemplate.x86_64
#   build/linux/liblimboai.linux.template_release.x86_64.so
#   build/logs/*.log
#
# Optional variables:
#   GODOT_BIN            Godot binary (default below)
#   GODOT_TEMPLATE_DIR   directory of already-installed templates
#   GODOT_TEMPLATES_TPZ  .tpz to install automatically if a template is missing
#   PRESET_NAME          preset name (default "Linux/X11")
#   OUTPUT_DIR           output directory (default build/linux)
#   STAGING_DIR          staging directory (default build/staging)
#   KEEP_STAGING=1       keep staging for inspection

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-/mnt/Xray256/Godot v4.8 stable/Godot v4.8 stable}"
PRESET_NAME="${PRESET_NAME:-Linux/X11}"
OUTPUT_DIR="${OUTPUT_DIR:-$ROOT/build/linux}"
OUTPUT="$OUTPUT_DIR/HorrorTemplate.x86_64"
STAGING_DIR="${STAGING_DIR:-$ROOT/build/staging}"
LOG_DIR="$ROOT/build/logs"
KEEP_STAGING="${KEEP_STAGING:-0}"

ulimit -c 0 2>/dev/null || true

die() {
	echo "ERROR: $*" >&2
	exit 1
}

[[ -x "$GODOT_BIN" ]] || die "Godot binary not found: $GODOT_BIN"
[[ -f "$ROOT/project.godot" ]] || die "project.godot not found in $ROOT"
[[ -f "$ROOT/export_presets.cfg" ]] || die "export_presets.cfg not found in $ROOT"

GODOT_VERSION="$("$GODOT_BIN" --version 2>/dev/null | head -n1 | tr -d '\r')"
GODOT_VERSION="${GODOT_VERSION#Godot Engine v}"
# The suffix varies between releases: 4.7.2.stable.official.<hash> and
# 4.8.stable.official.<hash>. The templates folder uses only
# <major>.<minor>[.<patch>].<status>, so we discard everything after the status.
TEMPLATE_VERSION="$(printf '%s' "$GODOT_VERSION" | sed -E \
	's/^([0-9]+\.[0-9]+(\.[0-9]+)?\.(stable|rc[0-9]*|beta[0-9]*|alpha[0-9]*|dev))(\..*)?$/\1/')"
RELEASE_TAG="${TEMPLATE_VERSION%.*}-${TEMPLATE_VERSION##*.}"
[[ -n "$TEMPLATE_VERSION" ]] || die "Could not detect the Godot version"

TEMPLATE_DIR="${GODOT_TEMPLATE_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$TEMPLATE_VERSION}"

if [[ ! -f "$TEMPLATE_DIR/linux_release.x86_64" && -n "${GODOT_TEMPLATES_TPZ:-}" ]]; then
	[[ -f "$GODOT_TEMPLATES_TPZ" ]] || die "GODOT_TEMPLATES_TPZ not found: $GODOT_TEMPLATES_TPZ"
	command -v unzip >/dev/null 2>&1 || die "unzip is required to install the templates"
	echo "Installing Linux templates into $TEMPLATE_DIR ..."
	mkdir -p "$TEMPLATE_DIR"
	unzip -j -o "$GODOT_TEMPLATES_TPZ" \
		"templates/linux_release.x86_64" \
		"templates/linux_debug.x86_64" \
		-d "$TEMPLATE_DIR" >/dev/null || die "Failed to extract the templates from the .tpz"
	chmod +x "$TEMPLATE_DIR/linux_release.x86_64" "$TEMPLATE_DIR/linux_debug.x86_64" 2>/dev/null || true
fi

if [[ ! -f "$TEMPLATE_DIR/linux_release.x86_64" ]]; then
	cat >&2 <<EOF
ERROR: Godot $TEMPLATE_VERSION export templates not found.
Expected: $TEMPLATE_DIR/linux_release.x86_64

Download the official file:
  https://github.com/godotengine/godot/releases/download/$RELEASE_TAG/Godot_v$RELEASE_TAG-export_templates.tpz

Install with:
  mkdir -p "$TEMPLATE_DIR"
  unzip -j -o Godot_v$RELEASE_TAG-export_templates.tpz \\
    "templates/linux_release.x86_64" "templates/linux_debug.x86_64" -d "$TEMPLATE_DIR"

Or pass the .tpz directly:
  GODOT_TEMPLATES_TPZ=/path/Godot_v$RELEASE_TAG-export_templates.tpz tools/export_release.sh
EOF
	exit 1
fi

echo "Project:  $ROOT"
echo "Godot:    $GODOT_BIN"
echo "Version:  $GODOT_VERSION"
echo "Templates:$TEMPLATE_DIR"
echo "Output:   $OUTPUT"
echo ""

[[ -n "$STAGING_DIR" && "$STAGING_DIR" != "/" ]] || die "Invalid STAGING_DIR: '$STAGING_DIR'"

rm -rf "$STAGING_DIR"
mkdir -p "$STAGING_DIR" "$OUTPUT_DIR" "$LOG_DIR"
touch "$ROOT/build/.gdignore"

echo "1/3 Building clean staging ..."
rsync -a \
	--exclude='/.godot/' \
	--exclude='/build/' \
	--exclude='/tests/' \
	--exclude='/tools/' \
	--exclude='/.git/' \
	--exclude='/addons/godot_ai/' \
	--exclude='*.log' \
	--exclude='*.tmp' \
	"$ROOT/" "$STAGING_DIR/" || die "Failed to copy the project to staging"

# Remove the MCP helper autoload and the editor plugin entry. The staging
# directory also has no addon, so the export cannot register or load anything
# from godot_ai.
python3 - "$STAGING_DIR/project.godot" <<'PY' || die "Failed to clean project.godot in staging"
import re
import sys

path = sys.argv[1]
with open(path, "r", encoding="utf-8") as handle:
    lines = handle.readlines()

result = []
skip_section = False

for line in lines:
    stripped = line.strip()

    if stripped.startswith("[") and stripped.endswith("]"):
        skip_section = stripped == "[editor_plugins]"
        if skip_section:
            continue

    if skip_section:
        continue

    if stripped.startswith("_mcp_game_helper="):
        continue

    result.append(line)

text = "".join(result)
text = re.sub(r"\n{3,}", "\n\n", text)

with open(path, "w", encoding="utf-8") as handle:
    handle.write(text)
PY

if grep -qiE 'godot_ai|_mcp_game_helper|editor_plugins' "$STAGING_DIR/project.godot"; then
	die "staging project.godot still references dev tools"
fi

[[ ! -e "$STAGING_DIR/addons/godot_ai" ]] || die "addons/godot_ai is still in staging"
[[ ! -e "$STAGING_DIR/tests" ]] || die "tests/ is still in staging"
[[ ! -e "$STAGING_DIR/tools" ]] || die "tools/ is still in staging"
[[ ! -e "$STAGING_DIR/.godot" ]] || die ".godot/ is still in staging"

echo "2/3 Exporting preset '$PRESET_NAME' ..."

run_export() {
	rm -f "$OUTPUT" "$OUTPUT.pck"
	"$GODOT_BIN" --headless --path "$STAGING_DIR" --export-release "$PRESET_NAME" "$OUTPUT" \
		>"$LOG_DIR/export.log" 2>&1
}

run_export
EXPORT_CODE=$?

# On a freshly created .godot cache, the headless editor may abort on shutdown
# after finishing the pack (LimboAI GDExtension teardown). The artifact is
# already complete; we retry once with the existing cache to require exit 0.
if [[ $EXPORT_CODE -ne 0 ]] && [[ -f "$OUTPUT" ]] \
	&& grep -q 'DONE.*savepack' "$LOG_DIR/export.log"; then
	echo "Warning: editor aborted on shutdown (exit $EXPORT_CODE) after finishing the pack; retrying."
	run_export
	EXPORT_CODE=$?
fi

if [[ $EXPORT_CODE -ne 0 ]]; then
	tail -20 "$LOG_DIR/export.log" >&2
	die "Export failed (exit $EXPORT_CODE)"
fi

[[ -f "$OUTPUT" ]] || die "Exported binary does not exist: $OUTPUT"
chmod +x "$OUTPUT" 2>/dev/null || true
[[ -x "$OUTPUT" ]] || die "Exported binary is not executable: $OUTPUT"

if command -v strings >/dev/null 2>&1; then
	STRINGS_FILE="$LOG_DIR/.export_strings.tmp"
	strings "$OUTPUT" >"$STRINGS_FILE" 2>/dev/null || true
	if grep -qE 'addons/godot_ai|_mcp_game_helper|tests/runner\.gd|tests/ui_smoke\.gd' "$STRINGS_FILE"; then
		rm -f "$STRINGS_FILE"
		die "Exported binary contains dev tool paths"
	fi
	rm -f "$STRINGS_FILE"
fi

echo "3/3 Validating the exported binary ..."
"$OUTPUT" --headless --quit-after 3 >"$LOG_DIR/export_boot.log" 2>&1
BOOT_CODE=$?
[[ $BOOT_CODE -eq 0 ]] || die "Exported binary failed to boot (exit $BOOT_CODE)"
if grep -qiE 'godot_ai|_mcp_game_helper' "$LOG_DIR/export_boot.log"; then
	die "Exported binary boot references godot_ai/_mcp_game_helper"
fi
if grep -qE 'ERROR|WARNING' "$LOG_DIR/export_boot.log"; then
	grep -nE 'ERROR|WARNING' "$LOG_DIR/export_boot.log" | head -10 >&2
	die "Exported binary boot emitted ERROR/WARNING"
fi

"$OUTPUT" --headless -- --release-smoke >"$LOG_DIR/export_smoke.log" 2>&1
SMOKE_CODE=$?
if [[ $SMOKE_CODE -ne 0 ]] \
	|| ! grep -q 'RELEASE_SMOKE_MENU' "$LOG_DIR/export_smoke.log" \
	|| ! grep -q 'RELEASE_SMOKE_OK' "$LOG_DIR/export_smoke.log"; then
	tail -30 "$LOG_DIR/export_smoke.log" >&2
	die "Smoke test of the exported binary failed (exit $SMOKE_CODE)"
fi
if grep -qiE 'godot_ai|_mcp_game_helper' "$LOG_DIR/export_smoke.log"; then
	die "Smoke test of the exported binary references godot_ai/_mcp_game_helper"
fi
if grep -qE 'ERROR|WARNING' "$LOG_DIR/export_smoke.log"; then
	grep -nE 'ERROR|WARNING' "$LOG_DIR/export_smoke.log" | head -10 >&2
	die "Smoke test of the exported binary emitted ERROR/WARNING"
fi

if [[ "$KEEP_STAGING" == "1" ]]; then
	echo "Staging kept at $STAGING_DIR"
else
	rm -rf "$STAGING_DIR"
fi

echo ""
echo "Export OK: $OUTPUT"
echo "Logs:      $LOG_DIR"
echo "Smoke:     menu + sector_01 validated via --release-smoke"
