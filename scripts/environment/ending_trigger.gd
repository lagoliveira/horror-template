class_name EndingTrigger
extends PlayerTriggerArea
## Volume that requests the ending (ADR-0004).
##
## The lore condition is evaluated by the GameManager; the trigger only declares which
## ending should be requested. The base class handles Player detection.


## ID of the ending requested when entering the volume. Required (non-empty).
@export var ending_id: StringName = &""


## Player entry: validates ending_id and delegates to the GameManager. An empty ID raises
## an error instead of requesting an invalid ending.
func _on_player_entered(_body: Node3D) -> void:
	if ending_id.is_empty():
		push_error("EndingTrigger has no ending_id.")
		return

	GameManager.trigger_ending(ending_id)
