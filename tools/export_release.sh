#!/usr/bin/env bash
# Export de release Linux/X11 com staging isolado (S1-07).
#
# O projeto de desenvolvimento contém o addon godot_ai e o autoload
# _mcp_game_helper. Este script monta um staging limpo, remove essas ferramentas
# e exporta apenas o jogo. Depois valida o binário exportado com o modo
# `-- --release-smoke`, embutido no jogo e inerte sem esse argumento.
#
# Uso:
#   tools/export_release.sh
#   GODOT_BIN=/caminho/para/godot tools/export_release.sh
#   GODOT_TEMPLATES_TPZ=/caminho/Godot_v4.8-stable_export_templates.tpz \
#       tools/export_release.sh
#
# Saída:
#   build/linux/HorrorTemplate.x86_64
#   build/linux/liblimboai.linux.template_release.x86_64.so
#   build/logs/*.log
#
# Variáveis opcionais:
#   GODOT_BIN            binário do Godot (padrão abaixo)
#   GODOT_TEMPLATE_DIR   diretório de templates já instalados
#   GODOT_TEMPLATES_TPZ  .tpz para instalar automaticamente se faltar template
#   PRESET_NAME          nome do preset (padrão "Linux/X11")
#   OUTPUT_DIR           diretório de saída (padrão build/linux)
#   STAGING_DIR          diretório do staging (padrão build/staging)
#   KEEP_STAGING=1       preserva o staging para inspeção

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
	echo "ERRO: $*" >&2
	exit 1
}

[[ -x "$GODOT_BIN" ]] || die "Binário do Godot não encontrado: $GODOT_BIN"
[[ -f "$ROOT/project.godot" ]] || die "project.godot não encontrado em $ROOT"
[[ -f "$ROOT/export_presets.cfg" ]] || die "export_presets.cfg não encontrado em $ROOT"

GODOT_VERSION="$("$GODOT_BIN" --version 2>/dev/null | head -n1 | tr -d '\r')"
GODOT_VERSION="${GODOT_VERSION#Godot Engine v}"
# O sufixo varia entre releases: 4.7.2.stable.official.<hash> e
# 4.8.stable.official.<hash>. A pasta de templates usa apenas
# <major>.<minor>[.<patch>].<status>, então descartamos tudo depois do status.
TEMPLATE_VERSION="$(printf '%s' "$GODOT_VERSION" | sed -E \
	's/^([0-9]+\.[0-9]+(\.[0-9]+)?\.(stable|rc[0-9]*|beta[0-9]*|alpha[0-9]*|dev))(\..*)?$/\1/')"
RELEASE_TAG="${TEMPLATE_VERSION%.*}-${TEMPLATE_VERSION##*.}"
[[ -n "$TEMPLATE_VERSION" ]] || die "Não foi possível detectar a versão do Godot"

TEMPLATE_DIR="${GODOT_TEMPLATE_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$TEMPLATE_VERSION}"

if [[ ! -f "$TEMPLATE_DIR/linux_release.x86_64" && -n "${GODOT_TEMPLATES_TPZ:-}" ]]; then
	[[ -f "$GODOT_TEMPLATES_TPZ" ]] || die "GODOT_TEMPLATES_TPZ não encontrado: $GODOT_TEMPLATES_TPZ"
	command -v unzip >/dev/null 2>&1 || die "unzip é necessário para instalar os templates"
	echo "Instalando templates Linux em $TEMPLATE_DIR ..."
	mkdir -p "$TEMPLATE_DIR"
	unzip -j -o "$GODOT_TEMPLATES_TPZ" \
		"templates/linux_release.x86_64" \
		"templates/linux_debug.x86_64" \
		-d "$TEMPLATE_DIR" >/dev/null || die "Falha ao extrair os templates do .tpz"
	chmod +x "$TEMPLATE_DIR/linux_release.x86_64" "$TEMPLATE_DIR/linux_debug.x86_64" 2>/dev/null || true
fi

if [[ ! -f "$TEMPLATE_DIR/linux_release.x86_64" ]]; then
	cat >&2 <<EOF
ERRO: templates de export do Godot $TEMPLATE_VERSION não encontrados.
Esperado: $TEMPLATE_DIR/linux_release.x86_64

Baixe o arquivo oficial:
  https://github.com/godotengine/godot/releases/download/$RELEASE_TAG/Godot_v$RELEASE_TAG-export_templates.tpz

Instale com:
  mkdir -p "$TEMPLATE_DIR"
  unzip -j -o Godot_v$RELEASE_TAG-export_templates.tpz \\
    "templates/linux_release.x86_64" "templates/linux_debug.x86_64" -d "$TEMPLATE_DIR"

Ou passe o .tpz direto:
  GODOT_TEMPLATES_TPZ=/caminho/Godot_v$RELEASE_TAG-export_templates.tpz tools/export_release.sh
EOF
	exit 1
fi

echo "Projeto:  $ROOT"
echo "Godot:    $GODOT_BIN"
echo "Versão:   $GODOT_VERSION"
echo "Templates:$TEMPLATE_DIR"
echo "Saída:    $OUTPUT"
echo ""

[[ -n "$STAGING_DIR" && "$STAGING_DIR" != "/" ]] || die "STAGING_DIR inválido: '$STAGING_DIR'"

rm -rf "$STAGING_DIR"
mkdir -p "$STAGING_DIR" "$OUTPUT_DIR" "$LOG_DIR"
touch "$ROOT/build/.gdignore"

echo "1/3 Montando staging limpo ..."
rsync -a \
	--exclude='/.godot/' \
	--exclude='/build/' \
	--exclude='/tests/' \
	--exclude='/tools/' \
	--exclude='/.git/' \
	--exclude='/addons/godot_ai/' \
	--exclude='*.log' \
	--exclude='*.tmp' \
	"$ROOT/" "$STAGING_DIR/" || die "Falha ao copiar o projeto para o staging"

# Remove o autoload do helper MCP e a entrada do plugin de editor. O staging
# também não tem o addon, então o export não pode registrar nem carregar nada
# de godot_ai.
python3 - "$STAGING_DIR/project.godot" <<'PY' || die "Falha ao limpar project.godot do staging"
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
	die "project.godot do staging ainda referencia ferramentas de dev"
fi

[[ ! -e "$STAGING_DIR/addons/godot_ai" ]] || die "addons/godot_ai ainda está no staging"
[[ ! -e "$STAGING_DIR/tests" ]] || die "tests/ ainda está no staging"
[[ ! -e "$STAGING_DIR/tools" ]] || die "tools/ ainda está no staging"
[[ ! -e "$STAGING_DIR/.godot" ]] || die ".godot/ ainda está no staging"

echo "2/3 Exportando preset '$PRESET_NAME' ..."

run_export() {
	rm -f "$OUTPUT" "$OUTPUT.pck"
	"$GODOT_BIN" --headless --path "$STAGING_DIR" --export-release "$PRESET_NAME" "$OUTPUT" \
		>"$LOG_DIR/export.log" 2>&1
}

run_export
EXPORT_CODE=$?

# Em um cache .godot recém-criado, o editor headless pode abortar no shutdown
# depois de concluir o pack (teardown do GDExtension do LimboAI). O artefato já
# está completo; repetimos uma vez com o cache existente para exigir exit 0.
if [[ $EXPORT_CODE -ne 0 ]] && [[ -f "$OUTPUT" ]] \
	&& grep -q 'DONE.*savepack' "$LOG_DIR/export.log"; then
	echo "Aviso: editor abortou no shutdown (exit $EXPORT_CODE) após concluir o pack; repetindo."
	run_export
	EXPORT_CODE=$?
fi

if [[ $EXPORT_CODE -ne 0 ]]; then
	tail -20 "$LOG_DIR/export.log" >&2
	die "Falha no export (exit $EXPORT_CODE)"
fi

[[ -f "$OUTPUT" ]] || die "Binário exportado não existe: $OUTPUT"
chmod +x "$OUTPUT" 2>/dev/null || true
[[ -x "$OUTPUT" ]] || die "Binário exportado não é executável: $OUTPUT"

if command -v strings >/dev/null 2>&1; then
	STRINGS_FILE="$LOG_DIR/.export_strings.tmp"
	strings "$OUTPUT" >"$STRINGS_FILE" 2>/dev/null || true
	if grep -qE 'addons/godot_ai|_mcp_game_helper|tests/runner\.gd|tests/ui_smoke\.gd' "$STRINGS_FILE"; then
		rm -f "$STRINGS_FILE"
		die "Binário exportado contém caminhos de ferramentas de dev"
	fi
	rm -f "$STRINGS_FILE"
fi

echo "3/3 Validando o binário exportado ..."
"$OUTPUT" --headless --quit-after 3 >"$LOG_DIR/export_boot.log" 2>&1
BOOT_CODE=$?
[[ $BOOT_CODE -eq 0 ]] || die "Binário exportado falhou no boot (exit $BOOT_CODE)"
if grep -qiE 'godot_ai|_mcp_game_helper' "$LOG_DIR/export_boot.log"; then
	die "Boot do binário referencia godot_ai/_mcp_game_helper"
fi
if grep -qE 'ERROR|WARNING' "$LOG_DIR/export_boot.log"; then
	grep -nE 'ERROR|WARNING' "$LOG_DIR/export_boot.log" | head -10 >&2
	die "Boot do binário exportado emitiu ERROR/WARNING"
fi

"$OUTPUT" --headless -- --release-smoke >"$LOG_DIR/export_smoke.log" 2>&1
SMOKE_CODE=$?
if [[ $SMOKE_CODE -ne 0 ]] \
	|| ! grep -q 'RELEASE_SMOKE_MENU' "$LOG_DIR/export_smoke.log" \
	|| ! grep -q 'RELEASE_SMOKE_OK' "$LOG_DIR/export_smoke.log"; then
	tail -30 "$LOG_DIR/export_smoke.log" >&2
	die "Smoke test do binário exportado falhou (exit $SMOKE_CODE)"
fi
if grep -qiE 'godot_ai|_mcp_game_helper' "$LOG_DIR/export_smoke.log"; then
	die "Smoke test do binário referencia godot_ai/_mcp_game_helper"
fi
if grep -qE 'ERROR|WARNING' "$LOG_DIR/export_smoke.log"; then
	grep -nE 'ERROR|WARNING' "$LOG_DIR/export_smoke.log" | head -10 >&2
	die "Smoke test do binário exportado emitiu ERROR/WARNING"
fi

if [[ "$KEEP_STAGING" == "1" ]]; then
	echo "Staging preservado em $STAGING_DIR"
else
	rm -rf "$STAGING_DIR"
fi

echo ""
echo "Export OK: $OUTPUT"
echo "Logs:      $LOG_DIR"
echo "Smoke:     menu + sector_01 validados via --release-smoke"
