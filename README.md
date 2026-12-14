# Horror Template — Arquitetura Baseada em Componentes

Template de projeto para games de **horror atmosférico em primeira pessoa**, construído em **Godot 4.8-stable** (Forward Plus, Jolt Physics) sobre uma arquitetura **baseada em componentes** + máquina de estados hierárquica (LimboAI).

> **Status:** template funcional. Os scripts, cenas, recursos e autoloads descritos abaixo estão implementados e validados em runtime headless. O conteúdo narrativo, a arte e o áudio são placeholders: copie o projeto e substitua-os pelo conteúdo do seu jogo.

## Propósito do Template

- **Genérico por design:** nenhum cenário, personagem, lore ou IP é fixo; o conteúdo é configurado por `Resource`s e cenas.
- **Componentes:** cada capacidade do personagem é um `Component` isolado, registrado e injetado pelo `ComponentContainer`.
- **HSM determinística:** `LimboHSM` em modo `MANUAL`, atualizado no ponto exato do pipeline do `CharacterBase`.
- **Horror sem combate:** o template assume exploração em primeira pessoa, morte narrativa e endings — sem HP, dano, inimigos ou respawn.
- **Dados separados de lógica:** itens e lore são `Resource`s consumidos por autoloads, sem regra de gameplay embutida.

## Como Usar

> Para o caminho completo de cópia, renomeação e limpeza da demo, siga
> [`docs/guides/derivar-projeto.md`](docs/guides/derivar-projeto.md).

1. Copie a pasta do projeto e ajuste `config/name` em `project.godot`.
2. Substitua `resources/character/player_definition.tres` pelo protagonista do seu jogo.
3. Crie setores a partir de `scenes/levels/sector_01.tscn` e registre-os no `LevelManager` via `SectorData`.
4. Adicione conteúdo em `resources/items/` e `resources/lore/` e instancie os gatilhos (`DeathTrigger`, `EndingTrigger`, `SectorGate`, `PickupItem`).
5. Troque as trilhas e os buses em `SoundManager` / `default_bus_layout.tres`.

### Guias passo a passo

- [`docs/guides/derivar-projeto.md`](docs/guides/derivar-projeto.md) — copiar,
  renomear, remover a demo, validar e exportar.
- [`docs/guides/como-criar-setor.md`](docs/guides/como-criar-setor.md) — cena,
  `SectorData`, registro no `LevelManager`, spawns e portas.
- [`docs/guides/itens-lore-endings.md`](docs/guides/itens-lore-endings.md) —
  itens coletáveis, cadeia de lore, morte narrativa e endings.
- [`docs/guides/localizacao.md`](docs/guides/localizacao.md) — CSV de strings,
  adicionar idioma, reimportar binários e validar traduções.
- [`docs/guides/direcao-audio-graybox.md`](docs/guides/direcao-audio-graybox.md)
  — identidade sonora, camadas, momento assinatura, mix e acessibilidade.
- [`docs/guides/release-checklist.md`](docs/guides/release-checklist.md) —
  gate, performance, export, licenças e sign-off de release.
- [`design/reference-brief.md`](design/reference-brief.md) — pilares,
  anti-pilares e o que a demo precisa demonstrar.

## Licenciamento

- **Código:** MIT (`LICENSE`). Use, modifique e redistribua, inclusive em
  projetos comerciais, mantendo o aviso de copyright.
- **Áudio placeholder:** CC0 1.0 (domínio público); detalhes e créditos em
  [`assets/audio/CREDITS.md`](assets/audio/CREDITS.md).
- **Assets substituídos:** a licença passa a ser a do asset; registre-a nos
  créditos do jogo derivado antes de publicar.
- **Dependências:** Godot Engine (MIT) e LimboAI (MIT); consulte os avisos nos
  respectivos repositórios ao distribuir.

## Validação Headless

```bash
# Gate completo: importação, boot, runner e smoke tests; falha em ERROR/WARNING
tools/validate.sh

# Runner de testes unitários e de integração
godot --headless --path . --script res://tests/runner.gd

# Smoke tests focados para depuração
godot --headless --path . --script res://tests/ui_smoke.gd
godot --headless --path . --script res://tests/content_smoke.gd
godot --headless --path . --script res://tests/audio_smoke.gd
```

`tools/validate.sh` é o gate oficial: roda `--editor --quit`, `--quit-after 3` e
a suíte, falhando se qualquer etapa retornar exit code diferente de zero ou se o
log contiver `ERROR`/`WARNING`. Os testes saem com código `0` em sucesso e `1`
em falha. Detalhes e cobertura em [`tests/README.md`](tests/README.md).

## Export de Release (Linux)

```bash
tools/export_release.sh
```

O script monta um staging limpo em `build/staging`, remove `addons/godot_ai`,
o autoload `_mcp_game_helper`, a seção `[editor_plugins]`, `tests/`, `tools/` e
o cache `.godot/`, e exporta o preset `Linux/X11` de `export_presets.cfg`. A
saída é `build/linux/HorrorTemplate.x86_64`, com logs em `build/logs/`. O
diretório de saída também contém a biblioteca do LimboAI
(`liblimboai.linux.template_release.x86_64.so`); distribua o executável e essa
biblioteca juntos.

Antes de exportar, instale os templates oficiais do Godot 4.8. O script aceita
um `.tpz` e extrai apenas os templates Linux:

```bash
GODOT_TEMPLATES_TPZ=/caminho/Godot_v4.8-stable_export_templates.tpz \
  tools/export_release.sh
```

Ou instale manualmente em
`~/.local/share/godot/export_templates/4.8.stable/`:

```bash
mkdir -p ~/.local/share/godot/export_templates/4.8.stable
unzip -j Godot_v4.8-stable_export_templates.tpz \
  "templates/linux_release.x86_64" "templates/linux_debug.x86_64" \
  -d ~/.local/share/godot/export_templates/4.8.stable
```

O binário exportado é validado automaticamente: inicia no menu, começa um novo
jogo, carrega `sector_01` e confere que o log não referencia `godot_ai` nem
`_mcp_game_helper`. A validação usa o argumento `-- --release-smoke`, tratado
pelo próprio jogo e inerte em execuções normais.

Para outro binário do Godot, use `GODOT_BIN=/caminho/para/godot`. Para preservar
o staging e inspecionar o conteúdo, use `KEEP_STAGING=1`.

## Distribuição do Template (fonte)

Para publicar o **template-fonte** (não um binário) em itch.io ou outro canal:

```bash
tools/package_template.sh
```

O script monta um staging limpo, remove `addons/godot_ai` e o autoload MCP,
preserva o guia interno como `README-completo.pt-BR.md`, coloca os READMEs
públicos na raiz (`README.md` em inglês, `README.pt-BR.md` e `README.es.md`),
gera `build/dist/HorrorTemplate-<versão>-source.zip`, o SHA-256 e valida o zip
extraído em diretório limpo com `tools/validate.sh`.

- Texto da página: [`distribution/ITCH_PAGE.md`](distribution/ITCH_PAGE.md)
  (inglês principal, pt-BR e espanhol).
- Checklist de publicação: [`distribution/PUBLISHING.pt-BR.md`](distribution/PUBLISHING.pt-BR.md).
- READMEs públicos: [`distribution/README.md`](distribution/README.md),
  [`distribution/README.pt-BR.md`](distribution/README.pt-BR.md) e
  [`distribution/README.es.md`](distribution/README.es.md).

## Repositório e CI

O projeto está versionado em git com branch `main`, tags `v1.0.0-rc.1` e
`v1.0.0`, remoto em `git@github.com:lagoliveira/horror-template.git` e branch
protection ativa. O `.gitignore` exclui `.godot/`, `build/`, logs e temporários.
O addon `addons/godot_ai/` é versionado para que o clone de desenvolvimento
funcione, mas `tools/export_release.sh` o remove do staging — ele nunca entra no
binário publicado.

O workflow [`.github/workflows/ci.yml`](.github/workflows/ci.yml) roda em push,
pull request e execução manual:

1. **Gate headless:** baixa o Godot 4.8 pinado e executa `tools/validate.sh`.
2. **Export Linux:** baixa os templates oficiais, roda `tools/export_release.sh`
   e publica o binário como artefato.

Para validar um clone limpo localmente, basta rodar o gate com o binário do
Godot disponível:

```bash
GODOT_BIN=/caminho/para/godot tools/validate.sh
```

## Acessibilidade e Preferências

`SettingsManager` persiste as preferências do jogador em `user://settings.cfg`. O
painel `scenes/ui/options_menu.tscn` é reutilizado no menu principal e na pausa e
organiza os ajustes em três abas: **Áudio**, **Controles** e **Acessibilidade**.
O botão “Restaurar padrões” volta todos os valores ao estado inicial.

- **Escala de texto (100%–150%):** `scripts/ui/ui_scale.gd` multiplica o tamanho
  base das fontes por meio de overrides de tema. O tamanho original fica em
  metadado, então reaplicar a escala não acumula. O fallback global de fonte
  também é ajustado.
- **Remapeamento de teclas e gamepad:** frente, trás, esquerda, direita,
  correr, interagir, lanterna e status têm colunas separadas para teclado e
  gamepad. Teclas usam o código físico; botões do controle são mapeados no
  `InputMap`. Os eixos analógicos (sticks e gatilhos) e o mouse permanecem
  fixos, então o controle continua funcionando pelos analógicos. Se uma entrada
  já pertence a outra ação remapeável, as duas trocam; `Esc` cancela a captura.
  A navegação de menus (`ui_accept`/`ui_cancel`) e as ações `pause`/`zoom`
  continuam fixas.
- **Reduzir movimento:** desliga bob, sway e shake da câmera, sem alterar o
  gameplay ou a velocidade de movimento.
- **Legendas de narração:** `LoreEntry.audio` toca no bus `UI`. Com as legendas
  ligadas, o corpo do lore permanece visível; com elas desligadas, o texto de
  entradas com áudio é ocultado (lore somente texto continua sempre visível).
- **Persistência:** escala, redução de movimento, legendas, teclas e botões de
  gamepad são gravados ao fechar o painel e reaplicados no boot.
- **Resoluções:** o layout foi validado em 1080p e 720p, com escala de texto em
  100% e 150%. As abas usam rolagem vertical e seguem o foco do teclado quando o
  conteúdo não cabe.

## Localização

O template já vem com **português do Brasil (fonte e fallback), inglês e
espanhol**. A arquitetura está no
[ADR-0009](docs/architecture/adr-0009-arquitetura-de-localizacao.md) e o passo a
passo em [`docs/guides/localizacao.md`](docs/guides/localizacao.md).

- **Fonte:** `translations/strings.csv` com colunas `keys,pt_BR,en,es`. O Godot
  importa e gera `strings.<locale>.translation`; os binários são versionados para
  o export não depender do editor.
- **Chaves, não texto:** cenas (`text`, `interaction_prompt`) e recursos
  player-facing (`display_name`, `description`, `title`, `body`) guardam chaves;
  labels de cena são traduzidos pelo próprio Godot e scripts dinâmicos usam
  `tr()`.
- **Seletor em runtime:** a aba **Acessibilidade** do painel de opções tem **Idioma**
  (Automático, Português, English, Español). A escolha aplica na hora em menus,
  HUD, lore e opções, e persiste em `user://settings.cfg`.
- **Fallback:** qualquer locale não suportado (inclusive `pt_PT`) resolve para
  `pt_BR`; o modo automático mapeia `pt*`/`es*`/`en*` do sistema.
- **Validação:** `tests/localization_smoke.gd` (no gate) confere cobertura nos
  três idiomas, paridade de `%s`/`%d`, fallback, chaves em cenas/recursos e
  divergência entre CSV e `.translation`.

## Áudio Placeholder

O áudio de demonstração é sintetizado localmente e dedicado ao domínio público
(CC0). `SoundManager` carrega os WAVs de `assets/audio/` por padrão, então o
template já inicia com trilhas de menu/gameplay/game over/ending, SFX de UI,
foco/coleta/porta/stingers, ambiência por setor e passos com variações; o
`AudioComponent` do Player recebe o stream de passos.

- **Buses** (`default_bus_layout.tres`): `Music` em -12 dB, `SFX` em -4 dB, `UI`
  em -8 dB e `Ambience` em -18 dB, todos enviando para `Master` (0 dB + limitador).
- **Volumes do jogador:** `SettingsManager` aplica multiplicadores sobre esses
  valores; 0% silencia o bus e o ajuste persiste em `user://settings.cfg`.
- **Trilhas em loop:** `menu_loop.wav` e `gameplay_loop.wav`, com
  `edit/loop_mode=2` (Forward) no `.import`. Música e ambiência usam loop;
  one-shots usam QOA.
- **Créditos e licenças:** `assets/audio/CREDITS.md`.
- **Regenerar:** `python3 tools/generate_audio_placeholders.py` e reimportar no
  editor. A validação headless confere streams, loops, volumes e roteamento; o
  balanço final do mix ainda exige escuta manual.

## Decisões de Arquitetura (ADRs)

Cada ADR registra uma decisão estrutural, as alternativas consideradas e as consequências. Este README é a visão geral; em caso de divergência, o ADR específico vence. Os documentos ficam em `docs/architecture/`.

| ADR | Tema | Status | Data |
|---|---|---|---|
| [0001](docs/architecture/adr-0001-componentes-e-hsm.md) | Componentes de personagem, HSM e camadas de física | Aceito | 2026-11-26 |
| [0002](docs/architecture/adr-0002-pipeline-de-input-e-atualizacao.md) | Pipeline de input/atualização, ownership de movimento e mapa de input | Aceito | 2026-11-26 |
| [0003](docs/architecture/adr-0003-fronteiras-dos-autoloads.md) | Fronteiras e ordem dos autoloads | Aceito | 2026-11-26 |
| [0004](docs/architecture/adr-0004-morte-e-ending-sem-combate.md) | Morte e ending sem combate | Aceito | 2026-11-26 |
| [0005](docs/architecture/adr-0005-fluxo-de-cenas-e-setores.md) | Fluxo de cenas, setores e estado de sessão | Aceito | 2026-11-26 |
| [0006](docs/architecture/adr-0006-itens-e-lore.md) | Itens e lore | Aceito | 2026-11-26 |
| [0007](docs/architecture/adr-0007-fluxo-de-ui-e-pausa.md) | Fluxo de UI, menus e pausa | Aceito | 2026-12-11 |
| [0008](docs/architecture/adr-0008-preferencias-e-opcoes.md) | Preferências do jogador, painel de opções e acessibilidade base | Aceito | 2026-12-09 |
| [0009](docs/architecture/adr-0009-arquitetura-de-localizacao.md) | Arquitetura de localização (CSV, locales e fallback) | Aceito | 2026-12-11 |
| [0010](docs/architecture/adr-0010-atualizacao-godot-4-8.md) | Atualização da engine para Godot 4.8 | Aceito | 2026-12-12 |
| [0011](docs/architecture/adr-0011-momento-assinatura.md) | Momento assinatura e espera do ending automático | Aceito | 2026-12-12 |

### Resumo das decisões

1. **Componentes + HSM** — todo comportamento de personagem é um `Component` (Node) registrado por `ComponentContainer`; `CharacterBase` é o composition root e dono do pipeline; `LimboHSM` roda em `MANUAL`.
2. **Input e movimento** — `InputComponent` é o único leitor de input; `MovementComponent` é o único dono de `move_and_slide()`; estados produzem intenção; o gameplay só roda em `RUNNING`.
3. **Autoloads** — `EventBus` → `ItemManager` → `GameManager` → `SoundManager` → `SettingsManager`; `_mcp_game_helper` é ferramenta de dev e fica fora do jogo.
4. **Morte/ending** — sem HP, dano, respawn ou retry; gatilhos narrativos/ambientais chamam `GameManager`, que orquestra estado e UI.
5. **Cenas/setores** — `main_menu.tscn` é a cena inicial; `game.tscn` é o composition root do gameplay, com `LevelManager` carregando setores e mantendo o player; cada dado de sessão tem um único dono.
6. **Itens e lore** — dados em `ItemDefinition`/`LoreEntry`; `ItemManager` faz registro/coleta/lookup e calcula lore completo; `GameManager` avalia a condição de ending.
7. **UI e pausa** — `game.tscn` concentra as telas em uma `UILayer`; `GameManager` diferencia pausa de `menu` e de `lore`; opções são uma cena reutilizada; ending avaliado sob pausa fica pendente até a retomada.
8. **Localização** — dados guardam chaves; `translations/strings.csv` é a fonte (`pt_BR`, `en`, `es`); fallback `pt_BR`; o idioma é preferência persistida e aplicado em runtime pelo `TranslationServer`.

### Pontos que exigem sign-off

- **ADR-0001**: numeração das camadas de física (1–6) e o formato de `physics_layers` (nomes semânticos → bits).
- **ADR-0002**: aceitar o atraso de um frame entre o yaw da câmera e a direção de movimento.
- **ADR-0002**: aceitar o mapa de input canônico (incluindo `run`, `flashlight` e `zoom`).
- **ADR-0004**: aceitar que a morte é sempre narrativa e não há retry.
- **ADR-0005**: aceitar `LevelManager` como dono de `visited_sectors`/`current_sector_id`.
- **ADR-0006**: aceitar que `GameManager` consulta `ItemManager` em runtime para avaliar lore completo e endings.
- **ADR-0007**: aceitar `GameManager` como dono da máquina de UI/pausa, com o motivo de pausa como `StringName` (`menu`/`lore`) e as telas em uma única `UILayer`.

### Convenções dos ADRs

- Formato: `adr-[NNNN]-[slug-em-português].md`, numeração sequencial.
- Seções obrigatórias: Status, Date, Context, Decision, Architecture Diagram, Key Interfaces, Alternatives Considered, Consequences, Performance Implications, Migration Plan, Validation Criteria, Related Decisions.
- Status possíveis: `Proposto`, `Aceito`, `Substituído`, `Rejeitado`.
- Uma decisão não é reescrita: quando muda, cria-se um novo ADR que substitui o anterior e atualiza-se o Status do antigo para `Substituído por ADR-XXXX`.

## Escopo de Referência (Demo)

| Item | Escopo |
|---|---|
| Setores | 2 conectados na demo; o jogo derivado pode adicionar mais |
| Duração | 5–10 min na demo |
| Protagonista | 1 |
| Combate | Nenhum |
| Inimigos | Nenhum; a ameaça é o ambiente e o vazio |
| Morte | Inevitável, sem respawn e sem retry |

> O escopo acima descreve a demo do template; pilares e anti-pilares estão em
> [`design/reference-brief.md`](design/reference-brief.md). O template não impõe
> duração, quantidade de setores nem narrativa ao jogo derivado. Persistência:
> nenhuma (sessão única). A localização base já acompanha o template
> (`pt_BR`, `en`, `es`) e pode ser estendida pelo jogo derivado. A base de
> acessibilidade (texto, controles, movimento e legendas) está implementada;
> ajustes finos de contraste e leitor de tela continuam sob responsabilidade do
> jogo derivado.

---

## Conteúdo de Demonstração (S1-04)

O projeto inclui um percurso mínimo que prova o loop completo sem arte final:

| Elemento | Onde | Função |
|---|---|---|
| `sector_01.tscn` | `scenes/levels/` | Sala fechada (paredes, teto, pilares e iluminação) com os dois itens, o `SectorGate` para o setor 02, um `DeathTrigger` no vão do piso e o `SignatureMoment` da passagem. |
| `sector_02.tscn` | `scenes/levels/` | Sala de saída com `EndingTrigger` alternativo (`ending_escape`) e gate de volta ao setor 01. |
| `item_a.tres` / `item_b.tres` | `resources/items/` | “Cartão de Acesso” e “Fita Cassete”; cada um registra uma `LoreEntry`. |
| `lore_a.tres` / `lore_b.tres` | `resources/lore/` | `lore_b` exige `lore_a` e declara `ending_id = &"ending_truth"`. |
| `pickup_item.tscn` | `scenes/items/` | Cena reutilizável de item coletável (Area3D + malha + luz sutil). |

Cadeia de progressão:

1. Coletar o item A desbloqueia `lore_a` e pausa o jogo no leitor.
2. Coletar o item B desbloqueia `lore_b`; como `lore_b` exige `lore_a` e declara `ending_truth`, o ending fica pendente (ADR-0006).
3. Ao fechar o leitor, o `SignatureMoment` abre o painel da passagem, apaga a luz fria, corta a ambiência e toca um som distante; o jogo permanece em `RUNNING` por `ending_hold_seconds` (3,2 s) para que a reação seja percebida antes do ending automático (ADR-0011).
4. O `EndingTrigger` do setor 02 demonstra a rota explícita de ending (`ending_escape`, ADR-0004). O gate continua interativo durante todo o percurso.
5. O `DeathTrigger` do setor 01 demonstra o game over narrativo.
6. Os gates demonstram troca de setor com reposicionamento do Player, sem recriar a cena de jogo.

O percurso é coberto por `tests/content_smoke.gd`; a duração de 5–10 min depende da exploração e do conteúdo narrativo que o jogo derivado adicionar.

---

## Hierarquia de Diretórios

```
<seu-projeto>/
├── project.godot
├── export_presets.cfg            # Preset Linux/X11 (staging limpo via tools/export_release.sh)
├── .gitignore                    # .godot/, build/, *.log, *.tmp
├── .github/workflows/ci.yml      # Gate headless + export Linux
├── icon.svg                      # Ícone próprio do template
│
├── build/                        # Gerado: binário de release, logs e staging temporário
│
├── addons/
│   ├── godot_ai/                 # Ferramenta de desenvolvimento (MCP; excluir do export)
│   └── limboai/                  # GDExtension: HSM e behavior trees
│
├── assets/
│   ├── audio/                    # Ambiente, itens e UI (não há IA/inimigos)
│   ├── branding/                 # Splash e marca do template
│   ├── fonts/
│   ├── models/
│   ├── textures/
│   └── ui/
│
├── design/
│   └── reference-brief.md        # Pilares, anti-pilares e escopo da demo
│
├── docs/
│   ├── architecture/             # ADRs e decisões arquiteturais
│   └── guides/                   # Derivação, setor, itens/lore/endings, localização e release
│
├── resources/                    # Dados (.tres) e scripts de Resource
│   ├── character/
│   │   ├── character_definition.gd
│   │   ├── movement_data.gd
│   │   └── player_definition.tres
│   ├── items/
│   │   ├── item_a.tres
│   │   └── item_b.tres
│   ├── levels/
│   │   ├── sector_01_data.tres
│   │   ├── sector_02_data.tres
│   │   └── sector_data.gd
│   └── lore/
│       ├── lore_a.tres
│       └── lore_b.tres
│
├── scenes/
│   ├── items/
│   │   └── pickup_item.tscn
│   ├── levels/
│   │   ├── sector_01.tscn
│   │   └── sector_02.tscn
│   ├── main/                     # game.tscn (composition root)
│   ├── player/                   # player.tscn
│   └── ui/                       # main_menu, hud, pause_menu, game_over, ending, lore_reader
│
├── scripts/
│   ├── autoload/                 # Autoloads de jogo
│   ├── characters/
│   │   ├── character_base.gd
│   │   ├── character_context.gd
│   │   ├── input_state.gd
│   │   └── player/
│   │       └── player.gd
│   ├── components/
│   │   ├── component.gd
│   │   ├── component_container.gd
│   │   ├── audio/
│   │   │   └── audio_component.gd
│   │   ├── camera/
│   │   │   └── camera_component.gd
│   │   ├── item/
│   │   │   └── item_component.gd
│   │   ├── input/
│   │   │   └── input_component.gd
│   │   ├── interaction/
│   │   │   └── interaction_component.gd
│   │   ├── light/
│   │   │   └── light_component.gd
│   │   └── movement/
│   │       └── movement_component.gd
│   ├── state_machine/
│   │   ├── character_state_machine.gd
│   │   └── states/
│   │       ├── character_limbo_state.gd
│   │       ├── idle_state.gd
│   │       └── move_state.gd
│   ├── dev/                      # Debug, cheats e utilidades
│   ├── environment/              # Triggers, portas e scripts de ambiente (base PlayerTriggerArea)
│   ├── items/                    # ItemDefinition, PickupItem, efeitos
│   ├── lore/                     # LoreEntry e recursos de lore
│   ├── main/                     # game.gd, level_manager.gd (composition root)
│   ├── physics/                  # physics_layers.gd (nomes → bits)
│   └── ui/                       # main_menu, hud, pause_menu, game_over, ending, lore_reader
│
├── tests/                        # Runner e smoke tests headless (S1-06)
├── tools/                        # validate.sh, export_release.sh e geradores
└── translations/                 # CSV de strings + .translation importados (pt_BR, en, es)
```

---

## Arquitetura

### Padrão: Componentes + Máquina de Estados Hierárquica (LimboAI)

O projeto segue uma arquitetura baseada em **componentes** onde cada funcionalidade é isolada em um `Component` independentemente testável, e uma **máquina de estados** (LimboAI `LimboHSM`) gerencia as transições de comportamento do personagem.

**Regra de ouro:** estados decidem *intenção*; componentes executam *capacidade*. O `CharacterBase` é o composition root e o único dono do pipeline de atualização. `ComponentContainer` apenas registra e injeta dependências; não agenda processamento.

### Fluxo de Inicialização

```
CharacterBase._ready()
  ├── _validate_definition()        # Falha explícita se CharacterDefinition estiver ausente
  ├── _apply_definition_config()     # Aplica physics_layers do CharacterDefinition
  ├── _initialize_context()          # Cria CharacterContext (RefCounted)
  ├── _initialize_components()       # ComponentContainer registra todos os Component filhos
  │   └── ComponentContainer.initialize()
  │       └── Para cada Component filho:
  │           ├── valida component_id() único
  │           ├── component.initialize(character, context, container)
  │           └── component.on_initialized()
  ├── _on_character_ready()          # Chama on_character_ready() em todos os componentes
  └── _initialize_state_machine()    # CharacterStateMachine.initialize(self) + set_active(true)
	  └── _setup_state_machine()     # Define update_mode = MANUAL, adiciona transições/guards
```

### Fluxo de Processamento (por frame)

O gameplay roda em `_physics_process` para manter física e HSM no mesmo tick. O look da câmera é aplicado em `_process` para suavidade visual.

```
CharacterBase._physics_process(delta)
  └── _run_gameplay_pipeline(delta)          # ordem única e determinística
	  ├── 1. InputComponent.collect()         # único leitor de Input/eventos
	  ├── 2. CharacterStateMachine.update(delta)  # update_mode = MANUAL
	  ├── 3. MovementComponent.physics_step(delta) # único dono de move_and_slide()
	  ├── 4. InteractionComponent.evaluate()  # foco + hold
	  └── 5. AudioComponent / LightComponent.update_from_context(delta)

CharacterBase._process(delta)
  └── CameraComponent.update_look(delta)      # consome look_delta acumulado pelo InputComponent
```

Componentes que não têm fase específica no pipeline podem implementar `_physics_process_component(delta)`; o `CharacterBase` os executa ao final do pipeline de física, em ordem de registro. Os componentes centrais expõem métodos explícitos (`collect`, `physics_step`, `evaluate`, `update_from_context`, `update_look`). O mesmo vale para `_process_component(delta)` no pipeline visual, se necessário.

`CharacterStateMachine` **não** sobrescreve `_update()`: ele é um `LimboHSM`, não um estado-folha. Os estados `IdleState` e `MoveState` implementam `_enter()`, `_exit()` e `_update(delta)` e disparam eventos (`&"to_move"`, `&"to_idle"`).

---

## Autoloads

> **Status:** implementado. Os cinco autoloads de jogo estão registrados em `project.godot` nesta ordem, depois de `_mcp_game_helper` — ferramenta de desenvolvimento do addon Godot AI que **não faz parte da arquitetura do jogo** e deve ser excluída do export ou removida no build de release.

A ordem de carregamento é:

| Ordem | Nome | Caminho | Função |
|---|---|---|---|
| 1 | `EventBus` | `scripts/autoload/event_bus.gd` | Barramento de sinais globais; sem estado e sem lógica de jogo |
| 2 | `ItemManager` | `scripts/autoload/item_manager.gd` | Registro de `ItemDefinition`, coleta, efeitos, lookup e desbloqueio de lore |
| 3 | `GameManager` | `scripts/autoload/game_manager.gd` | Estado global (`BOOT → MENU → RUNNING → PAUSED → GAME_OVER / ENDING`) e transições de alto nível (menu ↔ jogo ↔ ending); setores ficam no `LevelManager` (ADR-0005) |
| 4 | `SoundManager` | `scripts/autoload/sound_manager.gd` | Sons de UI, música por contexto e roteamento de buses |
| 5 | `SettingsManager` | `scripts/autoload/settings_manager.gd` | Preferências persistentes: volumes por bus, sensibilidade, inverter Y, FOV, escala de texto, redução de movimento, legendas, teclas e botões de gamepad |

Regras:
- `EventBus` carrega primeiro e não depende de nenhum outro autoload.
- `ItemManager` carrega antes de `GameManager`, pois `GameManager` consulta `ItemManager.get_ready_ending_ids()`/`has_lore()` ao avaliar a progressão de lore.
- Nenhum autoload referencia outro em `_init()`; conexões são feitas em `_ready()`.
- `SoundManager` reage a `EventBus.game_state_changed` (emitido pelo `GameManager`) e a eventos do `EventBus`; não duplica o estado do jogo.
- `SettingsManager` não referencia outros autoloads; a câmera resolve a leitura por frame (ADR-0008).
- `ItemManager` não é dono da UI nem do leitor de lore; ele apenas fornece dados.
- Detalhes em `docs/architecture/adr-0003-fronteiras-dos-autoloads.md`.

---

## Sistema de Componentes

### Padrão canônico

O sistema de componentes é a única forma de adicionar comportamento a um personagem. As regras abaixo valem para todo `Component` de personagem e devem ser seguidas por qualquer código ou documento novo.

1. **Herança**: todo componente de personagem estende `Component` (`scripts/components/component.gd`) e declara `class_name` em PascalCase.
2. **Identidade**: todo componente implementa `component_id() -> StringName` com um ID PascalCase único (ex.: `&"Movement"`, `&"Camera"`). O `ComponentContainer` rejeita IDs duplicados.
3. **Composição na cena**: componentes são nós filhos do `ComponentContainer`. O container descobre os filhos, valida os IDs, registra e injeta `character`, `context` e `container`. O container **não** chama `_process`/`_physics_process` automaticamente.
4. **Sem exports dedicados no CharacterBase**: o personagem não declara `movement_component`, `camera_component` etc. O acesso é sempre `character.component(&"ID")` ou `container.get_component(&"ID")`. Componentes podem ter exports próprios (ex.: `CameraComponent` referencia `CameraRig`/`Camera3D`).
5. **Ciclo de vida**: `initialize(character, context, container)` → `on_initialized()` → `on_character_ready()` → `_physics_process_component(delta)` / `_process_component(delta)` (opcionais, chamados pelo pipeline do `CharacterBase`).
6. **Dependências entre componentes**: usar `container.get_component(&"ID")`; nunca `get_node()` para localizar outro componente.
7. **Componentes opcionais**: a presença do nó na cena define se o verbo existe. O consumidor deve tratar `null` quando o componente não estiver presente.
8. **Ownership de input**: somente `InputComponent` lê `Input`/`InputEvent` e escreve `InputState` no `CharacterContext`. Nenhum outro componente ou estado chama `Input.*`.
9. **Ownership de movimento**: somente `MovementComponent` chama `character.move_and_slide()`. Estados escrevem `context.move_intent`; não aplicam física.
10. **Ownership de câmera**: `CameraComponent` é a única lógica que altera `CameraRig`/`Camera3D`; `CameraRig` é um nó de cena, não um componente.

### Classe Base: `Component` (`scripts/components/component.gd`)

```gdscript
extends Component
class_name MeuComponente

func component_id() -> StringName:
	return &"MeuComponente"

func on_initialized() -> void:
	# Chamado após initialize()
	pass

func on_character_ready() -> void:
	# Chamado quando o personagem está completamente pronto
	pass

func _physics_process_component(delta: float) -> void:
	# Opcional: chamado pelo pipeline de física do CharacterBase
	pass

func _process_component(delta: float) -> void:
	# Opcional: chamado pelo pipeline visual, se necessário
	pass
```

### Componentes de Personagem

| Componente | ID | Arquivo | Função |
|---|---|---|---|
| `CameraComponent` | `&"Camera"` | `scripts/components/camera/camera_component.gd` | Primeira pessoa: yaw/pitch, zoom e alvo de interação |
| `MovementComponent` | `&"Movement"` | `scripts/components/movement/movement_component.gd` | Movimentação física terrestre (caminhada/corrida), gravidade, direção relativa à câmera |
| `InteractionComponent` | `&"Interaction"` | `scripts/components/interaction/interaction_component.gd` | Foco + hold para interação contextual |
| `ItemComponent` | `&"Item"` | `scripts/components/item/item_component.gd` | Itens na mão e a mão da câmera |
| `LightComponent` | `&"Light"` | `scripts/components/light/light_component.gd` | Lanterna: liga/desliga, óleo e feixe |
| `AudioComponent` | `&"Audio"` | `scripts/components/audio/audio_component.gd` | Sons do passo e da respiração, atrelados ao movimento |
| `InputComponent` | `&"Input"` | `scripts/components/input/input_component.gd` | Lê todas as entradas (movimento, look, interação, pausa) e publica a intenção de pausa |


### Componentes Espaciais (fora do ComponentContainer)

Não há componentes espaciais de combate no template (sem combate,
sem hitboxes, sem hurtboxes). `CameraRig` e `Camera3D` são nós de cena
controlados pelo `CameraComponent`; não são componentes independentes.

---

## Máquina de Estados (LimboAI HSM)

### Estrutura

`CharacterStateMachine` (`scripts/state_machine/character_state_machine.gd`) estende `LimboHSM` e gerencia estados de locomoção:

```
CharacterStateMachine (LimboHSM)  # update_mode = MANUAL
├── IdleState   (LimboState)
└── MoveState   (LimboState)
```

### Ciclo de vida

```
CharacterBase._setup_state_machine()
  ├── _state_machine.update_mode = LimboHSM.UpdateMode.MANUAL
  ├── _state_machine.add_transition(idle, move, &"to_move")
  ├── _state_machine.add_transition(move, idle, &"to_idle")
  ├── _state_machine.initialize(self)
  └── _state_machine.set_active(true)
```

`CharacterBase._physics_process()` chama `_state_machine.update(delta)` no ponto definido do pipeline. O HSM **não** é atualizado automaticamente (modo `MANUAL`), o que garante ordem determinística com os componentes.

### Transições

| De | Para | Evento | Gatilho (avaliado no estado) |
|---|---|---|---|
| Idle | Move | `&"to_move"` | `context.input_state.move != Vector2.ZERO` |
| Move | Idle | `&"to_idle"` | `context.input_state.move == Vector2.ZERO` |

Os estados disparam eventos em `_update(delta)`; guards opcionais podem ser registrados em `add_transition(..., guard)`. `CharacterStateMachine` não sobrescreve `_update()`.

---

## Hierarquia de Scripts

### Herança de Classes

```
CharacterBody3D
└── CharacterBase (scripts/characters/character_base.gd)
	└── Player (scripts/characters/player/player.gd)

Node
└── Component (scripts/components/component.gd)
	├── CameraComponent
	├── MovementComponent
	├── InteractionComponent
	├── ItemComponent
	├── LightComponent
	├── AudioComponent
	└── InputComponent

Node
└── ComponentContainer (scripts/components/component_container.gd)

RefCounted
└── CharacterContext (scripts/characters/character_context.gd)

LimboHSM
└── CharacterStateMachine (scripts/state_machine/character_state_machine.gd)

LimboState
└── CharacterLimboState
	├── IdleState
	└── MoveState

Resource
├── CharacterDefinition (resources/character/character_definition.gd)
├── ItemDefinition (scripts/items/item_definition.gd)
├── LoreEntry (scripts/lore/lore_entry.gd)
├── MovementData (resources/character/movement_data.gd)
└── SectorData (resources/levels/sector_data.gd)

Node (Autoloads)
├── EventBus
├── GameManager
├── ItemManager
├── SettingsManager
└── SoundManager
```

> `CameraRig` (Node3D) e `Camera3D` são nós de cena controlados por `CameraComponent`; não são componentes.

---

## Hierarquia de Cenas

### player.tscn

```
Player (CharacterBody3D) [player.gd]
├── Components (Node) [component_container.gd]
│   ├── CameraComponent (Node) [camera_component.gd]
│   ├── MovementComponent (Node) [movement_component.gd]
│   ├── InteractionComponent (Node) [interaction_component.gd]
│   ├── ItemComponent (Node) [item_component.gd]
│   ├── LightComponent (Node) [light_component.gd]
│   ├── AudioComponent (Node) [audio_component.gd]
│   └── InputComponent (Node) [input_component.gd]
├── CharacterStateMachine (LimboHSM) [character_state_machine.gd]
│   ├── IdleState (LimboState) [idle_state.gd]
│   └── MoveState (LimboState) [move_state.gd]
├── CameraRig (Node3D)
│   └── Camera3D
├── CollisionShape3D (CapsuleShape3D)
└── PlayerMesh (Node3D)
```

> O `CharacterDefinition` é atribuído no `Player` via `@export var definition: CharacterDefinition` (ex.: `resources/character/player_definition.tres`). A árvore acima omite a linha de recurso por brevidade.

## Sistema de Recursos (Resources)

### CharacterDefinition (`resources/character/character_definition.gd`)

Recurso que define a identidade e configuração de um personagem:

| Propriedade | Tipo | Categoria | Consumidor |
|---|---|---|---|
| `character_id` | StringName | Identity | `CharacterContext`/`is_valid()` |
| `display_name` | String | Identity | Documentação/UI opcional |
| `description` | String (multiline) | Identity | Documentação/UI opcional |
| `movement` | MovementData | Data | `MovementComponent` |
| `physics_layers` | Dictionary | Configurability | `CharacterBase` (nomes → bits; ADR-0001, seção 6) |

> Campos reservados sem consumidor (`stats`, `stamina`, `input_profile` e
> `camera_mode`) e os recursos `CharacterStats`/`StaminaData` foram removidos no
> S1-14. Novos campos só entram com consumidor definido e justificativa.

### LoreEntry (`scripts/lore/lore_entry.gd`)

Recurso de texto narrativo que também carrega a progressão de lore, sem uma classe separada de progressão:

| Propriedade | Tipo | Função |
|---|---|---|
| `id` | StringName | ID estável em snake_case; obrigatório |
| `subject_id` | StringName | Agrupa entradas do mesmo personagem, vítima ou evento |
| `title` / `body` | String | Texto exibido pelo `LoreReader` |
| `required_lore_ids` | Array[StringName] | Lore que precisa estar desbloqueado para a entrada ficar completa |
| `ending_id` | StringName | Ending solicitado quando a entrada está completa; vazio = nenhum |
| `audio` | AudioStream | Narração opcional |

`ItemManager.is_lore_complete()` calcula a conclusão, `get_ready_ending_ids()` lista os endings prontos e o `GameManager` reage a `EventBus.lore_unlocked` para chamar `trigger_ending()`. O `LoreReader` apenas renderiza `title`/`body`.

### Resources de Dados

- `resources/character/movement_data.gd` — Dados de movimentação
- `resources/levels/sector_data.gd` — Dados de setor (S1-14 removeu `CharacterStats` e `StaminaData` por falta de consumidor)

Os arquivos `.tres` de dados ficam no mesmo diretório dos scripts de `Resource` (ex.: `resources/character/player_definition.tres`).

---

## Mapa de Input

> Definição canônica em `docs/architecture/adr-0002-pipeline-de-input-e-atualizacao.md` (seção 7). O mapa abaixo é a referência rápida; ao divergir, o ADR vence.

| Ação | Tipo | Teclado/Mouse | Gamepad |
|---|---|---|---|
| `move_forward` | Ação / JoyAxis | W | Axis 1, `-1` (stick esquerdo ↑) |
| `move_backward` | Ação / JoyAxis | S | Axis 1, `+1` (stick esquerdo ↓) |
| `move_left` | Ação / JoyAxis | A | Axis 0, `-1` (stick esquerdo ←) |
| `move_right` | Ação / JoyAxis | D | Axis 0, `+1` (stick esquerdo →) |
| `look_left` | JoyAxis / Mouse motion | Mouse `-X` | Axis 2, `-1` |
| `look_right` | JoyAxis / Mouse motion | Mouse `+X` | Axis 2, `+1` |
| `look_up` | JoyAxis / Mouse motion | Mouse `-Y` | Axis 3, `-1` |
| `look_down` | JoyAxis / Mouse motion | Mouse `+Y` | Axis 3, `+1` |
| `run` | Ação / JoyAxis | Shift | Axis 5, `+1` (gatilho direito) |
| `interact` | Ação | E | Button 2 (X/Square) |
| `check_status` | Ação | T | Button 1 (B/Circle) |
| `pause` | Ação | Escape | Button 6 (Start) |
| `flashlight` | Ação | F | Button 3 (Y/Triangle) |
| `zoom` | Ação | Right Mouse | Button 10 (Right Shoulder) |

> Mouse look não é uma ação de `InputMap`: é tratado por `InputEventMouseMotion` no `InputComponent`. Deadzone dos analógicos de movimento/look: `0.2`; gatilhos: `0.5`. `ui_accept`/`ui_cancel` continuam nativas. Os eventos físicos de `interact` também são espelhados em `ui_accept`, então E e o botão de interação do gamepad confirmam o controle focado nos menus.

---

## Dependências

### Addons

| Addon | Versão | Função |
|---|---|---|
| [LimboAI](https://github.com/limbonaut/limboai) | v1.8.1 (GDExtension; requer Godot 4.6+) | Máquina de estados hierárquica (HSM) e behavior trees |
| [Godot AI](https://github.com/hi-godot/godot-ai) | v4.4.2 | Plugin MCP para assistente de IA no editor; requer `uv`; **excluir do export** |

### Engine

- Godot 4.8-stable
- Jolt Physics (engine de física 3D)
- Forward Plus (renderer)

### Testes

- `tests/runner.gd` concentra os casos unitários e de integração; `tools/validate.sh` é o gate headless que falha em `ERROR`/`WARNING`.
- Smoke tests focados: `tests/ui_smoke.gd` (fluxo de UI), `tests/content_smoke.gd` (conteúdo do loop), `tests/settings_smoke.gd` (preferências), `tests/localization_smoke.gd` (traduções), `tests/accessibility_smoke.gd` (acessibilidade) e `tests/audio_smoke.gd` (streams, buses e roteamento).
- O export de release é validado pelo modo `--release-smoke` no binário final.

---

## Convenções de Nomenclatura

| Elemento | Convenção | Exemplo |
|---|---|---|
| Scripts GDScript | snake_case | `character_base.gd` |
| Classes (`class_name`) | PascalCase | `CharacterBase`, `MovementComponent` |
| Component IDs | PascalCase StringName | `&"Movement"`, `&"Camera"` |
| Transições de estado | snake_case StringName | `&"to_move"`, `&"to_idle"` |
| Cenas | snake_case | `player.tscn`, `game.tscn` |
| Resources (`.tres`) | snake_case | `player_definition.tres` |
| Pastas | snake_case | `state_machine/`, `scripts/` |

---

### Implementado

- Componentes de personagem: câmera, movimento, interação, item, luz, áudio e input.
- Pipeline determinístico do `CharacterBase` e HSM LimboAI em `MANUAL`.
- Autoloads de jogo: `EventBus`, `ItemManager`, `GameManager`, `SoundManager`, `SettingsManager`.
- Recursos de dados: `CharacterDefinition`, `MovementData`, `SectorData`, `ItemDefinition`, `LoreEntry`.
- Gatilhos de ambiente: `DeathTrigger`, `EndingTrigger`, `SectorGate`, `PickupItem`.
- `main_menu.tscn` como cena inicial, com Novo Jogo, Opções e Sair; painel de opções reutilizado na pausa, com abas de áudio, controles e acessibilidade.
- Acessibilidade base: escala de texto 100%–150%, remapeamento de teclado e gamepad das oito ações principais, redução de bob/shake e legendas para lore com narração.
- Localização: `pt_BR` (fonte/fallback), `en` e `es` via `translations/strings.csv`; UI, prompts, placas, itens, lore, setores e labels de gamepad usam chaves; seletor de idioma em runtime persistido em `user://settings.cfg`.
- Fluxo de UI em `game.tscn`: `HUD`, `LoreReader`, `PauseMenu`, `GameOverScreen` e `EndingScreen`.
- `GameManager` com pausa por motivo (`menu`/`lore`), ending pendente e restart a partir de pausa/morte/ending.
- Conteúdo de demonstração em dois setores: 2 itens, 2 entradas de lore, `SectorGate`, `DeathTrigger` e `EndingTrigger`.
- Suíte headless com runner, smoke tests de UI/conteúdo/áudio e gate `tools/validate.sh`.
- Pipeline de export Linux/X11 com staging isolado das ferramentas de dev e validação do binário exportado.
- InputMap completo com teclado e gamepad; `interact` também confirma o controle focado nos menus.

### O que falta implementar (conteúdo, não arquitetura)

- Conteúdo do jogo derivado: arte final, áudio, narrativa longa, UI final e endings próprios. A demo usa graybox e textos de exemplo.

### Pendente

**Resolvido na revisão dos ADRs:**

- [x] `CharacterContext` e `InputState` — ADR-0002.
- [x] `Interactable`, `ItemDefinition` e `LoreEntry` — ADR-0006.
- [x] Camadas de colisão (`physics_layers`) — ADR-0001, seção 6.
- [x] Mapa de input completo — ADR-0002, seção 7.
- [x] Fluxo de cenas/setores e ownership do estado de sessão — ADR-0005.
- [x] Mecanismo de habilitação/desabilitação do gameplay — ADR-0002, seção 6.

**Em aberto:**

- [x] ADRs 0001–0009 aceitos; revisar as decisões ao derivar um jogo.
- [x] Executar o pipeline de CI no repositório remoto — `main` verde nos jobs `Gate headless` e `Export Linux`, com branch protection ativa.
- [x] Idioma/localização — `pt_BR`, `en` e `es` implementados no S1-11; Linux/X11 é a única plataforma configurada.
- [x] Definir orçamento de performance — aprovado no polish 01 e coberto por `tools/perf_check.sh`.
- [x] `project.godot`: `run/main_scene`, autoloads, `[input]` e `default_bus_layout.tres` configurados.
- [x] Licença do código (MIT) e créditos de assets definidos — S1-09.
