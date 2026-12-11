# ADR-0001: Componentes de personagem e HSM

## Status
Aceito

## Date
2026-11-26

## Context

### Problem Statement

O README define uma arquitetura de componentes + HSM, mas mistura responsabilidades: `MovementComponent` e `MoveState` parecem disputar o movimento, `InputComponent` e os estados parecem disputar a leitura de input, `CameraComponent` aparece como `Component` e como `Node3D`, e o ciclo de vida do HSM não segue a API do LimboAI 1.8.1 (`initialize` + `set_active`). Nenhum código foi implementado ainda, então esta é a melhor hora para fechar o contrato.

### Constraints

- Godot 4.7-stable, GDScript.
- LimboAI 1.8.1 como GDExtension (não é plugin de editor).
- Sem combate, sem inimigos, sem hitboxes/hurtboxes.
- Escopo pequeno: 3–4 setores, 20–30 min, um protagonista.
- Projeto greenfield: não há código de jogo para migrar.
- Componentes precisam ser testáveis isoladamente.

### Requirements

- Comportamento adicionado por composição, não por herança de personagens.
- HSM event-based, com transições explícitas e ordem determinística.
- Componentes opcionais: a ausência de um nó remove o verbo, sem quebrar o personagem.
- Nenhum componente deve localizar outro com `get_node()`.
- O pipeline de atualização deve ter um único dono.

## Decision

### 1. Componente base

Todo comportamento de personagem é um `Component`:

- `Component` estende `Node` e declara `class_name Component`.
- `component_id() -> StringName` retorna um ID PascalCase único.
- O ciclo de vida é: `initialize(character, context, container)` → `on_initialized()` → `on_character_ready()` → métodos opcionais de processamento.
- Componentes não usam `_process`/`_physics_process` próprios para gameplay; são chamados pelo pipeline do `CharacterBase`.

### 2. Container

`ComponentContainer` estende `Node`, é filho do `CharacterBase` e:

- descobre os filhos que são `Component`;
- valida IDs duplicados ou vazios (erro explícito, não silencioso);
- registra por ID;
- injeta `character`, `context` e `container`;
- **não** agenda processamento. Ele é um registro, não um scheduler.

### 3. Composition root

`CharacterBase` é o único dono do pipeline:

- cria o `CharacterContext`;
- inicializa o container;
- inicializa a HSM;
- executa o pipeline de gameplay em `_physics_process`;
- executa o look da câmera em `_process`.

### 4. HSM

- `CharacterStateMachine` estende `LimboHSM`.
- `update_mode = LimboHSM.UpdateMode.MANUAL`.
- `initialize(self)` e `set_active(true)` são chamados explicitamente.
- `CharacterBase._physics_process` chama `_state_machine.update(delta)`.
- `CharacterStateMachine` **não** sobrescreve `_update()`; `_update()` é implementado apenas nos estados-folha (`IdleState`, `MoveState`).
- Estados decidem intenção e disparam eventos; componentes executam capacidade.

> Implementação: os estados-folha herdam de `CharacterLimboState`, que resolve o `CharacterContext` do agente em `_setup()`; `IdleState`/`MoveState` implementam apenas `_enter`/`_update`.

### 5. Câmera

- `CameraComponent` estende `Component` (Node) e é a única lógica que altera `CameraRig`/`Camera3D`.
- `CameraRig` (Node3D) e `Camera3D` são nós de cena, não componentes.
- `CameraComponent` referencia esses nós por exports; não usa `get_node()` em runtime para localizar outros componentes.
- `EquipmentComponent` não existe. O componente canônico de item é `ItemComponent`.

### 6. Camadas de física

`CharacterDefinition.physics_layers` usa nomes semânticos; `CharacterBase._apply_definition_config()` resolve para bits via a tabela canônica abaixo. Nenhum script deve usar números de camada soltos.

| Bit | Nome | Uso | Mask típica |
|---|---|---|---|
| 1 | `world` | geometria estática, chão, paredes | — |
| 2 | `player` | `CharacterBody3D` do protagonista | `world`, `interactable`, `trigger`, `item` |
| 3 | `interactable` | `Area3D` de foco/interação | `player` |
| 4 | `trigger` | volumes de morte e de transição de setor | `player` |
| 5 | `item` | pickups no mundo | `player` |
| 6 | `npc` | reservado; sem uso no escopo | `world`, `player` |

```gdscript
# CharacterDefinition
@export var physics_layers: Dictionary = {
	"layer": &"player",
	"mask": [&"world", &"interactable", &"trigger", &"item"],
}
```

- Os nomes são registrados em `project.godot` em `[layer_names]` (`3d_physics/layer_1` …).
- O mapeamento nome → bit vive em `scripts/physics/physics_layers.gd` (constante), não duplicado em cada cena.
- Camadas 7–32 ficam livres para uso futuro; não reservar sem ADR.

### Architecture Diagram

```
CharacterBase (CharacterBody3D)
├── Components (ComponentContainer)
│   ├── InputComponent
│   ├── MovementComponent
│   ├── CameraComponent
│   ├── InteractionComponent
│   ├── ItemComponent
│   ├── LightComponent
│   └── AudioComponent
├── CharacterStateMachine (LimboHSM, update_mode = MANUAL)
│   ├── IdleState (LimboState)
│   └── MoveState (LimboState)
├── CameraRig (Node3D)
│   └── Camera3D
├── CollisionShape3D
└── PlayerMesh
```

### Key Interfaces

```gdscript
class_name Component
extends Node

func component_id() -> StringName:
	return &""

func initialize(character: Node, context: RefCounted, container: Node) -> void:
	pass

func on_initialized() -> void:
	pass

func on_character_ready() -> void:
	pass

func _physics_process_component(_delta: float) -> void:
	pass

func _process_component(_delta: float) -> void:
	pass
```

```gdscript
class_name CharacterContext
extends RefCounted

var input_state: InputState
var move_intent: Vector2 = Vector2.ZERO
var is_grounded: bool = false
var interaction_target: Node = null
```

```gdscript
# CharacterBase
func _setup_state_machine() -> void:
	var hsm := _state_machine
	hsm.update_mode = LimboHSM.UpdateMode.MANUAL
	hsm.add_transition(_idle_state, _move_state, &"to_move")
	hsm.add_transition(_move_state, _idle_state, &"to_idle")
	hsm.initialize(self)
	hsm.set_active(true)
```

## Alternatives Considered

### Alternative 1: Herança de classes de personagem

- **Description**: classes como `Player` e `NPC` herdando de `CharacterBase`, com comportamento sobrescrito.
- **Pros**: simples para um único personagem; menos arquivos.
- **Cons**: explosão de subclasses; difícil compor comportamentos opcionais; testabilidade ruim.
- **Rejection Reason**: o projeto já precisa de componentes opcionais (lanterna, item na mão, áudio) e o escopo é pequeno demais para pagar o custo de herança.

### Alternative 2: FSM própria

- **Description**: implementar uma máquina de estados manual em GDScript, sem LimboAI.
- **Pros**: controle total; sem dependência de GDExtension.
- **Cons**: reimplementar eventos, guards, hierarquia e depuração; mais código de infraestrutura.
- **Rejection Reason**: LimboAI 1.8.1 já está instalado e cobre HSM event-based; o custo de mantê-lo é menor que o de uma FSM própria.

### Alternative 3: Todos os componentes como `Node3D`

- **Description**: fazer `Component` estender `Node3D` para que a câmera tenha transform.
- **Pros**: uniformidade de tipo; acesso direto a `global_transform`.
- **Cons**: todos os componentes carregam transform desnecessário; confunde a separação entre lógica e cena.
- **Rejection Reason**: `CameraComponent` não precisa ser o nó espacial; `CameraRig`/`Camera3D` já são. O componente apenas os controla.

## Consequences

### Positive

- Um único dono do pipeline e do HSM, com ordem determinística.
- Componentes testáveis sem cena completa.
- `CameraComponent` e `ItemComponent` sem duplicação de identidade.
- HSM compatível com a API real do LimboAI.

### Negative

- Mais arquivos e mais indireção que uma solução monolítica.
- O `CharacterBase` concentra a ordem do pipeline; mudanças de ordem exigem edição nele.
- A HSM em modo `MANUAL` exige que o `CharacterBase` a atualize explicitamente.

### Risks

- **Risco**: esquecer de chamar `set_active(true)` e a HSM nunca iniciar.
  - **Mitigação**: teste de integração que verifica `get_active_state()` após `_ready()`.
- **Risco**: componente opcional ausente causar `null` em consumidor.
  - **Mitigação**: contrato explícito de `get_component()` retornando `null` e testes por componente.
- **Risco**: alguém sobrescrever `_update()` no `CharacterStateMachine`.
  - **Mitigação**: revisão de código + comentário no script + teste de que o HSM atualiza o estado ativo.

## Performance Implications

- **CPU**: desprezível; lookup por dicionário O(1) e pipeline com número fixo de componentes.
- **Memory**: um `Component` por comportamento e um `CharacterContext` por personagem; custo irrelevante para um protagonista.
- **Load Time**: sem impacto relevante; scripts e cenas pequenas.
- **Network**: não aplicável.

## Migration Plan

Projeto greenfield. Ações:

1. Remover `EquipmentComponent` de qualquer referência e usar `ItemComponent`.
2. Criar `scripts/components/component.gd` e `component_container.gd`.
3. Criar `scripts/characters/character_context.gd`.
4. Criar `scripts/state_machine/character_state_machine.gd`, `idle_state.gd` e `move_state.gd`.
5. Criar `scripts/physics/physics_layers.gd` e registrar os nomes em `project.godot [layer_names]`.
6. Implementar o pipeline no `CharacterBase` conforme o ADR-0002.

## Validation Criteria

- Teste unitário: `ComponentContainer` rejeita ID duplicado e injeta dependências.
- Teste unitário: componente opcional ausente retorna `null` e o consumidor não quebra.
- Teste de integração: `player.tscn` inicia com `IdleState` ativo.
- Teste de integração: input de movimento transiciona `Idle → Move` e volta.
- Teste de dados: todo nome em `physics_layers` existe na tabela canônica e tem bit registrado.
- Revisão: nenhum `get_node()` usado para localizar componente; nenhum número de camada solto em cena/script.

## Related Decisions

- `docs/architecture/adr-0002-pipeline-de-input-e-atualizacao.md`
- `docs/architecture/adr-0003-fronteiras-dos-autoloads.md`
- `README.md` — seções “Arquitetura” e “Sistema de Componentes”.
