#!/usr/bin/env bash
# Empacota o template-fonte para distribuição (itch.io e afins).
#
# Diferente de tools/export_release.sh, este script não gera um binário: ele
# empacota o projeto-fonte que abre no Godot em Linux, Windows ou macOS.
#
# O staging remove:
#   - ferramentas de desenvolvimento (addons/godot_ai e o autoload MCP);
#   - caches e artefatos (.git, .godot, build);
#   - documentação interna de produção (production/);
#   - a própria pasta distribution/ (os READMEs públicos são copiados por cima).
#
# O README interno em pt-BR é preservado como README-completo.pt-BR.md e os
# READMEs públicos (inglês principal, pt-BR e espanhol) entram na raiz do zip.
#
# Uso:
#   tools/package_template.sh
#   GODOT_BIN=/caminho/para/godot tools/package_template.sh
#   SKIP_CLEAN_TEST=1 tools/package_template.sh
#   KEEP_STAGING=1 tools/package_template.sh
#
# Saída:
#   build/dist/HorrorTemplate-<versão>-source.zip
#   build/dist/HorrorTemplate-<versão>-source.zip.sha256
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
	echo "ERRO: $*" >&2
	exit 1
}

[[ -f "$ROOT/project.godot" ]] || die "project.godot não encontrado em $ROOT"
[[ -d "$DIST_DIR" ]] || die "pasta distribution/ não encontrada em $ROOT"
command -v rsync >/dev/null 2>&1 || die "rsync é necessário"
command -v sha256sum >/dev/null 2>&1 || die "sha256sum é necessário"
command -v unzip >/dev/null 2>&1 || die "unzip é necessário para o teste do pacote"

if command -v 7z >/dev/null 2>&1; then
	ZIP_TOOL="7z"
elif command -v bsdtar >/dev/null 2>&1; then
	ZIP_TOOL="bsdtar"
else
	die "7z ou bsdtar é necessário para criar o zip"
fi

VERSION="$(sed -n 's/^config\/version="\(.*\)"/\1/p' "$ROOT/project.godot" | head -n1)"
[[ -n "$VERSION" ]] || die "config/version não encontrado em project.godot"

NAME="HorrorTemplate-$VERSION-source"
ZIP="$OUT_DIR/$NAME.zip"
STAGE="$OUT_DIR/$NAME"
VERIFY_DIR="$OUT_DIR/verify-$VERSION"
LOG="$LOG_DIR/package_clean_test.log"

[[ -n "$OUT_DIR" && "$OUT_DIR" != "/" ]] || die "OUT_DIR inválido: '$OUT_DIR'"

mkdir -p "$OUT_DIR" "$LOG_DIR"
rm -rf "$STAGE" "$VERIFY_DIR" "$ZIP" "$ZIP.sha256"

echo "Projeto: $ROOT"
echo "Versão:  $VERSION"
echo "Saída:   $ZIP"
echo ""

echo "1/4 Montando staging do template-fonte ..."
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
	"$ROOT/" "$STAGE/" || die "Falha ao copiar o projeto para o staging"

# Preserva o guia completo em pt-BR e coloca os READMEs públicos na raiz.
[[ -f "$STAGE/README.md" ]] || die "README.md interno não encontrado no staging"
mv "$STAGE/README.md" "$STAGE/README-completo.pt-BR.md"
for doc in README.md README.pt-BR.md README.es.md; do
	[[ -f "$DIST_DIR/$doc" ]] || die "distribution/$doc não encontrado"
	cp "$DIST_DIR/$doc" "$STAGE/$doc"
done

# Remove o autoload do helper MCP e a entrada do plugin de editor. É a mesma
# limpeza do staging de export, para o template distribuído não depender de
# ferramentas de desenvolvimento.
python3 - "$STAGE/project.godot" <<'PY' || die "Falha ao limpar project.godot do staging"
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
	&& die "project.godot do staging ainda referencia ferramentas de dev"
[[ ! -e "$STAGE/addons/godot_ai" ]] || die "addons/godot_ai ainda está no staging"
[[ ! -e "$STAGE/addons/.godot_ai_update" ]] || die "backup do godot_ai ainda está no staging"
[[ ! -e "$STAGE/production" ]] || die "production/ ainda está no staging"
[[ ! -e "$STAGE/distribution" ]] || die "distribution/ ainda está no staging"
[[ ! -e "$STAGE/.godot" ]] || die ".godot/ ainda está no staging"
[[ ! -e "$STAGE/.git" ]] || die ".git/ ainda está no staging"
[[ ! -e "$STAGE/build" ]] || die "build/ ainda está no staging"
[[ -x "$STAGE/tools/validate.sh" ]] || die "tools/validate.sh perdeu a permissão de execução"

echo "2/4 Criando $NAME.zip ..."
if [[ "$ZIP_TOOL" == "7z" ]]; then
	(cd "$STAGE" && 7z a -tzip -mx=9 -bso0 -bsp0 "$ZIP" .) \
		|| die "Falha ao criar o zip com 7z"
else
	(cd "$STAGE" && bsdtar -a -cf "$ZIP" .) \
		|| die "Falha ao criar o zip com bsdtar"
fi
[[ -f "$ZIP" ]] || die "zip não foi criado: $ZIP"
if unzip -l "$ZIP" | grep -qiE 'godot_ai|_mcp_game_helper|production/'; then
	die "zip contém caminhos de ferramentas de dev ou produção"
fi

echo "3/4 Gerando SHA-256 ..."
(cd "$OUT_DIR" && sha256sum "$NAME.zip" >"$NAME.zip.sha256") \
	|| die "Falha ao gerar o SHA-256"
SHA="$(cut -d' ' -f1 "$ZIP.sha256")"
echo "SHA-256: $SHA"

echo "4/4 Testando o zip em diretório limpo ..."
if [[ "$SKIP_CLEAN_TEST" == "1" ]]; then
	echo "Teste limpo ignorado (SKIP_CLEAN_TEST=1)."
else
	mkdir -p "$VERIFY_DIR"
	unzip -q "$ZIP" -d "$VERIFY_DIR" || die "Falha ao extrair o zip para o teste"
	[[ -x "$VERIFY_DIR/tools/validate.sh" ]] || die "validate.sh não é executável após extrair"
	[[ ! -e "$VERIFY_DIR/addons/godot_ai" ]] || die "zip contém addons/godot_ai"
	[[ ! -e "$VERIFY_DIR/addons/.godot_ai_update" ]] || die "zip contém backup do godot_ai"
	[[ ! -e "$VERIFY_DIR/production" ]] || die "zip contém production/"
	[[ ! -e "$VERIFY_DIR/.godot" ]] || die "zip contém .godot/"

	(
		cd "$VERIFY_DIR" || exit 1
		GODOT_BIN="$GODOT_BIN" tools/validate.sh
	) >"$LOG" 2>&1
	CLEAN_CODE=$?

	if [[ $CLEAN_CODE -ne 0 ]]; then
		tail -40 "$LOG" >&2
		die "Validação do zip extraído falhou (exit $CLEAN_CODE); log: $LOG"
	fi

	tail -12 "$LOG"
	echo "Teste limpo: OK"
	if [[ "$KEEP_STAGING" != "1" ]]; then
		rm -rf "$VERIFY_DIR"
	fi
fi

if [[ "$KEEP_STAGING" == "1" ]]; then
	echo "Staging preservado em $STAGE"
else
	rm -rf "$STAGE"
fi

SIZE="$(du -h "$ZIP" | cut -f1)"
echo ""
echo "Pacote OK: $ZIP ($SIZE)"
echo "SHA-256:   $SHA"
echo "Checksum:  $ZIP.sha256"
echo "Log:       $LOG"
