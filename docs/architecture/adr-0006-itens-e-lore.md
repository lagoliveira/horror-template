# ADR-0006: Itens e lore

## Status
Aceito

## Date
2026-11-26

## Context

### Problem Statement

O README tinha quatro donos para o mesmo domínio: `ItemManager` (“efeito dos itens + corpus de lore”), `ItemComponent` (“itens na mão”), `scripts/items/`, `scripts/lore/` e o leitor de lore em `scenes/ui/`. Não havia `ItemDefinition` nem `LoreEntry`, e a progressão narrativa — lore que desbloqueia outro lore e libera endings — não tinha modelo de dados.

### Constraints

- Sem combate, sem inventário de combate, sem crafting.
- Um protagonista, 3–4 setores, 20–30 min.
- Itens são narrativos/utilitários (lanterna, óleo, chaves, artefatos).
- Lore é textual e pode ter áudio.
- Sem save; progresso é de sessão.
- Localização futura provável (textos de lore).

### Requirements

- Dados de item/lore separados de lógica e UI.
- `ItemManager` sem responsabilidade de UI.
- `ItemComponent` sem responsabilidade de inventário.
- Leitor de lore lê dados, não arquivos diretamente.
- Progressão de lore e endings explícita.
- IDs estáveis para itens e lore.

## Decision

### 1. Recursos de dados

```gdscript
class_name ItemDefinition
extends Resource

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var icon: Texture2D
@export var world_scene: PackedScene
@export var lore_entries: Array[LoreEntry] = []
```

```gdscript
class_name LoreEntry
extends Resource

@export var id: StringName
@export var subject_id: StringName
@export var title: String
@export_multiline var body: String
@export var required_lore_ids: Array[StringName] = []
@export var ending_id: StringName
@export var audio: AudioStream
```

- IDs são `StringName` em snake_case (`&"oil_flask"`, `&"lore_01"`).
- `LoreEntry` pode existir sem item (lore ambiental), mas todo item pode referenciar lore.
- `subject_id` agrupa entradas do mesmo personagem, vítima ou evento.
- `required_lore_ids` define os lore que precisam estar desbloqueados para a entrada ser considerada completa.
- `ending_id` marca a entrada como gatilho de ending; vazio significa "nenhum ending".
- Não existe recurso separado de progressão: sujeito, pré-requisitos e ending são campos do próprio `LoreEntry`.

### 2. Ownership

| Camada | Dono | Responsabilidade |
|---|---|---|
| Dados | `ItemDefinition`, `LoreEntry` | Conteúdo, IDs, referências |
| Serviço | `ItemManager` (autoload) | Registro, coleta, lookup e desbloqueio de lore |
| Apresentação no player | `ItemComponent` | Item na mão, animação, som |
| Mundo | `PickupItem` | Interação de coleta no cenário |
| UI | `LoreReader` | Renderizar `LoreEntry` |
| Progressão | `GameManager` | Avaliar lore completo e solicitar o ending |

- `ItemManager` **não** abre UI, não toca áudio de UI e não altera cena.
- `ItemComponent` **não** decide coleta; apenas apresenta o item equipado.
- `LoreReader` **não** lê arquivos; recebe `LoreEntry` do `ItemManager`.
- `GameManager` **não** guarda o corpus nem duplica o conjunto de lore desbloqueado; apenas consulta o `ItemManager`.

### 3. Fluxo de coleta

```
PickupItem (Area3D/Interactable)
  ├── valida item_id
  ├── ItemManager.collect(item_id)
  │     ├── marca como coletado
  │     ├── emite EventBus.item_collected(item_id)
  │     └── desbloqueia LoreEntry associado (EventBus.lore_unlocked)
  ├── ItemComponent.equip(item) (se for item de mão)
  └── queue_free() da cena do item
```

- Coleta é idempotente: segundo `collect()` retorna `false` e não duplica sinais.
- Itens de mão são apresentados pelo `ItemComponent`; itens de inventário narrativo só registram estado.
- Não há grid de inventário no escopo.

### 4. Leitor de lore

- `LoreReader` é uma cena de UI (`scenes/ui/lore_reader.tscn`).
- Recebe `LoreEntry` via `ItemManager.get_lore_entry(id)` ou sinal `EventBus.lore_unlocked`.
- Abre em `InputMode.READING`; pausa o gameplay (via `GameManager`) e restaura ao fechar.
- Não acessa `res://` diretamente; todo texto vem do recurso.

### 5. Progressão de lore e ending

- `ItemManager` é a única fonte do conjunto de lore desbloqueado da sessão.
- `ItemManager.is_lore_complete(lore_id)` retorna true quando a entrada está desbloqueada e todos os `required_lore_ids` também estão.
- `ItemManager.get_ready_ending_ids()` retorna os `ending_id` de entradas desbloqueadas e completas, sem duplicatas.
- `GameManager` escuta `EventBus.lore_unlocked` e, a cada desbloqueio, consulta `get_ready_ending_ids()`; se houver ending pronto, chama `trigger_ending(ending_id)` (ADR-0004).
- A avaliação é idempotente: `unlock_lore()` só emite na primeira vez e `trigger_ending()` só age em `RUNNING`.
- O ending não é hardcoded no `ItemManager`; a decisão de transição de estado continua no `GameManager`.

```
LoreEntry (required_lore_ids, ending_id)
  └→ ItemManager.unlock_lore(id)
        ├→ EventBus.lore_unlocked(id)
        └→ GameManager._on_lore_unlocked
              ├→ ItemManager.get_ready_ending_ids()
              └→ GameManager.trigger_ending(ending_id)
```

### 6. Pastas

- `scripts/items/` — `ItemDefinition`, `PickupItem`, efeitos.
- `scripts/lore/` — `LoreEntry` e scripts auxiliares de lore, se necessário.
- `scenes/items/` — cenas de item no mundo.
- `scenes/ui/` — `LoreReader`, HUD, telas.
- `resources/items/`, `resources/lore/` — `.tres` de conteúdo.

### Architecture Diagram

```
PickupItem → ItemManager.collect(id)
                 ├→ EventBus.item_collected(id)
                 ├→ EventBus.lore_unlocked(lore_id)
                 └→ LoreReader (UI)

ItemDefinition → LoreEntry[]
                      ├→ required_lore_ids (pré-requisitos)
                      └→ ending_id
                            └→ GameManager._on_lore_unlocked
                                  ├→ ItemManager.is_lore_complete(id)
                                  ├→ ItemManager.get_ready_ending_ids()
                                  └→ GameManager.trigger_ending(ending_id)
```

### Key Interfaces

```gdscript
# ItemManager
func register_item(definition: ItemDefinition) -> void
func get_item(item_id: StringName) -> ItemDefinition
func collect(item_id: StringName) -> bool
func has_collected(item_id: StringName) -> bool
func register_lore(lore_entry: LoreEntry) -> void
func get_lore_entry(lore_id: StringName) -> LoreEntry
func unlock_lore(lore_id: StringName) -> bool
func has_lore(lore_id: StringName) -> bool
func is_lore_complete(lore_id: StringName) -> bool
func get_ready_ending_ids() -> Array[StringName]
```

```gdscript
# ItemComponent
func equip(item: ItemDefinition) -> void
func unequip() -> void
```

```gdscript
# GameManager
func trigger_ending(ending_id: StringName) -> void
# privado: _on_lore_unlocked(lore_id) avalia get_ready_ending_ids()
```

## Alternatives Considered

### Alternative 1: `ItemManager` dono de itens, lore e leitor

- **Description**: um único autoload guarda tudo e também abre o leitor.
- **Pros**: um ponto de acesso.
- **Cons**: mistura dados, serviço, progressão e UI; difícil testar e localizar.
- **Rejection Reason**: viola SRP e duplica responsabilidades do `GameManager`.

### Alternative 2: Itens apenas como cenas

- **Description**: cada item é uma cena com script e textos embutidos.
- **Pros**: simples para poucos itens.
- **Cons**: dados duplicados, difícil localizar/validar IDs, ruim para localização.
- **Rejection Reason**: `ItemDefinition`/`LoreEntry` são data-driven e testáveis.

### Alternative 3: `LoreManager` autoload separado

- **Description**: um quinto autoload só para lore.
- **Pros**: fronteira clara.
- **Cons**: mais um singleton; o escopo não justifica.
- **Rejection Reason**: `ItemManager` + recursos + `GameManager` cobrem o caso.

### Alternative 4: Recurso separado para agrupar progressão

- **Description**: manter um recurso além de `LoreEntry` para agrupar pré-requisitos e ending.
- **Pros**: separa texto de regra de progressão.
- **Cons**: duplica IDs e referências; exige sincronizar dois arquivos para cada entrada; não agrega no escopo do template.
- **Rejection Reason**: os campos úteis couberam em `LoreEntry`, mantendo um único recurso por entrada.

### Alternative 5: Inventário com grid

- **Description**: inventário visual com slots, peso e combinação.
- **Pros**: mais “jogo”.
- **Cons**: fora do escopo; desvia do horror atmosférico e adiciona UI/estado.
- **Rejection Reason**: itens são narrativos/utilitários; não há combate nem crafting.

## Consequences

### Positive

- Dados, serviço, apresentação e progressão separados.
- IDs estáveis e testáveis.
- Lore localizável e reutilizável.
- Pré-requisitos e gatilho de ending declarados no próprio dado de lore.
- Um único recurso por entrada, sem sincronização entre lore e progressão.

### Negative

- `GameManager` precisa consultar o `ItemManager` a cada desbloqueio de lore.
- Referências entre `required_lore_ids` exigem validação de dados.
- `ItemManager` acumula itens e lookup de lore; fronteira aceitável, mas deve ser vigiada.

### Risks

- **Risco**: ID duplicado ou referência de lore quebrada.
  - **Mitigação**: validação no boot (IDs únicos, `lore_entries` existentes, `required_lore_ids` existentes).
- **Risco**: coleta duplicar sinais.
  - **Mitigação**: `collect()` e `unlock_lore()` idempotentes com teste.
- **Risco**: leitor de lore abrir sem pausar o gameplay.
  - **Mitigação**: `GameManager` muda `InputMode`; teste de integração.
- **Risco**: ending disparar antes de todos os pré-requisitos.
  - **Mitigação**: `is_lore_complete()` + `get_ready_ending_ids()` e teste de progressão.

## Performance Implications

- **CPU**: desprezível; lookups por ID e varredura de lore desbloqueado em eventos esporádicos.
- **Memory**: recursos de lore podem ser muitos; carregar sob demanda por setor, não todos no boot.
- **Load Time**: `preload` de definições pequenas; `load_threaded_request` para lore pesado, se necessário.
- **Network**: não aplicável.

## Migration Plan

1. Criar `ItemDefinition` e `LoreEntry`.
2. Criar `resources/items/` e `resources/lore/` com os primeiros `.tres`.
3. Implementar `ItemManager` com registro, coleta idempotente, desbloqueio e completude de lore.
4. Implementar `PickupItem` e `ItemComponent.equip/unequip`.
5. Implementar `LoreReader` e o modo `READING`.
6. Implementar a avaliação de ending no `GameManager` via `get_ready_ending_ids()`.
7. Remover a ideia de “corpus de lore dentro do ItemManager” do README (já corrigida).

## Validation Criteria

- Teste de dados: IDs únicos; referências de `required_lore_ids` existem.
- Teste unitário: `collect()` e `unlock_lore()` são idempotentes e emitem sinal uma vez.
- Teste unitário: `is_lore_complete()` respeita a ordem dos pré-requisitos.
- Teste de integração: pickup → lore reader → lore completo → ending.
- Teste de UI: leitor de lore pausa/retoma o gameplay corretamente.
- Playtest: progressão de lore é compreensível sem HUD excessivo.

## Related Decisions

- `docs/architecture/adr-0003-fronteiras-dos-autoloads.md`
- `docs/architecture/adr-0004-morte-e-ending-sem-combate.md`
- `docs/architecture/adr-0005-fluxo-de-cenas-e-setores.md`
- `README.md` — seções “Autoloads” e “Sistema de Recursos”.

## Atualização S1-14 (2026-12-09)

O campo `ItemDefinition.effects` foi removido: era um array reservado sem
consumidor, e um jogo derivado pode criar o próprio sistema de efeitos com um
recurso dedicado quando houver regra de gameplay. `ItemDefinition` ficou apenas
descritivo (id, nome, descrição, ícone, cena visual e lore).
