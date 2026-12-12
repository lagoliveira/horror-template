# ADR-0010: Atualização da engine para Godot 4.8

## Status
Aceito

## Date
2026-12-12

## Context

### Problem Statement

O template foi validado em Godot 4.7.2 e tinha a versão pinada no
`project.godot`, nos scripts de gate/export, no workflow de CI, nos guias e nos
templates de export. O Godot 4.8 stable foi publicado e o ambiente de
desenvolvimento passou a usá-lo. Manter o projeto em 4.7.2 criaria duas linhas
de engine: o jogo abriria com migração automática no editor novo e o CI
continuaria testando uma versão diferente da usada pela equipe.

### Constraints

- Preservar gameplay, acessibilidade, localização e o orçamento de 60 FPS
  @1080p; a atualização é de engine, não uma mudança de design.
- `tools/validate.sh` precisa terminar com exit `0` e sem `ERROR`/`WARNING`.
- `tools/export_release.sh` precisa gerar e validar o binário Linux.
- LimboAI permanece pinado em 1.8.1; `addons/godot_ai` não pode ser alterado.
- O export não pode incluir `tests/`, `tools/`, `addons/godot_ai` nem
  `_mcp_game_helper`.
- Comentários de política de produção (FPS e vsync) devem continuar visíveis no
  `project.godot`.

### Requirements

- Declarar `config/features` como `"4.8"`.
- Atualizar `GODOT_BIN` padrão, `GODOT_VERSION` do CI e referências de templates
  para 4.8.
- Migrar cenas e recursos sem perder referências, UIDs ou propriedades.
- Regerar os binários `.translation` com o importador 4.8 e manter o CSV como
  fonte da verdade.
- Validar o boot, os testes headless e o export antes de atualizar a `main`.

## Decision

### 1. Adotar 4.8 como versão mínima e pinada

- `project.godot`: `config/features=PackedStringArray("4.8", "Forward Plus")`.
- `tools/validate.sh` e `tools/export_release.sh`: `GODOT_BIN` padrão aponta
  para `/mnt/Xray256/Godot v4.8 stable/Godot v4.8 stable`.
- `.github/workflows/ci.yml`: `GODOT_VERSION: "4.8-stable"`.
- Templates oficiais 4.8 instalados em
  `~/.local/share/godot/export_templates/4.8.stable/`.
- `export_presets.cfg` não muda: o preset Linux/X11 não fixa versão de engine.

### 2. Aceitar a migração automática de cenas e recursos

O editor 4.8 adicionou `uid` aos `ext_resource` e `unique_id` aos nós das cenas.
Esses identificadores são o formato canônico do 4.8 e reduzem o risco de
referências quebradas em futuras movimentações de arquivo. A migração também
removeu propriedades que passaram a ser iguais aos defaults (por exemplo
`fov`/`near` da câmera e `boot_splash/fullsize`).

Aceitamos o diff gerado pelo editor em vez de reescrever as cenas à mão. O
resultado foi validado pelo gate e pelo export; os arquivos passam a ficar
estáveis em futuras aberturas no 4.8.

### 3. Normalização do `project.godot`

O 4.8 regravou o arquivo no seu formato de serialização atual (eventos de input
em múltiplas linhas) e omitiu chaves iguais aos defaults. Para não perder a
política de produção, `run/max_fps=0` e `window/vsync/vsync_mode=1` foram
restaurados explicitamente com os comentários originais. Os valores continuam
sendo os padrões da engine; a diferença é que agora ficam documentados no
arquivo.

### 4. LimboAI 1.8.1 permanece

A release 1.8.x declara suporte a Godot 4.6 ou superior. A GDExtension
versionada carregou no 4.8 sem `ERROR`/`WARNING`, e os testes de HSM, setores e
pausa continuam verdes. Não há motivo para trocar a versão nem para recompilar
a biblioteca nesta rodada.

### 5. Ajuste restrito ao harness de teste de gamepad

No 4.8, um `InputEventJoypadButton` sintético com `device = -1` deixou de
acionar `ui_accept` no modo headless. Os testes `tests/runner.gd` e
`tests/ui_smoke.gd` passaram a usar `device = 0`, que corresponde ao primeiro
gamepad real. A mudança é apenas do harness: o mapa de input, o remapeamento e
o comportamento em jogo não mudaram.

### 6. Traduções regeradas, mesma fonte

O importador 4.8 regravou os `.translation` versionados em formato mais
compacto. `translations/strings.csv` continua sendo a fonte da verdade e
`tests/localization_smoke.gd` confirma cobertura, paridade de marcadores,
fallback e ausência de divergência entre CSV e binários.

## Alternatives

### Alternative 1: Continuar em 4.7.2

- **Pros:** zero churn de migração; ambiente e CI já conhecidos.
- **Cons:** o editor usado pela equipe abriria o projeto em modo de upgrade;
  CI testaria uma engine diferente da de desenvolvimento; o template ficaria
  preso em uma release anterior sem ganho de estabilidade.
- **Rejection Reason:** o custo de manutenção de duas versões é maior que o diff
  único de migração, e o gate/export já provaram a compatibilidade.

### Alternative 2: Reescrever cenas manualmente para manter o formato antigo

- **Pros:** diff menor no commit e arquivos visualmente mais próximos do 4.7.
- **Cons:** o editor 4.8 regravaria tudo na próxima edição; exigiria remover
  UIDs e `unique_id` à mão, com risco de quebrar referências.
- **Rejection Reason:** contraria o formato canônico da engine e cria retrabalho
  recorrente.

### Alternative 3: Atualizar também o LimboAI

- **Pros:** alinharia a GDExtension à engine mais recente.
- **Cons:** 1.8.1 já declara suporte a 4.6+ e passou no gate; não há release
  superior validada para o template.
- **Rejection Reason:** atualização sem necessidade aumenta o risco e o escopo
  desta tarefa.

## Consequences

### Positive

- Desenvolvimento, CI e export usam a mesma versão de engine.
- Cenas e recursos passam a usar UIDs/`unique_id` do 4.8, mais resistentes a
  reorganização de arquivos.
- Gate headless (107 verificações + smoke tests) e export Linux verdes no 4.8.
- LimboAI 1.8.1 segue funcionando sem recompilação.
- Política de FPS/vsync continua explícita no `project.godot`.

### Negative / Trade-offs

- O commit de migração tem diff grande em cenas, `.import` e `project.godot`.
- Contribuidores precisam do Godot 4.8 e dos templates 4.8.
- Comentários do `project.godot` podem ser removidos se o editor regravar o
  arquivo em uma futura alteração de configuração; a política também está
  documentada neste ADR e no README.
- Os binários `.translation` precisam ser regerados sempre que o CSV mudar,
  agora com o importador 4.8.

### Follow-ups

- Novas máquinas de desenvolvimento e o CI devem instalar 4.8 e os templates
  4.8; o guia `docs/guides/release-checklist.md` já reflete isso.
- Reavaliar o LimboAI apenas quando houver uma release que exija engine mais
  nova ou corriga um defeito que afete o template.
- Se o editor voltar a normalizar o `project.godot`, restaurar os comentários de
  política e confirmar `run/max_fps=0` e `window/vsync/vsync_mode=1`.

## Relations

- **ADR-0001:** a arquitetura de componentes e a HSM continuam iguais; muda
  apenas a versão da engine que as executa.
- **ADR-0007 / ADR-0008 / ADR-0009:** UI, preferências e localização foram
  revalidadas no 4.8 sem mudança de contrato.
- **S1-20:** implementação desta decisão (engine, CI, templates, docs e testes).
