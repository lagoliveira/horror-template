#!/usr/bin/env bash
# Validação headless do template (S1-06).
#
# Roda importação/compilação, boot da cena inicial, runner de testes e os smoke
# tests focados. Falha se qualquer etapa retornar exit code diferente de zero ou
# se o log contiver ERROR/WARNING.
#
# Uso:
#   tools/validate.sh
#   GODOT_BIN=/caminho/para/godot tools/validate.sh

set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-/mnt/Xray256/Godot_v4.7.2-stable_linux.x86_64/Godot_v4.7.2-stable_linux.x86_64}"

if [[ ! -x "$GODOT_BIN" ]]; then
	echo "ERRO: binário do Godot não encontrado ou sem permissão: $GODOT_BIN" >&2
	echo "Defina GODOT_BIN com o caminho correto." >&2
	exit 1
fi

if [[ ! -f "$ROOT/project.godot" ]]; then
	echo "ERRO: project.godot não encontrado em $ROOT" >&2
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
		echo "FALHOU: $name (exit $code)"
		if [[ -n "$issues" ]]; then
			echo "Ocorrências de ERROR/WARNING:"
			echo "$issues" | head -20
		fi
		echo "Últimas linhas do log:"
		tail -20 "$log"
		FAILED=1
	else
		echo "OK: $name"
	fi
}

echo "Projeto: $ROOT"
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
	echo "Validação FALHOU."
	exit 1
fi

echo "Validação OK: nenhum ERROR/WARNING e todos os testes passaram."
exit 0
