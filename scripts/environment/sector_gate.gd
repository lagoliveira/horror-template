class_name SectorGate
extends Area3D
## Door between sectors. Never calls change_scene: delegates to LevelManager (ADR-0005).
##
## The actual transition (loading, fade, Player repositioning) is the responsibility
## of LevelManager; the gate only expresses the intent and destination.


## Destination sector; required for the transition.
@export var target_sector_id: StringName = &""
## Destination spawn within the target sector.
@export var target_spawn_id: StringName = &"default"
## If true, requires interact(); if false, fires on entering the volume.
@export var requires_interaction: bool = true
## Short text displayed by the HUD when the door is focused.
@export var interaction_prompt: String = "PROMPT_CROSS"


## Configures the canonical layers and, in automatic mode, connects body
## entry. In interaction mode, the transition comes from interact().
func _ready() -> void:
	collision_layer = PhysicsLayers.layer_value(&"interactable")
	collision_mask = PhysicsLayers.layer_value(&"player")

	if not requires_interaction:
		body_entered.connect(_on_body_entered)


## Interaction contract (duck typing) called by InteractionComponent.
func interact(_character: Node) -> void:
	_request_change()


## Player entry in automatic mode: requests the sector change.
func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		_request_change()


## Validates the destination and locates the LevelManager via group, without direct reference.
## Empty destination or missing LevelManager raises an error and aborts the transition.
func _request_change() -> void:
	if target_sector_id.is_empty():
		push_error("SectorGate has no target_sector_id.")
		return

	var level_manager := get_tree().get_first_node_in_group(&"level_manager") as LevelManager

	if level_manager == null:
		push_error("SectorGate could not find the LevelManager.")
		return

	level_manager.request_sector_change(target_sector_id, target_spawn_id)
