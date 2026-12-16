class_name PlayerTriggerArea
extends Area3D
## Base for volumes that react to Player entry (ADR-0004).
##
## Handles the layer/mask and body filter. Subclasses implement only the
## effect in _on_player_entered(), keeping the trigger decoupled from global
## state and from any character component. Does not decide death/ending.


## Configures the canonical layers (trigger detects player) and connects detection.
## The connection is made here so subclasses do not duplicate the wiring.
func _ready() -> void:
	collision_layer = PhysicsLayers.layer_value(&"trigger")
	collision_mask = PhysicsLayers.layer_value(&"player")
	body_entered.connect(_on_body_entered)


## Filters entry by Player type before delegating to the subclass hook.
func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		_on_player_entered(body)


## Subclass effect hook when the Player enters the volume. Default is no-op.
func _on_player_entered(_body: Node3D) -> void:
	pass
