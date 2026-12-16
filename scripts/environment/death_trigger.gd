class_name DeathTrigger
extends PlayerTriggerArea
## Volume that leads to narrative death (ADR-0004).
##
## There is no health/damage: entering the volume triggers GameManager.trigger_game_over().
## The base class handles Player detection; this script only declares the cause. The
## state guard and idempotency live in GameManager.


## Narrative cause passed to trigger_game_over (e.g. "environment", "void").
@export var cause: StringName = &"environment"


## Player entry: requests game over with the declared cause.
func _on_player_entered(_body: Node3D) -> void:
	GameManager.trigger_game_over(cause)
