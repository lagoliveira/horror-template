# ADR-0003: Fronteiras dos autoloads

## Status
Aceito

## Date
2026-11-26

## Context

### Problem Statement

O README afirmava que quatro autoloads estavam registrados em `project.godot`, mas o arquivo real só registra `_mcp_game_helper` (ferramenta de desenvolvimento). Além disso, as responsabilidades se sobrepunham: `GameManager` já tem estado global, mas `SoundManager` também fala em “contexto” de música; `ItemManager` acumulava itens e corpus de lore; `EventBus` não tinha catálogo de sinais.

### Constraints

- Godot 4.7-stable.
- Nenhum código implementado ainda.
- Escopo pequeno: 4 autoloads são suficientes; evitar proliferar singletons.
- `_mcp_game_helper` é ferramenta de dev e não deve fazer parte do jogo.
- Autoloads são difíceis de testar; as responsabilidades devem ser mínimas.

### Requirements

- Um único dono para estado global, sinais, itens e áudio.
- Ordem de carregamento determinística.
- Nenhuma dependência circular em `_init()`.
- `EventBus` sem estado e sem lógica.
- `GameManager` sem lógica de áudio, lore ou UI.
- `ItemManager` sem lógica de UI.
- `SoundManager` sem lógica de estado de jogo.

## Decision

### 1. Lista e ordem

| Ordem | Autoload | Responsabilidade |
|---|---|---|
| 1 | `EventBus` | Sinais globais; sem estado, sem lógica |
| 2 | `ItemManager` | Registro de itens, coleta, efeitos e lookup de lore |
| 3 | `GameManager` | Estado global e transições de cena |
| 4 | `SoundManager` | UI sounds, música por contexto e buses |

`EventBus` carrega primeiro porque não depende de ninguém. `ItemManager` vem antes de `GameManager` porque `GameManager` consulta `ItemManager.get_ready_ending_ids()`/`has_lore()` ao avaliar a progressão de lore; a dependência é unidirecional e precisa estar resolvida na compilação. Nenhum autoload referencia outro em `_init()`; conexões são feitas em `_ready()`.

> **Atualização 2026-12-09 (S1-08):** o ADR-0008 adiciona o quinto autoload
> `SettingsManager` (preferências persistentes), carregado após `SoundManager`.
> Ele não referencia os demais autoloads e não guarda estado de gameplay.

### 2. `EventBus`

Apenas declarações de sinais. Não guarda estado, não decide nada, não chama outros autoloads.

```gdscript
# EventBus
signal game_state_changed(previous: StringName, current: StringName)
signal player_spawned(player: Node)
signal interaction_focus_changed(target: Node)
signal item_collected(item_id: StringName)
signal lore_unlocked(lore_id: StringName)
signal player_died(cause: StringName)
signal ending_requested(ending_id: StringName)
signal pause_requested()
signal resume_requested()
signal status_requested()
signal ui_sound_requested(sound_id: StringName)
signal music_context_changed(context: StringName)
```

Convenções:
- Sinais de fato no passado: `*_changed`, `*_collected`, `*_died`.
- Sinais de intenção no imperativo/passado: `pause_requested`, `ending_requested`.
- Payloads usam IDs (`StringName`) em vez de nós, sempre que possível.

### 3. `GameManager`

Dono do estado global e das transições de alto nível (menu ↔ jogo ↔ ending). O carregamento de setores é do `LevelManager` (ADR-0005). Não toca áudio, não lê lore, não abre UI diretamente.

```gdscript
const STATE_BOOT := &"BOOT"
const STATE_MENU := &"MENU"
const STATE_RUNNING := &"RUNNING"
const STATE_PAUSED := &"PAUSED"
const STATE_GAME_OVER := &"GAME_OVER"
const STATE_ENDING := &"ENDING"

func start_new_game() -> void
func go_to_menu() -> void
func pause_game() -> void
func resume_game() -> void
func trigger_game_over(cause: StringName) -> void
func trigger_ending(ending_id: StringName) -> void
func get_state() -> StringName
```

- Emite `EventBus.game_state_changed`.
- `start_new_game()`/`go_to_menu()` carregam `game.tscn`/`menu.tscn`; não instanciam HUD, leitor de lore ou telas de morte/ending.
- `pause_game()`/`resume_game()` controlam `get_tree().paused` e o modo de input da UI.
- `trigger_game_over()`/`trigger_ending()` delegam a sequência para a UI/cena apropriada; não hardcodam texto.
- A avaliação de progressão de lore/ending está no ADR-0006; o `GameManager` apenas consulta o `ItemManager`.

### 4. `ItemManager`

Dono dos dados de itens, do conjunto de itens coletados, do lore desbloqueado e do lookup de lore. Não é dono da UI nem do leitor de lore.

```gdscript
func register_item(definition: ItemDefinition) -> void
func get_item(item_id: StringName) -> ItemDefinition
func collect(item_id: StringName) -> bool
func has_collected(item_id: StringName) -> bool
func get_lore_entry(lore_id: StringName) -> LoreEntry
func has_lore(lore_id: StringName) -> bool
func is_lore_complete(lore_id: StringName) -> bool
func get_ready_ending_ids() -> Array[StringName]
```

- `collect()` emite `EventBus.item_collected` e desbloqueia lore associado.
- O corpus de lore é composto por recursos `LoreEntry`; `ItemManager` faz lookup, não renderiza.
- `GameManager` pode chamar `has_lore()`/`get_ready_ending_ids()` em runtime para avaliar progressão; isso **não** é uma dependência de `_init()` e não transfere o corpus para o `GameManager`.
- Detalhes de itens e lore no ADR-0006.

### 5. `SoundManager`

Dono de UI sounds, música e roteamento de buses. Não duplica o estado do jogo.

```gdscript
func play_ui(sound_id: StringName) -> void
func set_music_context(context: StringName) -> void
func stop_music() -> void
```

- Assina `EventBus.game_state_changed` (emitido pelo `GameManager`) e `EventBus.music_context_changed`.
- Mapeia contexto (`menu`, `gameplay`, `game_over`, `ending`) para trilhas.
- Sons de gameplay (passos, respiração) pertencem ao `AudioComponent`, não ao `SoundManager`.

### 6. `_mcp_game_helper`

- É autoload do addon Godot AI, não da arquitetura do jogo.
- Deve ser removido do `project.godot` de release ou excluído pelo filtro de export do addon.
- Não deve ser referenciado por nenhum script de jogo.

### Architecture Diagram

```
Autoloads (ordem de carregamento)
  1. EventBus ──────────────── sinais globais (sem estado)
  2. ItemManager ───────────── itens, coleta, lookup de lore
  3. GameManager ───────────── estado global + transições
  4. SoundManager ──────────── UI sounds, música, buses

Dependências permitidas (sempre via EventBus):
  GameManager  ──emite──▶ EventBus ──▶ SoundManager / UI
  ItemManager  ──emite──▶ EventBus ──▶ UI / GameManager
  SoundManager ──assina─▶ EventBus

Proibido: autoload referenciar outro em _init().
_mcp_game_helper: ferramenta de dev, fora da arquitetura do jogo.
```

### Key Interfaces

```gdscript
# EventBus (somente sinais)
signal game_state_changed(previous: StringName, current: StringName)
signal item_collected(item_id: StringName)
signal lore_unlocked(lore_id: StringName)
signal player_died(cause: StringName)
signal ending_requested(ending_id: StringName)
signal pause_requested()
signal resume_requested()
signal status_requested()
signal ui_sound_requested(sound_id: StringName)
signal music_context_changed(context: StringName)
```

```gdscript
# GameManager
func start_new_game() -> void
func go_to_menu() -> void
func pause_game() -> void
func resume_game() -> void
func trigger_game_over(cause: StringName) -> void
func trigger_ending(ending_id: StringName) -> void
func get_state() -> StringName
```

```gdscript
# ItemManager
func register_item(definition: ItemDefinition) -> void
func get_item(item_id: StringName) -> ItemDefinition
func collect(item_id: StringName) -> bool
func has_collected(item_id: StringName) -> bool
func get_lore_entry(lore_id: StringName) -> LoreEntry
func has_lore(lore_id: StringName) -> bool
func is_lore_complete(lore_id: StringName) -> bool
func get_ready_ending_ids() -> Array[StringName]
```

```gdscript
# SoundManager
func play_ui(sound_id: StringName) -> void
func set_music_context(context: StringName) -> void
func stop_music() -> void
```

## Alternatives Considered

### Alternative 1: Um único `GameManager` para tudo

- **Description**: `GameManager` também tocaria música, guardaria lore e controlaria UI.
- **Pros**: menos autoloads; acesso simples.
- **Cons**: viola SRP; difícil testar; qualquer mudança de áudio/lore mexe no estado global.
- **Rejection Reason**: o escopo é pequeno, mas as responsabilidades são distintas e vão crescer.

### Alternative 2: Sem `EventBus`, com referências diretas

- **Description**: componentes e UI chamam `GameManager`/`ItemManager` diretamente.
- **Pros**: menos indireção; fácil de rastrear.
- **Cons**: acoplamento forte; cenas recarregadas mantêm referências; difícil testar.
- **Rejection Reason**: o projeto tem UI, cenas e sistemas desacoplados; um barramento mínimo reduz acoplamento.

### Alternative 3: `ItemManager` também dono do corpus de lore

- **Description**: `ItemManager` guardaria todos os `LoreEntry` e renderizaria o leitor.
- **Pros**: um único ponto de acesso.
- **Cons**: mistura dados, serviço e UI; dificulta localização e testes.
- **Rejection Reason**: lore é dado (`Resource`), não responsabilidade de um autoload de itens.

### Alternative 4: Adicionar `LoreManager`

- **Description**: um quinto autoload só para lore.
- **Pros**: separação clara.
- **Cons**: mais um singleton; o escopo não justifica.
- **Rejection Reason**: `ItemManager` + recursos + `GameManager` cobrem o caso; reavaliar se lore crescer muito.

## Consequences

### Positive

- Fronteiras claras e testáveis.
- Ordem de carregamento determinística.
- `_mcp_game_helper` explicitamente fora da arquitetura do jogo.
- `EventBus` com catálogo inicial de sinais.

### Negative

- Quatro singletons ainda são estado global; testes precisam de isolamento.
- `EventBus` pode virar “depósito de sinais” se não houver revisão.
- `ItemManager` acumula itens e lookup de lore; é uma fronteira aceitável, mas deve ser vigiada.

### Risks

- **Risco**: conexões de sinal de cenas destruídas ficarem penduradas.
  - **Mitigação**: conectar em `_ready()` e desconectar em `_exit_tree()` quando o emissor for uma cena.
- **Risco**: autoload de dev vazar para o build.
  - **Mitigação**: checklist de export + teste que abre o build release e verifica que `_mcp_game_helper` não existe.
- **Risco**: `GameManager` e `SoundManager` divergirem sobre o estado atual.
  - **Mitigação**: `SoundManager` só reage a `game_state_changed`; não mantém cópia do estado.

## Performance Implications

- **CPU**: desprezível; sinais esporádicos e lookups O(1).
- **Memory**: poucos KB por autoload; `ItemManager` carrega apenas definições registradas.
- **Load Time**: sem impacto relevante; evitar carregar todos os `LoreEntry` no boot.
- **Network**: não aplicável.

## Migration Plan

1. Registrar `EventBus`, `ItemManager`, `GameManager`, `SoundManager` em `project.godot [autoload]`, nessa ordem.
2. Remover `_mcp_game_helper` do build de release (ou do projeto, se o addon não for usado).
3. Criar os scripts de autoload com as APIs acima.
4. Migrar referências diretas para `EventBus`/`GameManager` conforme as regras.
5. Documentar o catálogo de sinais no README ou em doc próprio.

## Validation Criteria

- Teste de ordem: `EventBus` é o primeiro autoload de jogo.
- Teste de contrato: `GameManager` não referencia `SoundManager`; consulta `ItemManager` apenas para progressão (lore).
- Teste de contrato: `SoundManager` reage a `game_state_changed` sem manter estado próprio.
- Teste de export: build release não contém `_mcp_game_helper`.
- Revisão: nenhum autoload referencia outro em `_init()`.

## Related Decisions

- `docs/architecture/adr-0004-morte-e-ending-sem-combate.md`
- `docs/architecture/adr-0005-fluxo-de-cenas-e-setores.md`
- `docs/architecture/adr-0006-itens-e-lore.md`
- `README.md` — seção “Autoloads”.
