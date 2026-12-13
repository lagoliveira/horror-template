# ADR-0005: Fluxo de cenas e setores

## Status
Aceito

> **Emenda 2026-12-11:** a cena inicial passou a ser
> `scenes/ui/main_menu.tscn`; a composição de `game.tscn` e o fluxo de setores
> descritos abaixo permanecem. Ver ADR-0007.

## Date
2026-11-26

## Context

### Problem Statement

O escopo pede 3–4 setores conectados, mas o README não define `run/main_scene`, não explica como o player persiste entre setores, não define loading/transição e cita um `environment.tscn` sem função clara. Também não há dono do estado de progressão em sessão (setores visitados, itens e lore).

### Constraints

- 3–4 setores, 20–30 min, um protagonista.
- Sem save, sem respawn, sem retry.
- Sem combate; a ameaça é o ambiente e o vazio.
- Godot 4.7, Forward+, Jolt.
- Escopo pequeno: evitar streaming de mundo aberto.

### Requirements

- Um composition root claro (`game.tscn`).
- Player persistente entre setores.
- Carregamento/descarregamento de setor sem perder estado de sessão.
- Transições com fade e spawn points.
- Morte/ending interrompem o fluxo de setores.
- Nenhum setor conhece o próximo diretamente; a progressão é data-driven.

## Decision

### 1. Composition root

`scenes/main/game.tscn` é a cena principal (`run/main_scene`) e contém:

```
Game (Node) [game.gd]
├── WorldEnvironment
├── LevelContainer (Node3D)
├── PlayerSpawn (Node3D)
├── Player (instância de scenes/player/player.tscn)
└── UILayer (CanvasLayer)
```

- `Game`/`LevelManager` é o composition root da cena.
- `GameManager` (autoload) orquestra estado global e transições; `LevelManager` cuida do carregamento de setores.
- `Player` é instanciado uma vez e reposicionado nos spawn points; não é recriado a cada setor.
- O listener 3D é a `Camera3D` do Player (`current = true`). Não há `AudioListener3D` fixo na cena: um listener na origem prenderia todo som posicional ao mapa e impediria o panning de seguir a câmera.

### 2. Setores

- Cada setor é uma `PackedScene` em `scenes/levels/sector_01.tscn`, `sector_02.tscn`, etc.
- `SectorData` (Resource) descreve o setor:

```gdscript
class_name SectorData
extends Resource

@export var id: StringName
@export var scene: PackedScene
@export var display_name: String
@export var music_context: StringName
@export var spawn_points: Dictionary = {}
@export var next_sectors: Array[StringName] = []
```

- `LevelManager` mantém um registro de `SectorData` (carregado de `resources/levels/` ou de um `LevelDatabase`).
- `SectorGate` (Interactable) chama `LevelManager.request_sector_change(sector_id, spawn_id)`.
- Nenhum setor chama `change_scene_to_file` diretamente.

### 3. Carregamento e transição

```
SectorGate → LevelManager.request_sector_change(id, spawn)
  ├── fade out (UI)
  ├── ResourceLoader.load_threaded_request(sector.scene)
  ├── aguarda load_threaded_get_status == LOADED
  ├── remove setor atual de LevelContainer
  ├── instancia novo setor
  ├── reposiciona Player no spawn
  ├── fade in (UI)
  └── emite EventBus.sector_changed(id)
```

- Carregamento assíncrono para evitar hitch.
- Fade via `UILayer`/`TransitionOverlay`; não bloquear a thread principal.
- Se o carregamento falhar, manter o setor atual e logar erro; não deixar o jogo em estado quebrado.

### 4. Estado de sessão

Cada dado tem um único dono; nenhum autoload duplica o estado de outro.

| Dado | Dono | Observação |
|---|---|---|
| `current_sector_id`, `current_spawn_id` | `LevelManager` | estado de fluxo da cena |
| `visited_sectors: Array[StringName]` | `LevelManager` | histórico de setores |
| itens coletados | `ItemManager` | ADR-0006 |
| lore desbloqueado | `ItemManager` | ADR-0006 |
| `found_testimonies` | `GameManager` | progressão e condição de ending |
| estado global (`RUNNING`, `PAUSED`, …) | `GameManager` | ADR-0003 |

- `GameManager` **não** guarda setor atual, itens ou lore; quando precisa de dados, consulta o `ItemManager` (autoload). O setor é responsabilidade exclusiva do `LevelManager`; a comunicação entre os dois é por `EventBus`.
- `LevelManager` **não** decide morte/ending nem guarda progressão narrativa.
- `ItemManager` **não** conhece setores nem estado global.

Não há save em disco. Ao morrer ou terminar, o estado é descartado; o jogo volta ao menu (ou fecha).

### 5. Morte/ending

- `GameManager.trigger_game_over()`/`trigger_ending()` mudam o estado global; o `CharacterBase` reage via `EventBus.game_state_changed` e para o gameplay (ADR-0002).
- `LevelManager` assina `EventBus.game_state_changed` e recusa `request_sector_change()` quando o estado não é `RUNNING`; não é chamado diretamente pelo `GameManager`.
- `LevelManager` não decide morte/ending; apenas carrega setores.
- A sequência de morte/ending pode descarregar o setor atual para liberar memória, se necessário.

### 6. `environment.tscn`

- Não haverá `environment.tscn` genérico. O ambiente global fica em `game.tscn` (`WorldEnvironment`) e o ambiente específico de cada setor fica na cena do setor.
- Se um dia houver um “base environment” reutilizável, ele deve ser um `PackedScene` de setor, não um caso especial.

### Architecture Diagram

```
GameManager (autoload)
  ├── estado global (BOOT/MENU/RUNNING/PAUSED/GAME_OVER/ENDING)
  ├── carrega menu.tscn / game.tscn (transição de alto nível)
  └── emite EventBus.game_state_changed

Game (game.tscn)
  ├── LevelManager
  │     ├── registra SectorData
  │     ├── assina game_state_changed (só troca setor em RUNNING)
  │     ├── carrega/descarrega setor
  │     └── reposiciona Player
  ├── Player (persistente)
  ├── UILayer (HUD, fade, leitor, morte, ending)
  └── WorldEnvironment
```

### Key Interfaces

```gdscript
# LevelManager
func register_sector(data: SectorData) -> void
func request_sector_change(sector_id: StringName, spawn_id: StringName) -> void
func get_current_sector_id() -> StringName
func _on_game_state_changed(_previous: StringName, current: StringName) -> void
```

```gdscript
# GameManager
func start_new_game() -> void
func go_to_menu() -> void
```

## Alternatives Considered

### Alternative 1: Uma única cena gigante

- **Description**: todos os setores em `game.tscn`.
- **Pros**: sem loading; transições triviais.
- **Cons**: cena enorme, difícil de editar, carrega tudo no boot, pior iteração.
- **Rejection Reason**: 3–4 setores já justificam separação; o custo de uma cena gigante é maior.

### Alternative 2: `change_scene_to_file` por setor

- **Description**: cada setor é uma cena principal; o player é recriado.
- **Pros**: simples; isolamento total.
- **Cons**: perde estado do player, HUD e áudio; transições ficam caras e visíveis.
- **Rejection Reason**: o player precisa persistir e o estado de sessão é importante.

### Alternative 3: Streaming de mundo aberto

- **Description**: carregar/descarregar chunks conforme o player se move.
- **Pros**: mundo contínuo.
- **Cons**: complexidade desproporcional ao escopo; sem combate, não há necessidade.
- **Rejection Reason**: 3–4 setores conectados não exigem streaming.

### Alternative 4: Save/load em disco

- **Description**: persistir progresso entre sessões.
- **Pros**: retomada; menos frustração.
- **Cons**: contradiz “sem retry” e adiciona sistema de save.
- **Rejection Reason**: decisão de escopo: sessão única.

## Consequences

### Positive

- Player e estado de sessão persistem entre setores.
- Setores isolados e data-driven.
- Transições controladas com fade e spawn points.
- `game.tscn` tem um composition root claro.

### Negative

- `LevelManager` adiciona complexidade e precisa de testes.
- Carregamento assíncrono exige tratamento de erro/estado.
- O `Game`/`LevelManager` precisa coordenar com `GameManager` sem duplicar estado.

### Risks

- **Risco**: hitch de carregamento.
  - **Mitigação**: `load_threaded_request` + fade; medir com profiler.
- **Risco**: spawn point ausente/inválido.
  - **Mitigação**: validação de `SectorData` no registro; fallback para o spawn padrão.
- **Risco**: setor antigo não ser descarregado e vazar memória.
  - **Mitigação**: `queue_free()` do setor anterior e teste de memória.
- **Risco**: `LevelManager` não reagir à mudança de estado e continuar carregando setores durante a morte/ending.
  - **Mitigação**: guarda de estado em `request_sector_change()` + teste de integração que tenta trocar de setor em `GAME_OVER`.

## Performance Implications

- **CPU**: carregamento assíncrono; custo concentrado na transição.
- **Memory**: apenas um setor ativo por vez; descarregar o anterior.
- **Load Time**: depende do tamanho do setor; fade cobre o carregamento.
- **Network**: não aplicável.

## Migration Plan

1. Criar `scenes/main/game.tscn` e `scripts/main/game.gd`/`level_manager.gd`.
2. Definir `SectorData` e o registro de setores.
3. Criar `scenes/levels/sector_01.tscn` (vertical slice) e `SectorGate`.
4. Configurar `run/main_scene` para `res://scenes/main/game.tscn`.
5. Implementar fade/transition overlay no `UILayer`.
6. Remover `environment.tscn` do README/árvore.

## Validation Criteria

- Teste de integração: `game.tscn` inicia, carrega `sector_01` e posiciona o player no spawn.
- Teste de integração: `request_sector_change` troca de setor sem recriar o player.
- Teste de memória: setor anterior é liberado.
- Teste de erro: setor inválido mantém o atual e loga erro.
- Playtest: transições não quebram o ritmo e não mostram hitch.

## Related Decisions

- `docs/architecture/adr-0003-fronteiras-dos-autoloads.md`
- `docs/architecture/adr-0004-morte-e-ending-sem-combate.md`
- `README.md` — seções “Escopo da Demo” e “Hierarquia de Diretórios”.
