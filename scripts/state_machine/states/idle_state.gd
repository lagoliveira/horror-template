class_name IdleState
extends CharacterLimboState
## Estado ocioso: apenas observa a intenção de movimento (ADR-0002).
##
## Não executa física nem lê input diretamente; consome o InputState publicado
## pelo InputComponent e despacha a transição para MoveState quando há intenção.


## Ao entrar, garante move_intent zerado para o MovementComponent desacelerar.
func _enter() -> void:
	if character_context != null:
		character_context.move_intent = Vector2.ZERO


## Sem intenção de movimento, permanece ocioso; com intenção, dispara to_move.
## O estado não aplica velocidade; apenas escreve move_intent/transição.
func _update(_delta: float) -> void:
	if character_context == null:
		return

	if character_context.input_state.move.is_zero_approx():
		return

	dispatch(&"to_move")
