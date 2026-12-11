class_name MoveState
extends CharacterLimboState
## Estado de locomoção: traduz input em move_intent (ADR-0002).
##
## Não aplica física e não chama move_and_slide(); isso é do MovementComponent.
## O estado apenas publica a intenção e despacha a volta para IdleState.


## Enquanto há intenção, copia o eixo de input para move_intent; quando o eixo
## zera, limpa a intenção, despacha to_idle e retorna no mesmo frame.
func _update(_delta: float) -> void:
	if character_context == null:
		return

	var move := character_context.input_state.move

	if move.is_zero_approx():
		character_context.move_intent = Vector2.ZERO
		dispatch(&"to_idle")
		return

	character_context.move_intent = move
