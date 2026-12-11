class_name DeathTrigger
extends PlayerTriggerArea
## Volume que leva à morte narrativa (ADR-0004).
##
## Não há vida/dano: entrar no volume dispara GameManager.trigger_game_over().
## A base cuida da detecção do Player; este script só declara a causa. A guarda
## de estado e a idempotência ficam no GameManager.


## Causa narrativa repassada a trigger_game_over (ex.: "environment", "void").
@export var cause: StringName = &"environment"


## Entrada do Player: solicita o game over com a causa declarada.
func _on_player_entered(_body: Node3D) -> void:
	GameManager.trigger_game_over(cause)
