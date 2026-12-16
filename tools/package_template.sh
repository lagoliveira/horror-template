#!/usr/bin/env bash
# Packages the source template for distribution (itch.io and similar).
#
# Unlike tools/export_release.sh, this script does not build a binary: it
# packages the source project that opens in Godot on Linux, Windows, or macOS.
#
# Staging removes:
#   - development tools (addons/godot_ai and the MCP autoload);
#   - caches and artifacts (.git, .godot, build);
#   - internal production documentation (production/);
#   - the distribution/ folder itself (public READMEs are copied over it).
#
# The root internal README (the full development guide in English) is kept as
# README-completo.md, and the public READMEs (primary English, pt-BR, and
# Spanish) go into the zip root.
#
# Usage:
#   tools/package_template.sh
#   GODOT_BIN=/path/to/godot tools/package_template.sh
#   SKIP_CLEAN_TEST=1 tools/package_template.sh
#   KEEP_STAGING=1 tools/package_template.sh
#
# Output:
#   build/dist/HorrorTemplate-<version>-source.zip
#   build/dist/HorrorTemplate-<version>-source.zip.sha256
#   build/logs/package_clean_test.log

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-/mnt/Xray256/Godot v4.8 stable/Godot v4.8 stable}"
OUT_DIR="${OUT_DIR:-$ROOT/build/dist}"
LOG_DIR="$ROOT/build/logs"
DIST_DIR="$ROOT/distribution"
KEEP_STAGING="${KEEP_STAGING:-0}"
SKIP_CLEAN_TEST="${SKIP_CLEAN_TEST:-0}"

die() {
	echo "ERROR: $*" >&2
	exit 1
}

[[ -f "$ROOT/project.godot" ]] || die "project.godot not found in $ROOT"
[[ -d "$DIST_DIR" ]] || die "distribution/ folder not found in $ROOT"
command -v rsync >/dev/null 2>&1 || die "rsync is required"
command -v sha256sum >/dev/null 2>&1 || die "sha256sum is required"
command -v unzip >/dev/null 2>&1 || die "unzip is required for the package test"

if command -v 7z >/dev/null 2>&1; then
	ZIP_TOOL="7z"
elif command -v bsdtar >/dev/null 2>&1; then
	ZIP_TOOL="bsdtar"
else
	die "7z or bsdtar is required to create the zip"
fi

VERSION="$(sed -n 's/^config\/version="\(.*\)"/\1/p' "$ROOT/project.godot" | head -n1)"
[[ -n "$VERSION" ]] || die "config/version not found in project.godot"

NAME="HorrorTemplate-$VERSION-source"
ZIP="$OUT_DIR/$NAME.zip"
STAGE="$OUT_DIR/$NAME"
VERIFY_DIR="$OUT_DIR/verify-$VERSION"
LOG="$LOG_DIR/package_clean_test.log"

[[ -n "$OUT_DIR" && "$OUT_DIR" != "/" ]] || die "Invalid OUT_DIR: '$OUT_DIR'"

mkdir -p "$OUT_DIR" "$LOG_DIR"
rm -rf "$STAGE" "$VERIFY_DIR" "$ZIP" "$ZIP.sha256"

echo "Project: $ROOT"
echo "Version: $VERSION"
echo "Output:  $ZIP"
echo ""

echo "1/4 Building source-template staging ..."
rsync -a \
	--exclude='/.git/' \
	--exclude='/.godot/' \
	--exclude='/build/' \
	--exclude='/production/' \
	--exclude='/distribution/' \
	--exclude='/addons/godot_ai/' \
	--exclude='/addons/.godot_ai_update/' \
	--exclude='*.log' \
	--exclude='*.tmp' \
	"$ROOT/" "$STAGE/" || die "Failed to copy the project to staging"

# Keep the full internal development guide as README-completo.md and put the
# public READMEs in the root.
[[ -f "$STAGE/README.md" ]] || die "Internal README.md not found in staging"
mv "$STAGE/README.md" "$STAGE/README-completo.md"
for doc in README.md README.pt-BR.md README.es.md; do
	[[ -f "$DIST_DIR/$doc" ]] || die "distribution/$doc not found"
	cp "$DIST_DIR/$doc" "$STAGE/$doc"
done

# Remove the MCP helper autoload and the editor plugin entry. This is the same
# staging cleanup as the export, so the distributed template does not depend on
# development tools.
python3 - "$STAGE/project.godot" <<'PY' || die "Failed to clean staging project.godot"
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

grep -qiE 'godot_ai|_mcp_game_helper|editor_plugins' "$STAGE/project.godot" \
	&& die "staging project.godot still references dev tools"
[[ ! -e "$STAGE/addons/godot_ai" ]] || die "addons/godot_ai is still in staging"
[[ ! -e "$STAGE/addons/.godot_ai_update" ]] || die "godot_ai backup is still in staging"
[[ ! -e "$STAGE/production" ]] || die "production/ is still in staging"
[[ ! -e "$STAGE/distribution" ]] || die "distribution/ is still in staging"
[[ ! -e "$STAGE/.godot" ]] || die ".godot/ is still in staging"
[[ ! -e "$STAGE/.git" ]] || die ".git/ is still in staging"
[[ ! -e "$STAGE/build" ]] || die "build/ is still in staging"
[[ -x "$STAGE/tools/validate.sh" ]] || die "tools/validate.sh lost its execute permission"

echo "2/4 Creating $NAME.zip ..."
if [[ "$ZIP_TOOL" == "7z" ]]; then
	(cd "$STAGE" && 7z a -tzip -mx=9 -bso0 -bsp0 "$ZIP" .) \
		|| die "Failed to create the zip with 7z"
else
	(cd "$STAGE" && bsdtar -a -cf "$ZIP" .) \
		|| die "Failed to create the zip with bsdtar"
fi
[[ -f "$ZIP" ]] || die "zip was not created: $ZIP"
if unzip -l "$ZIP" | grep -qiE 'godot_ai|_mcp_game_helper|production/'; then
	die "zip contains dev tool or production paths"
fi

echo "3/4 Generating SHA-256 ..."
(cd "$OUT_DIR" && sha256sum "$NAME.zip" >"$NAME.zip.sha256") \
	|| die "Failed to generate SHA-256"
SHA="$(cut -d' ' -f1 "$ZIP.sha256")"
echo "SHA-256: $SHA"

echo "4/4 Testing the zip in a clean directory ..."
if [[ "$SKIP_CLEAN_TEST" == "1" ]]; then
	echo "Clean test skipped (SKIP_CLEAN_TEST=1)."
else
	mkdir -p "$VERIFY_DIR"
	unzip -q "$ZIP" -d "$VERIFY_DIR" || die "Failed to extract the zip for testing"
	[[ -x "$VERIFY_DIR/tools/validate.sh" ]] || die "validate.sh is not executable after extraction"
	[[ ! -e "$VERIFY_DIR/addons/godot_ai" ]] || die "zip contains addons/godot_ai"
	[[ ! -e "$VERIFY_DIR/addons/.godot_ai_update" ]] || die "zip contains godot_ai backup"
	[[ ! -e "$VERIFY_DIR/production" ]] || die "zip contains production/"
	[[ ! -e "$VERIFY_DIR/.godot" ]] || die "zip contains .godot/"

	(
		cd "$VERIFY_DIR" || exit 1
		GODOT_BIN="$GODOT_BIN" tools/validate.sh
	) >"$LOG" 2>&1
	CLEAN_CODE=$?

	if [[ $CLEAN_CODE -ne 0 ]]; then
		tail -40 "$LOG" >&2
		die "Validation of the extracted zip failed (exit $CLEAN_CODE); log: $LOG"
	fi

	tail -12 "$LOG"
	echo "Clean test: OK"
	if [[ "$KEEP_STAGING" != "1" ]]; then
		rm -rf "$VERIFY_DIR"
	fi
fi

if [[ "$KEEP_STAGING" == "1" ]]; then
	echo "Staging kept at $STAGE"
else
	rm -rf "$STAGE"
fi

SIZE="$(du -h "$ZIP" | cut -f1)"
echo ""
echo "Package OK: $ZIP ($SIZE)"
echo "SHA-256:    $SHA"
echo "Checksum:   $ZIP.sha256"
echo "Log:        $LOG"
