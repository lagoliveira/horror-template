class_name MoveState
extends CharacterLimboState
## Locomotion state: translates input into move_intent (ADR-0002).
##
## Does not apply physics and does not call move_and_slide(); that is MovementComponent's job.
## The state only publishes intent and dispatches the return to IdleState.


## While there is intent, copies the input axis to move_intent; when the axis
## reaches zero, clears the intent, dispatches to_idle, and returns in the same frame.
func _update(_delta: float) -> void:
	if character_context == null:
		return

	var move := character_context.input_state.move

	if move.is_zero_approx():
		character_context.move_intent = Vector2.ZERO
		dispatch(&"to_idle")
		return

	character_context.move_intent = move
