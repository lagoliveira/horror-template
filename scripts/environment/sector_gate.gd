class_name SectorGate
extends Area3D
## Porta entre setores. Nunca chama change_scene: delega ao LevelManager (ADR-0005).
##
## A troca efetiva (carregamento, fade, reposição do Player) é responsabilidade
## do LevelManager; o gate apenas expressa a intenção e o destino.


## Setor de destino; obrigatório para a troca.
@export var target_sector_id: StringName = &""
## Spawn de destino dentro do setor alvo.
@export var target_spawn_id: StringName = &"default"
## Se true, exige interact(); se false, dispara ao entrar no volume.
@export var requires_interaction: bool = true
## Texto curto exibido pelo HUD quando a porta está em foco.
@export var interaction_prompt: String = "PROMPT_CROSS"


## Configura as camadas canônicas e, no modo automático, conecta a entrada do
## corpo. No modo por interação, a troca vem de interact().
func _ready() -> void:
	collision_layer = PhysicsLayers.layer_value(&"interactable")
	collision_mask = PhysicsLayers.layer_value(&"player")

	if not requires_interaction:
		body_entered.connect(_on_body_entered)


## Contrato de interação (duck typing) chamado pelo InteractionComponent.
func interact(_character: Node) -> void:
	_request_change()


## Entrada do Player no modo automático: solicita a troca de setor.
func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		_request_change()


## Valida o destino e localiza o LevelManager por grupo, sem referência direta.
## Destino vazio ou ausência do LevelManager geram erro e abortam a troca.
func _request_change() -> void:
	if target_sector_id.is_empty():
		push_error("SectorGate sem target_sector_id.")
		return

	var level_manager := get_tree().get_first_node_in_group(&"level_manager") as LevelManager

	if level_manager == null:
		push_error("SectorGate não encontrou o LevelManager.")
		return

	level_manager.request_sector_change(target_sector_id, target_spawn_id)
