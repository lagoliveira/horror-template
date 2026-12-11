class_name CharacterLimboState
extends LimboState
## Base dos estados-folha do CharacterBase (ADR-0001 e ADR-0002).
##
## Resolve o CharacterContext do agente uma única vez. Cada estado continua dono
## apenas do próprio comportamento (_enter/_update); a base não decide transições
## nem executa capacidades.


var character_context: CharacterContext


## Resolve o contexto via agent (CharacterBase) na entrada do estado. Sem agente
## ou contexto, registra erro e deixa character_context nulo; os estados-folha
## tratam o nulo como no-op.
func _setup() -> void:
	var base := agent as CharacterBase

	if base == null:
		push_error("%s precisa que o agente seja um CharacterBase." % name)
		return

	character_context = base.character_context

	if character_context == null:
		push_error("%s não encontrou o CharacterContext." % name)
