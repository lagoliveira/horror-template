class_name IdleState
extends CharacterLimboState
## Idle state: only observes movement intent (ADR-0002).
##
## Does not run physics or read input directly; consumes the InputState published
## by InputComponent and dispatches the transition to MoveState when there is intent.


## On entry, ensures move_intent is zeroed so MovementComponent decelerates.
func _enter() -> void:
	if character_context != null:
		character_context.move_intent = Vector2.ZERO


## Without movement intent, stays idle; with intent, dispatches to_move.
## The state does not apply velocity; it only writes move_intent/transition.
func _update(_delta: float) -> void:
	if character_context == null:
		return

	if character_context.input_state.move.is_zero_approx():
		return

	dispatch(&"to_move")
