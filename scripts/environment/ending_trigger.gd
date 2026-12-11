class_name EndingTrigger
extends PlayerTriggerArea
## Volume que solicita o ending (ADR-0004).
##
## A condição de lore é avaliada pelo GameManager; o gatilho apenas declara qual
## declara qual ending deve ser solicitado. A base cuida da detecção do Player.


## ID do ending solicitado ao entrar no volume. Obrigatório (não vazio).
@export var ending_id: StringName = &""


## Entrada do Player: valida o ending_id e delega ao GameManager. ID vazio gera
## erro em vez de solicitar um ending inválido.
func _on_player_entered(_body: Node3D) -> void:
	if ending_id.is_empty():
		push_error("EndingTrigger sem ending_id.")
		return

	GameManager.trigger_ending(ending_id)
