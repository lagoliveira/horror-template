# ADR-0004: Morte e ending sem combate

## Status
Aceito

## Date
2026-11-26

## Context

### Problem Statement

O escopo define “morte inevitável, sem respawn e sem retry”, mas o README só lista os estados `GAME_OVER`/`ENDING` no `GameManager`. Não há gatilho, sequência, dono da UI nem relação com o sistema de lore/progressão. Também não está claro se `CharacterStats`/`StaminaData` existem para morte, dano ou apenas como resíduo.

### Constraints

- Sem combate, sem inimigos, sem hitboxes/hurtboxes.
- Sem save, sem respawn, sem retry.
- Horror atmosférico: a morte deve ser narrativa, não um “game over” seco.
- Um protagonista, 3–4 setores, 20–30 min.
- A única vitória possível é alcançar o ending (ex.: sobreviver ou cumprir o objetivo narrativo).

### Requirements

- Morte disparada por eventos narrativos/ambientais, não por barra de vida.
- Um único ponto de entrada para game over.
- Um único ponto de entrada para ending.
- UI/sequência desacoplada do `GameManager`.
- Nenhum sistema de dano, cura ou combate.

## Decision

### 1. Sem sistema de vida/dano

- Não haverá `health`, `damage`, `hitbox`, `hurtbox` ou `respawn`.
- `CharacterStats` e `StaminaData` **não** serão usados para morte. Foram
  removidos no S1-14 por não terem consumidor no escopo; ver “Atualização” ao
  final desta seção.
- A morte é um evento de narrativa/ambiente.

### 2. Gatilhos

Tipos canônicos:

| Tipo | Uso | Entrada |
|---|---|---|
| `DeathTrigger` (Area3D) | Volume que mata ao entrar | `GameManager.trigger_game_over(cause)` |
| `DeathInteractable` | Interação que leva à morte | `GameManager.trigger_game_over(cause)` |
| `NarrativeBeat` | Roteiro/timer que leva à morte | `GameManager.trigger_game_over(cause)` |
| `EndingTrigger` | Condição de lore completa | `GameManager.trigger_ending(ending_id)` |

Todos passam pelo `GameManager`; nenhum script de cena muda o estado global diretamente.

> Implementação: `DeathTrigger` e `EndingTrigger` herdam de `PlayerTriggerArea`, que centraliza camada/máscara e o filtro `body is Player`; cada subclasse implementa apenas `_on_player_entered()`.

```gdscript
class_name DeathTrigger
extends Area3D

@export var cause: StringName = &"environment"

func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		GameManager.trigger_game_over(cause)
```

### 3. Estados e transições

```
BOOT → MENU → RUNNING → GAME_OVER
                     └→ ENDING
RUNNING ↔ PAUSED
```

- `trigger_game_over(cause)`:
  - só é válido em `RUNNING`;
  - muda para `GAME_OVER`;
  - desabilita o gameplay do player via `EventBus.game_state_changed` (o `CharacterBase` reage; ver ADR-0002, seção 6);
  - emite `EventBus.player_died(cause)` e `EventBus.game_state_changed`;
  - a UI/sequência de morte assume a partir daí.
- `trigger_ending(ending_id)`:
  - só é válido em `RUNNING`;
  - muda para `ENDING`;
  - desabilita o gameplay pelo mesmo mecanismo;
  - emite `EventBus.ending_requested(ending_id)` e `EventBus.game_state_changed`;
  - a UI/sequência de ending assume.

### 4. Modos de input/UI

`GameManager` define o modo:

| Estado | InputMode | Gameplay | UI |
|---|---|---|---|
| `RUNNING` | `GAMEPLAY` | ativo | HUD |
| `RUNNING` (leitor de lore) | `READING` | pausado | leitor de lore |
| `PAUSED` | `MENU` | pausado | menu de pausa |
| `GAME_OVER` | `CUTSCENE`/`UI` | desabilitado | tela de morte |
| `ENDING` | `CUTSCENE`/`UI` | desabilitado | tela de ending |

> `READING` é um modo de input dentro de `RUNNING`, não um estado global; `GameManager` mantém `RUNNING` e pausa o gameplay.

- Em `GAME_OVER`/`ENDING`, não há retry; as opções são “sair” e, se fizer sentido, “voltar ao menu”.
- O `SoundManager` reage ao estado para trocar a trilha; não é chamado diretamente pelo gatilho.

### 5. Sequências

- A sequência de morte é uma cena/UI própria (`scenes/ui/death_screen.tscn` ou similar), com fade, áudio e texto.
- A sequência de ending é uma cena/UI própria (`scenes/ui/ending_screen.tscn`), com o texto final e créditos.
- `GameManager` não hardcoda texto, áudio ou animação; apenas orquestra estado e transição.

### Architecture Diagram

```
Player → DeathTrigger (Area3D) → GameManager.trigger_game_over(cause)
                                      ├→ EventBus.player_died(cause)
                                      ├→ EventBus.game_state_changed
                                      └→ UI/DeathSequence

Lore → EndingTrigger → GameManager.trigger_ending(ending_id)
                                      ├→ EventBus.ending_requested(ending_id)
                                      ├→ EventBus.game_state_changed
                                      └→ UI/EndingSequence
```

### Key Interfaces

```gdscript
# GameManager
func trigger_game_over(cause: StringName) -> void
func trigger_ending(ending_id: StringName) -> void
func get_state() -> State
```

```gdscript
# EventBus
signal player_died(cause: StringName)
signal ending_requested(ending_id: StringName)
signal game_state_changed(previous: StringName, current: StringName)
```

## Alternatives Considered

### Alternative 1: Sistema de vida/dano

- **Description**: barra de vida, dano ambiental, morte por HP zero.
- **Pros**: familiar; fácil de comunicar.
- **Cons**: adiciona combate/status que o escopo rejeita; desvia o foco atmosférico.
- **Rejection Reason**: “sem combate” é um pilar; a morte deve ser narrativa.

### Alternative 2: Morte apenas por timer

- **Description**: um timer global mata o player após N minutos.
- **Pros**: simples; garante o final.
- **Cons**: ignora pacing e escolhas do jogador; quebra a fantasia de exploração.
- **Rejection Reason**: o gatilho narrativo/ambiental é mais adequado ao horror atmosférico.

### Alternative 3: Game over imediato, sem sequência

- **Description**: ao morrer, mostra um menu seco.
- **Pros**: menos conteúdo.
- **Cons**: quebra o tom; a morte é o clímax temático.
- **Rejection Reason**: a sequência é parte da experiência, não um extra.

### Alternative 4: Respawn/retry

- **Description**: checkpoint e nova tentativa.
- **Pros**: menos frustração.
- **Cons**: contradiz “morte inevitável, sem respawn e sem retry”.
- **Rejection Reason**: decisão de design explícita do escopo.

## Consequences

### Positive

- Sistema simples e alinhado ao escopo.
- Um único ponto de entrada para morte/ending.
- UI/sequências desacopladas do estado global.
- `CharacterStats`/`StaminaData` deixam de ser ambíguos: foram removidos no
  S1-14 por não terem consumidor no escopo.

### Negative

- A morte depende de gatilhos bem posicionados; erro de level design pode impedir o final.
- Sem HP, não há feedback de “quase morte”; a tensão vem de atmosfera/áudio.
- A sequência de morte/ending é conteúdo adicional a produzir.

### Risks

- **Risco**: gatilho não disparar e o jogador ficar preso.
  - **Mitigação**: teste de integração por setor + debug command para forçar `trigger_game_over`.
- **Risco**: `trigger_game_over` ser chamado duas vezes.
  - **Mitigação**: guarda de estado (`if state != RUNNING: return`).
- **Risco**: input do player continuar ativo durante a sequência.
  - **Mitigação**: `GameManager` muda o `InputMode` e desabilita o `Player`/`InputComponent`; teste de integração.

## Performance Implications

- **CPU**: desprezível; transições de estado esporádicas.
- **Memory**: uma cena de UI por sequência; carregar sob demanda.
- **Load Time**: a cena de morte/ending pode ser `preload` pequena ou carregada no boot.
- **Network**: não aplicável.

## Migration Plan

1. Definir IDs de causa (`&"environment"`, `&"void"`, `&"event"` etc.) e de ending.
2. Criar `DeathTrigger`, `DeathInteractable` e `EndingTrigger`.
3. Criar `scenes/ui/death_screen.tscn` e `ending_screen.tscn`.
4. Implementar `GameManager.trigger_game_over`/`trigger_ending` com guarda de estado.
5. Remover referências a health/damage, se existirem.
6. ~~Decidir o destino de `CharacterStats`/`StaminaData`.~~ Resolvido no S1-14:
   removidos junto com os campos `stats`/`stamina` de `CharacterDefinition`.

## Validation Criteria

- Teste de integração: entrar em `DeathTrigger` muda `RUNNING → GAME_OVER` uma única vez.
- Teste de integração: `EndingTrigger` muda `RUNNING → ENDING`.
- Teste de integração: input do player não move o personagem em `GAME_OVER`/`ENDING`.
- Playtest: a morte é compreensível, tem peso narrativo e não parece bug.
- Revisão: nenhum sistema de HP/dano no código.

## Related Decisions

- `docs/architecture/adr-0003-fronteiras-dos-autoloads.md`
- `docs/architecture/adr-0005-fluxo-de-cenas-e-setores.md`
- `README.md` — seções “Escopo da Demo” e “Autoloads”.

## Atualização S1-14 (2026-12-09)

`CharacterStats` e `StaminaData` foram removidos, junto com os campos `stats` e
`stamina` de `CharacterDefinition`. Não havia consumidor no escopo (sem combate,
HP, dano, corrida ou respiração) e o template não deve carregar contrato morto.
Um jogo derivado que precise desses sistemas deve criar os próprios recursos e
dar consumidor explícito antes de adicioná-los ao personagem.
