#!/usr/bin/env bash
#
# perf_check.sh — Job de verificação de performance (Fase 2 / team-polish).
#
# Roda tools/perf_probe.gd nos cenários relevantes do loop jogável e FALHA
# (exit 1) se o orçamento de performance APROVADO for violado.
#
# Este job é SEPARADO do gate principal (tools/validate.sh) e NÃO é chamado por
# ele. Pode rodar em CI dedicada de performance, num hardware de referência.
#
# Orçamento aprovado em 2026-12-08 (ver production/reports/polish-01-performance.md):
#   60 FPS @1080p | frame_ms_p95 <= 16,67 ms | draw calls <= 500
#   triângulos/primitivas <= 1.000.000 | RAM estática <= 300 MB | VRAM <= 512 MB
#   setor jogável <= 1.000 ms | <= 3 luzes com sombra por setor
#
# Modos:
#   --headless  (padrão) mede CPU/física/memória, startup e vazamento.
#                IGNORA draw calls / primitivas / VRAM (renderer dummy).
#   --windowed  mede TUDO acima, incluindo render real (exige display).
#
# Uso:
#   tools/perf_check.sh [--headless|--windowed]
#   GODOT_BIN=/caminho/godot tools/perf_check.sh --windowed
#
# Requer: Godot 4.7.x compatível com --script (main loop SceneTree).
#
set -euo pipefail

# ---------------------------------------------------------------------------
# Configuração
# ---------------------------------------------------------------------------
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
PROBE="res://tools/perf_probe.gd"

GODOT_BIN="${GODOT_BIN:-/mnt/Xray256/Godot_v4.7.2-stable_linux.x86_64/Godot_v4.7.2-stable_linux.x86_64}"
WARMUP="${PERF_WARMUP:-60}"
FRAMES="${PERF_FRAMES:-300}"

# Orçamento aprovado (constantes — alterar só com aprovação do technical-director).
FRAME_P95_MAX=16.67
DRAW_CALLS_MAX=500
PRIMITIVES_MAX=1000000
RAM_MB_MAX=300
VRAM_MB_MAX=512
LOAD_MS_MAX=1000
SHADOW_LIGHTS_SECTOR_MAX=3
# Critério de vazamento em 20 trocas de setor (medido na Fase 1: ~0).
LEAK_DELTA_OBJ_MAX=10
LEAK_DELTA_MEM_MB_MAX=2.0
LEAK_ORPHANS_MAX=0

# Cenários de frame medidos (par, não-ativo para muitos deles).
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
			echo "Argumento desconhecido: $arg" >&2
			echo "Use --headless ou --windowed." >&2
			exit 1 ;;
	esac
done

# ---------------------------------------------------------------------------
# Estado / helpers
# ---------------------------------------------------------------------------
FAILURES=0
CHECKS=0
TMP_FILES=()
cleanup() { rm -f "${TMP_FILES[@]}"; }
trap cleanup EXIT

pass() { CHECKS=$((CHECKS + 1)); printf '  OK    %s\n' "$1"; }
fail() { FAILURES=$((FAILURES + 1)); printf '  FALHA %s\n' "$1"; }

# Lê um campo "chave=valor" de um arquivo de saída da sonda. Retorna vazio se
# ausente (o chamador decide se é erro). Tolera valores negativos.
get_field() {
	local file="$1" key="$2"
	grep -oE "(^|[[:space:]])${key}=[^[:space:]]+" "$file" 2>/dev/null \
		| head -n1 \
		| sed -E "s/.*${key}=//" || true
}

# Verifica valor <= máximo (numérico). Emite mensagem pt-BR.
check_le() {
	local name="$1" val="$2" max="$3" unit="${4:-}"
	if [ -z "$val" ]; then
		fail "$name: valor ausente na saída da sonda"
		return
	fi
	if awk -v v="$val" -v m="$max" 'BEGIN { exit !(v + 0 > m + 0) }'; then
		fail "$name=$val$unit excede orçamento de $max$unit"
	else
		pass "$name=$val$unit <= $max$unit"
	fi
}

# Verifica |valor| <= máximo (para deltas de vazamento, que podem ser negativos).
check_abs_le() {
	local name="$1" val="$2" max="$3" unit="${4:-}"
	if [ -z "$val" ]; then
		fail "$name: valor ausente na saída da sonda"
		return
	fi
	if awk -v v="$val" -v m="$max" 'BEGIN { if (v < 0) v = -v; exit !(v > m) }'; then
		fail "$name=$val$unit excede |$max|$unit"
	else
		pass "$name=$val$unit (|.| <= $max$unit)"
	fi
}

# Roda um cenário da sonda e grava stdout/stderr em arquivos temporários.
# Define RUN_OUT (stdout) e retorna 0 em sucesso; imprime diagnóstico e sai em erro.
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
		echo "FALHA: a sonda retornou código de erro no cenário '$scenario'." >&2
		echo "--- stderr ---" >&2
		cat "$err" >&2 || true
		exit 1
	fi

	if grep -q "PERF_ERROR" "$out" 2>/dev/null; then
		echo "FALHA: a sonda reportou PERF_ERROR no cenário '$scenario':" >&2
		grep "PERF_ERROR" "$out" >&2 || true
		exit 1
	fi

	RUN_OUT="$out"
}

# ---------------------------------------------------------------------------
# Pré-checagens
# ---------------------------------------------------------------------------
echo "=============================================================="
echo "perf_check — verificação de performance (Fase 2)"
echo "  Projeto: $ROOT"
echo "  Godot:   $GODOT_BIN"
echo "  Modo:    $MODE"
echo "  Budget:  frame_p95<=${FRAME_P95_MAX}ms  draw<=${DRAW_CALLS_MAX}  prim<=${PRIMITIVES_MAX}"
echo "           RAM<=${RAM_MB_MAX}MB  VRAM<=${VRAM_MB_MAX}MB  load<=${LOAD_MS_MAX}ms  sombras/setor<=${SHADOW_LIGHTS_SECTOR_MAX}"
echo "=============================================================="

if [ ! -x "$GODOT_BIN" ]; then
	echo "ERRO: GODOT_BIN não encontrado ou não executável: $GODOT_BIN" >&2
	exit 1
fi

if [ ! -f "$ROOT/tools/perf_probe.gd" ]; then
	echo "ERRO: sonda não encontrada em $ROOT/tools/perf_probe.gd" >&2
	exit 1
fi

if [ "$MODE" = "windowed" ]; then
	if [ -z "${DISPLAY:-}" ] && [ -z "${WAYLAND_DISPLAY:-}" ]; then
		echo "ERRO: modo --windowed sem display (DISPLAY/WAYLAND_DISPLAY ausente)." >&2
		echo "      Rode com display ou use --headless." >&2
		exit 1
	fi
fi

# ---------------------------------------------------------------------------
# 1) Métricas de frame por cenário (PERF_SUMMARY)
# ---------------------------------------------------------------------------
echo ""
echo "[1/3] Frame e render — cenários: ${SCENARIOS_FRAME[*]}"
for sc in "${SCENARIOS_FRAME[@]}"; do
	echo "  --- cenário: $sc ---"
	run_probe "$sc"

	summary="$(grep -m1 '^PERF_SUMMARY' "$RUN_OUT" || true)"
	if [ -z "$summary" ]; then
		fail "$sc: linha PERF_SUMMARY ausente"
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
		echo "  (headless: draw calls / primitivas / VRAM ignorados — renderer dummy)"
	fi
done

# ---------------------------------------------------------------------------
# 2) Tempo de carga (PERF_LOAD)
# ---------------------------------------------------------------------------
echo ""
echo "[2/3] Inicialização — cenário: startup"
run_probe "startup"
if [ -z "$(grep -m1 '^PERF_LOAD' "$RUN_OUT" || true)" ]; then
	fail "startup: linha PERF_LOAD ausente"
else
	menu_ms="$(get_field "$RUN_OUT" menu_ready_ms)"
	sector_ms="$(get_field "$RUN_OUT" sector_from_request_ms)"
	echo "  (menu_ready_ms=$menu_ms  sector_from_request_ms=$sector_ms)"
	check_le "startup.sector_from_request_ms" "$sector_ms" "$LOAD_MS_MAX" "ms"
fi

# ---------------------------------------------------------------------------
# 3) Vazamento / recriação de nós (PERF_LEAK, 20 trocas)
# ---------------------------------------------------------------------------
echo ""
echo "[3/3] Vazamento — cenário: leak_cycles (20 trocas de setor)"
run_probe "leak_cycles"
if [ -z "$(grep -m1 '^PERF_LEAK' "$RUN_OUT" || true)" ]; then
	fail "leak_cycles: linha PERF_LEAK ausente"
else
	check_abs_le "leak.delta_objects" "$(get_field "$RUN_OUT" delta_objects)" "$LEAK_DELTA_OBJ_MAX" ""
	check_le "leak.delta_mem_mb" "$(get_field "$RUN_OUT" delta_mem_mb)" "$LEAK_DELTA_MEM_MB_MAX" "MB"
	check_le "leak.peak_orphans" "$(get_field "$RUN_OUT" peak_orphans)" "$LEAK_ORPHANS_MAX" ""
	check_le "leak.final_orphans" "$(get_field "$RUN_OUT" final_orphans)" "$LEAK_ORPHANS_MAX" ""
fi

# ---------------------------------------------------------------------------
# Resultado
# ---------------------------------------------------------------------------
echo ""
echo "=============================================================="
if [ "$FAILURES" -gt 0 ]; then
	echo "RESULTADO: FALHOU — $FAILURES de $CHECKS verificações violaram o orçamento."
	echo "=============================================================="
	exit 1
fi
echo "RESULTADO: OK — $CHECKS verificações dentro do orçamento aprovado."
echo "=============================================================="
exit 0
