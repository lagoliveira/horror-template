# ADR-0002: Pipeline de input, atualização e ownership de movimento

## Status
Aceito

## Date
2026-11-26

## Context

### Problem Statement

O README original tinha três ambiguidades que geram bugs estruturais:

1. `InputComponent` “lê todas as entradas”, mas os estados usam `input_movement` e outros componentes também leem `Input` diretamente.
2. `MovementComponent` faz “movimentação física”, mas `MoveState` é um estado de locomoção — não está claro quem chama `move_and_slide()`.
3. O README colocava o HSM no `_process`, mas o `LimboHSM` do LimboAI 1.8.1 usa `update_mode = PHYSICS` por padrão.

Além disso, o mapa de input tinha valores invertidos e faltavam ações necessárias.

### Constraints

- Godot 4.7-stable, GDScript.
- `CharacterBody3D` exige física em `_physics_process`.
- LimboAI 1.8.1: `LimboHSM.update(delta)` é público; `update_mode` pode ser `IDLE`, `PHYSICS` ou `MANUAL`.
- Primeira pessoa: o look precisa ser suave e responsivo.
- Sem combate; o pipeline é pequeno, mas precisa ser determinístico.

### Requirements

- Um único leitor de `Input`/`InputEvent`.
- Um único dono de `move_and_slide()`.
- Ordem de atualização explícita e testável.
- Estados não dependem de dispositivo (teclado, mouse, gamepad).
- Pause é uma intenção; não é uma chamada direta a `get_tree().paused`.

## Decision

### 1. Input

`InputComponent` é o **único** leitor de `Input` e `InputEvent`:

- acumula `InputEventMouseMotion` em `_unhandled_input`;
- amostra ações de movimento/interação em `collect_physics()`;
- escreve um `InputState` no `CharacterContext`;
- nunca altera estado de gameplay, exceto o próprio `InputState`;
- publica `pause_pressed` como intenção, não como pausa efetiva.

```gdscript
class_name InputState
extends RefCounted

var move: Vector2 = Vector2.ZERO
var look_delta: Vector2 = Vector2.ZERO
var run: bool = false
var interact_pressed: bool = false
var interact_held: bool = false
var pause_pressed: bool = false
var status_pressed: bool = false
var flashlight_pressed: bool = false
var zoom_held: bool = false
```

Consumo das intenções (quem lê o quê):

| Campo | Consumidor | Efeito |
|---|---|---|
| `move` | `IdleState`/`MoveState` → `context.move_intent` | direção desejada |
| `look_delta` | `CameraComponent` | yaw/pitch |
| `run` | `MovementComponent` | velocidade de corrida |
| `interact_pressed`/`interact_held` | `InteractionComponent` | foco + hold |
| `pause_pressed` | `CharacterBase` → `EventBus.pause_requested()` | `GameManager` decide pausar/retomar |
| `status_pressed` | `CharacterBase` → `EventBus.status_requested()` | UI de objetivos |
| `flashlight_pressed` | `LightComponent` | liga/desliga lanterna |
| `zoom_held` | `CameraComponent` | FOV/zoom |

Nenhum consumidor chama `Input.*`; todos leem o `InputState` do contexto.

### 2. Contexto

`CharacterContext` carrega o estado compartilhado do personagem:

```gdscript
class_name CharacterContext
extends RefCounted

var input_state: InputState = InputState.new()
var move_intent: Vector2 = Vector2.ZERO
var is_grounded: bool = false
var movement_velocity: Vector3 = Vector3.ZERO
var camera_yaw: float = 0.0
var interaction_target: Node = null
```

### 3. Pipeline

O gameplay roda em `_physics_process`; o look da câmera roda em `_process` para suavidade visual.

```
CharacterBase._physics_process(delta)
  └── _run_gameplay_pipeline(delta)
      ├── 1. InputComponent.collect_physics()
      ├── 2. CharacterStateMachine.update(delta)   # update_mode = MANUAL
      ├── 3. MovementComponent.physics_step(delta) # único move_and_slide()
      ├── 4. InteractionComponent.evaluate()
      ├── 5. AudioComponent.update_from_context(delta)
      └── 6. LightComponent.update_from_context(delta)

CharacterBase._process(delta)
  └── CameraComponent.update_look(delta)           # consome e reseta look_delta
```

### 4. HSM

- `CharacterStateMachine.update_mode = LimboHSM.UpdateMode.MANUAL`.
- `CharacterBase._physics_process` chama `_state_machine.update(delta)`.
- `IdleState` e `MoveState` implementam `_update(delta)` e disparam `&"to_move"` / `&"to_idle"`.
- Estados leem `context.input_state.move` e escrevem `context.move_intent`; não chamam `Input.*` e não chamam `move_and_slide()`.

### 5. Movimento

- `MovementComponent.physics_step(delta)` é o único dono de `character.move_and_slide()`.
- Ele lê `context.move_intent` (x = strafe, y = forward), converte para direção mundial usando `context.camera_yaw` (atualizado por `CameraComponent`), aplica gravidade, aceleração/desaceleração e atualiza `context.movement_velocity` e `context.is_grounded`.
- `AudioComponent` e `CameraComponent` consomem `context.movement_velocity`/`is_grounded`; não recalculam movimento.
- **Latência aceita:** `context.camera_yaw` é escrito por `CameraComponent` em `_process` e lido por `MovementComponent` no `_physics_process` seguinte. Isso introduz no máximo um frame de atraso entre olhar e direção de movimento, imperceptível a 60 Hz. A alternativa (recalcular o yaw dentro do pipeline de física) duplicaria a lógica de câmera e foi rejeitada.

### 6. Habilitação do gameplay

O pipeline não decide quando o jogo está ativo; ele apenas reage ao estado global.

- `CharacterBase` assina `EventBus.game_state_changed` em `_ready()`.
- `_gameplay_enabled` é `true` somente quando o estado é `RUNNING`.
- Com `_gameplay_enabled == false`, o `CharacterBase`:
  - não executa `_run_gameplay_pipeline()`;
  - chama `MovementComponent.stop()` uma vez na transição para desacelerar o corpo;
  - mantém `_process` ativo apenas para o fade/consumo de `look_delta`, se a UI permitir.
- `InputComponent` continua lendo eventos (para o menu), mas publica `InputState` zerado quando `_gameplay_enabled == false`.
- O `CharacterBase` propaga o estado chamando `InputComponent.set_gameplay_enabled(enabled)` e `MovementComponent.stop()` na transição.
- `GameManager` **não** referencia o `Player` diretamente; a mudança de estado chega via `EventBus`.

### Architecture Diagram

```
InputEvent (teclado/mouse/gamepad)
  └── InputComponent                 # único leitor
        ├── _unhandled_input()       # acumula mouse em look_delta
        └── collect_physics()        # amostra ações → context.input_state
                │
                ▼
        CharacterContext (RefCounted)
          input_state · move_intent · movement_velocity · is_grounded · camera_yaw
                │
      ┌─────────┴──────────┐
      ▼                    ▼
CharacterStateMachine   MovementComponent
(MANUAL, update())      (único move_and_slide())
      │                    │
      └── move_intent ─────┘
                │
                ▼
        CameraComponent.update_look()   # _process, consome look_delta
```

### 7. Mapa de input canônico

| Ação | Teclado/Mouse | Gamepad | Observação |
|---|---|---|---|
| `move_forward` | W | Axis 1, valor `-1` | Stick esquerdo para cima |
| `move_backward` | S | Axis 1, valor `+1` | Stick esquerdo para baixo |
| `move_left` | A | Axis 0, valor `-1` | Stick esquerdo para esquerda |
| `move_right` | D | Axis 0, valor `+1` | Stick esquerdo para direita |
| `look_left` | Mouse `-X` | Axis 2, valor `-1` | Stick direito para esquerda |
| `look_right` | Mouse `+X` | Axis 2, valor `+1` | Stick direito para direita |
| `look_up` | Mouse `-Y` | Axis 3, valor `-1` | Stick direito para cima |
| `look_down` | Mouse `+Y` | Axis 3, valor `+1` | Stick direito para baixo |
| `run` | Shift | Axis 5, `+1` (gatilho direito) | Corrida |
| `interact` | E | Button 2 (X/Square) | Interação contextual e confirmação em menus |
| `check_status` | T | Button 1 (B/Circle) | Abre status/objetivos |
| `pause` | Escape | Button 6 (Start) | Intenção de pausa |
| `flashlight` | F | Button 3 (Y/Triangle) | Liga/desliga lanterna |
| `zoom` | Right Mouse | Button 10 (Right Shoulder) | Zoom da câmera |

- Deadzone dos analógicos de movimento/look: `0.2`; gatilhos: `0.5`.
- Mouse look não é uma ação de `InputMap`; é tratado por `InputEventMouseMotion`.
- `ui_accept`/`ui_cancel` continuam sendo as ações nativas do Godot para UI.
- Os eventos físicos de `interact` são espelhados em `ui_accept` em `project.godot`; assim, E e o botão de interação do gamepad ativam o controle focado nos menus sem adicionar lógica específica a cada tela.

### Key Interfaces

```gdscript
# InputComponent
func set_gameplay_enabled(enabled: bool) -> void
func collect_physics() -> void
```

```gdscript
# MovementComponent
func physics_step(delta: float) -> void
func stop() -> void
```

```gdscript
# CameraComponent
func update_look(delta: float) -> void
```

```gdscript
# CharacterBase
var _gameplay_enabled: bool = false
func _on_game_state_changed(_previous: StringName, current: StringName) -> void
```

## Alternatives Considered

### Alternative 1: Cada componente lê `Input` diretamente

- **Description**: `MovementComponent` lê WASD, `CameraComponent` lê mouse, `InteractionComponent` lê `interact`.
- **Pros**: menos indireção; cada componente é autossuficiente.
- **Cons**: múltiplos leitores, deadzones divergentes, impossível simular input em teste sem mexer no `InputMap` global.
- **Rejection Reason**: quebra testabilidade e o contrato de ownership.

### Alternative 2: Estados leem `Input` diretamente (estilo demo do LimboAI)

- **Description**: `IdleState`/`MoveState` chamam `Input.get_vector()`.
- **Pros**: simples; o demo do LimboAI faz isso.
- **Cons**: acopla comportamento ao dispositivo; ignora `InputComponent`; dificulta remapeamento.
- **Rejection Reason**: o projeto quer um único leitor de input e componentes testáveis.

### Alternative 3: HSM automático em `PHYSICS` + componentes com `_physics_process`

- **Description**: deixar o `LimboHSM` atualizar sozinho e cada componente usar seu próprio `_physics_process`.
- **Pros**: menos código no `CharacterBase`; usa o default do addon.
- **Cons**: ordem depende da árvore de cena; risco de movimento duplicado; difícil testar o pipeline.
- **Rejection Reason**: ordem implícita é um risco arquitetural em um projeto que já teve ambiguidade de dono.

### Alternative 4: Movimento em `_process`

- **Description**: `MovementComponent` chama `move_and_slide()` em `_process`.
- **Pros**: mais simples de sincronizar com a câmera.
- **Cons**: errado para `CharacterBody3D`; colisão e gravidade ficam instáveis.
- **Rejection Reason**: física deve rodar em `_physics_process`.

## Consequences

### Positive

- Um único leitor de input e um único dono de movimento.
- Pipeline determinístico e testável.
- Estados independentes de dispositivo.
- Mapa de input corrigido e documentado.

### Negative

- O look da câmera é aplicado em `_process`, separado do gameplay; exige disciplina para consumir/resetar `look_delta`.
- O `CharacterBase` precisa chamar `_state_machine.update(delta)` manualmente.
- Um tick de latência de input físico é aceitável, mas precisa ser validado em playtest.
- O `CharacterBase` passa a depender de `EventBus.game_state_changed`; se o sinal não chegar (ex.: player instanciado antes do `GameManager`), o gameplay fica desabilitado por padrão.

### Risks

- **Risco**: `look_delta` acumular se a câmera não consumir.
  - **Mitigação**: `CameraComponent.update_look()` consome e zera; teste unitário.
- **Risco**: alguém chamar `move_and_slide()` fora do `MovementComponent`.
  - **Mitigação**: revisão de código + teste estático (`grep`/lint) proibindo a chamada.
- **Risco**: HSM e movimento ficarem fora de sincronia.
  - **Mitigação**: teste de integração que verifica `move_intent` e `velocity` após um tick.
- **Risco**: o player não receber o estado inicial e nunca habilitar o gameplay.
  - **Mitigação**: `_ready()` consulta `GameManager.get_state()` uma vez e assina o sinal depois; teste de integração de `game.tscn`.
- **Risco**: o atraso de um frame entre yaw e movimento aparecer como “deslize” em curvas fechadas.
  - **Mitigação**: playtest com mouse e analógico; se necessário, aplicar o yaw pendente no início do pipeline de física.

## Performance Implications

- **CPU**: desprezível; um `InputState` por personagem, sem alocações por frame.
- **Memory**: poucos KB por personagem.
- **Load Time**: sem impacto.
- **Network**: não aplicável.

## Migration Plan

1. Criar `InputState` e `CharacterContext`.
2. Implementar `InputComponent.collect_physics()` e o acumulador de mouse.
3. Implementar `MovementComponent.physics_step()` como único dono de `move_and_slide()`.
4. Ajustar `CameraComponent.update_look()` para consumir `look_delta`.
5. Configurar `CharacterStateMachine.update_mode = MANUAL` e chamar `update(delta)` no pipeline.
6. Assinar `EventBus.game_state_changed` no `CharacterBase` e implementar `_gameplay_enabled` + `MovementComponent.stop()`.
7. Registrar o mapa de input completo em `project.godot`.

## Validation Criteria

- Teste unitário: `InputState` reflete ações simuladas via `Input.action_press`.
- Teste unitário: `CameraComponent.update_look()` zera `look_delta`.
- Teste de integração: `MoveState` escreve `move_intent` e `MovementComponent` aplica velocidade.
- Teste estático: nenhum `Input.*` fora de `InputComponent`.
- Teste estático: nenhum `move_and_slide()` fora de `MovementComponent`.
- Teste de integração: `GAME_OVER`/`ENDING` param o pipeline e zeram o `InputState`.
- Teste de integração: `interact` (E e botão do gamepad) confirma o controle focado nos menus.
- Playtest: look responsivo e movimento estável em 60 Hz.

## Related Decisions

- `docs/architecture/adr-0001-componentes-e-hsm.md`
- `docs/architecture/adr-0003-fronteiras-dos-autoloads.md`
- `README.md` — seções “Arquitetura”, “Mapa de Input” e “Máquina de Estados”.
