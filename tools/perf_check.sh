#!/usr/bin/env bash
#
# perf_check.sh — Performance verification job (Phase 2 / team-polish).
#
# Runs tools/perf_probe.gd across the relevant playable-loop scenarios and FAILS
# (exit 1) if the APPROVED performance budget is violated.
#
# This job is SEPARATE from the main gate (tools/validate.sh) and is NOT called
# by it. It can run in a dedicated performance CI on reference hardware.
#
# Budget approved on 2026-12-08 (see production/reports/polish-01-performance.md):
#   60 FPS @1080p | frame_ms_p95 <= 16.67 ms | draw calls <= 500
#   triangles/primitives <= 1,000,000 | static RAM <= 300 MB | VRAM <= 512 MB
#   playable sector <= 1,000 ms | <= 3 shadowed lights per sector
#
# Modes:
#   --headless  (default) measures CPU/physics/memory, startup, and leaks.
#               IGNORES draw calls / primitives / VRAM (dummy renderer).
#   --windowed  measures EVERYTHING above, including real render (needs display).
#
# Usage:
#   tools/perf_check.sh [--headless|--windowed]
#   GODOT_BIN=/path/godot tools/perf_check.sh --windowed
#
# Requires: Godot 4.8.x compatible with --script (SceneTree main loop).
#
set -euo pipefail

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
PROBE="res://tools/perf_probe.gd"

GODOT_BIN="${GODOT_BIN:-/mnt/Xray256/Godot v4.8 stable/Godot v4.8 stable}"
WARMUP="${PERF_WARMUP:-60}"
FRAMES="${PERF_FRAMES:-300}"

# Approved budget (constants — change only with technical-director approval).
FRAME_P95_MAX=16.67
DRAW_CALLS_MAX=500
PRIMITIVES_MAX=1000000
RAM_MB_MAX=300
VRAM_MB_MAX=512
LOAD_MS_MAX=1000
SHADOW_LIGHTS_SECTOR_MAX=3
# Leak criterion over 20 sector switches (measured in Phase 1: ~0).
LEAK_DELTA_OBJ_MAX=10
LEAK_DELTA_MEM_MB_MAX=2.0
LEAK_ORPHANS_MAX=0

# Frame scenarios measured (pair, mostly inactive for many of them).
SCENARIOS_FRAME=(menu sector01_active sector02_active)

MODE="headless"
for arg in "$@"; do
	case "$arg" in
		--headless) MODE="headless" ;;
		--windowed) MODE="windowed" ;;
		-h|--help)
			sed -n '2,40p' "${BASH_SOURCE[0]}" | sed -E 's/^# ?//'
			exit 0 ;;
		*)
			echo "Unknown argument: $arg" >&2
			echo "Use --headless or --windowed." >&2
			exit 1 ;;
	esac
done

# ---------------------------------------------------------------------------
# State / helpers
# ---------------------------------------------------------------------------
FAILURES=0
CHECKS=0
TMP_FILES=()
cleanup() { rm -f "${TMP_FILES[@]}"; }
trap cleanup EXIT

pass() { CHECKS=$((CHECKS + 1)); printf '  OK    %s\n' "$1"; }
fail() { FAILURES=$((FAILURES + 1)); printf '  FAIL  %s\n' "$1"; }

# Reads a "key=value" field from a probe output file. Returns empty if
# absent (the caller decides whether that is an error). Tolerates negative values.
get_field() {
	local file="$1" key="$2"
	grep -oE "(^|[[:space:]])${key}=[^[:space:]]+" "$file" 2>/dev/null \
		| head -n1 \
		| sed -E "s/.*${key}=//" || true
}

# Checks value <= max (numeric). Emits a message.
check_le() {
	local name="$1" val="$2" max="$3" unit="${4:-}"
	if [ -z "$val" ]; then
		fail "$name: value missing from probe output"
		return
	fi
	if awk -v v="$val" -v m="$max" 'BEGIN { exit !(v + 0 > m + 0) }'; then
		fail "$name=$val$unit exceeds budget of $max$unit"
	else
		pass "$name=$val$unit <= $max$unit"
	fi
}

# Checks |value| <= max (for leak deltas, which may be negative).
check_abs_le() {
	local name="$1" val="$2" max="$3" unit="${4:-}"
	if [ -z "$val" ]; then
		fail "$name: value missing from probe output"
		return
	fi
	if awk -v v="$val" -v m="$max" 'BEGIN { if (v < 0) v = -v; exit !(v > m) }'; then
		fail "$name=$val$unit exceeds |$max|$unit"
	else
		pass "$name=$val$unit (|.| <= $max$unit)"
	fi
}

# Runs a probe scenario and saves stdout/stderr to temporary files.
# Sets RUN_OUT (stdout) and returns 0 on success; prints diagnostics and exits on error.
RUN_OUT=""
run_probe() {
	local scenario="$1"
	local out err
	out="$(mktemp)"; err="$(mktemp)"
	TMP_FILES+=("$out" "$err")

	local -a cmd=("$GODOT_BIN")
	if [ "$MODE" = "windowed" ]; then
		cmd+=(--path "$ROOT" --resolution 1920x1080 --windowed)
	else
		cmd+=(--headless --path "$ROOT")
	fi
	cmd+=(--script "$PROBE" -- --scenario="$scenario" --warmup="$WARMUP" --frames="$FRAMES")

	if ! "${cmd[@]}" >"$out" 2>"$err"; then
		echo "FAILURE: probe returned a non-zero exit code in scenario '$scenario'." >&2
		echo "--- stderr ---" >&2
		cat "$err" >&2 || true
		exit 1
	fi

	if grep -q "PERF_ERROR" "$out" 2>/dev/null; then
		echo "FAILURE: probe reported PERF_ERROR in scenario '$scenario':" >&2
		grep "PERF_ERROR" "$out" >&2 || true
		exit 1
	fi

	RUN_OUT="$out"
}

# ---------------------------------------------------------------------------
# Pre-checks
# ---------------------------------------------------------------------------
echo "=============================================================="
echo "perf_check — performance verification (Phase 2)"
echo "  Project: $ROOT"
echo "  Godot:   $GODOT_BIN"
echo "  Mode:    $MODE"
echo "  Budget:  frame_p95<=${FRAME_P95_MAX}ms  draw<=${DRAW_CALLS_MAX}  prim<=${PRIMITIVES_MAX}"
echo "           RAM<=${RAM_MB_MAX}MB  VRAM<=${VRAM_MB_MAX}MB  load<=${LOAD_MS_MAX}ms  shadows/sector<=${SHADOW_LIGHTS_SECTOR_MAX}"
echo "=============================================================="

if [ ! -x "$GODOT_BIN" ]; then
	echo "ERROR: GODOT_BIN not found or not executable: $GODOT_BIN" >&2
	exit 1
fi

if [ ! -f "$ROOT/tools/perf_probe.gd" ]; then
	echo "ERROR: probe not found at $ROOT/tools/perf_probe.gd" >&2
	exit 1
fi

if [ "$MODE" = "windowed" ]; then
	if [ -z "${DISPLAY:-}" ] && [ -z "${WAYLAND_DISPLAY:-}" ]; then
		echo "ERROR: --windowed mode without a display (DISPLAY/WAYLAND_DISPLAY missing)." >&2
		echo "       Run with a display or use --headless." >&2
		exit 1
	fi
fi

# ---------------------------------------------------------------------------
# 1) Per-scenario frame metrics (PERF_SUMMARY)
# ---------------------------------------------------------------------------
echo ""
echo "[1/3] Frame and render — scenarios: ${SCENARIOS_FRAME[*]}"
for sc in "${SCENARIOS_FRAME[@]}"; do
	echo "  --- scenario: $sc ---"
	run_probe "$sc"

	summary="$(grep -m1 '^PERF_SUMMARY' "$RUN_OUT" || true)"
	if [ -z "$summary" ]; then
		fail "$sc: missing PERF_SUMMARY line"
		continue
	fi

	check_le "${sc}.frame_ms_p95" "$(get_field "$RUN_OUT" frame_ms_p95)" "$FRAME_P95_MAX" "ms"
	check_le "${sc}.mem_static_mb" "$(get_field "$RUN_OUT" mem_static_mb)" "$RAM_MB_MAX" "MB"
	check_le "${sc}.scene_shadow_lights_sector" "$(get_field "$RUN_OUT" scene_shadow_lights_sector)" "$SHADOW_LIGHTS_SECTOR_MAX" ""

	if [ "$MODE" = "windowed" ]; then
		check_le "${sc}.draw_calls_max" "$(get_field "$RUN_OUT" draw_calls_max)" "$DRAW_CALLS_MAX" ""
		check_le "${sc}.primitives_max" "$(get_field "$RUN_OUT" primitives_max)" "$PRIMITIVES_MAX" ""
		check_le "${sc}.video_mem_mb" "$(get_field "$RUN_OUT" video_mem_mb)" "$VRAM_MB_MAX" "MB"
	else
		echo "  (headless: draw calls / primitives / VRAM ignored — dummy renderer)"
	fi
done

# ---------------------------------------------------------------------------
# 2) Load time (PERF_LOAD)
# ---------------------------------------------------------------------------
echo ""
echo "[2/3] Startup — scenario: startup"
run_probe "startup"
if [ -z "$(grep -m1 '^PERF_LOAD' "$RUN_OUT" || true)" ]; then
	fail "startup: missing PERF_LOAD line"
else
	menu_ms="$(get_field "$RUN_OUT" menu_ready_ms)"
	sector_ms="$(get_field "$RUN_OUT" sector_from_request_ms)"
	echo "  (menu_ready_ms=$menu_ms  sector_from_request_ms=$sector_ms)"
	check_le "startup.sector_from_request_ms" "$sector_ms" "$LOAD_MS_MAX" "ms"
fi

# ---------------------------------------------------------------------------
# 3) Leak / node recreation (PERF_LEAK, 20 switches)
# ---------------------------------------------------------------------------
echo ""
echo "[3/3] Leak — scenario: leak_cycles (20 sector switches)"
run_probe "leak_cycles"
if [ -z "$(grep -m1 '^PERF_LEAK' "$RUN_OUT" || true)" ]; then
	fail "leak_cycles: missing PERF_LEAK line"
else
	check_abs_le "leak.delta_objects" "$(get_field "$RUN_OUT" delta_objects)" "$LEAK_DELTA_OBJ_MAX" ""
	check_le "leak.delta_mem_mb" "$(get_field "$RUN_OUT" delta_mem_mb)" "$LEAK_DELTA_MEM_MB_MAX" "MB"
	check_le "leak.peak_orphans" "$(get_field "$RUN_OUT" peak_orphans)" "$LEAK_ORPHANS_MAX" ""
	check_le "leak.final_orphans" "$(get_field "$RUN_OUT" final_orphans)" "$LEAK_ORPHANS_MAX" ""
fi

# ---------------------------------------------------------------------------
# Result
# ---------------------------------------------------------------------------
echo ""
echo "=============================================================="
if [ "$FAILURES" -gt 0 ]; then
	echo "RESULT: FAILED — $FAILURES of $CHECKS checks violated the budget."
	echo "=============================================================="
	exit 1
fi
echo "RESULT: OK — $CHECKS checks within the approved budget."
echo "=============================================================="
exit 0
