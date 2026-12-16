class_name CharacterLimboState
extends LimboState
## Base for CharacterBase leaf states (ADR-0001 and ADR-0002).
##
## Resolves the agent's CharacterContext only once. Each state still owns
## only its own behavior (_enter/_update); the base does not decide transitions
## or execute capabilities.


var character_context: CharacterContext


## Resolves the context via the agent (CharacterBase) on state entry. Without an agent
## or context, logs an error and leaves character_context null; leaf states
## treat null as a no-op.
func _setup() -> void:
	var base := agent as CharacterBase

	if base == null:
		push_error("%s requires the agent to be a CharacterBase." % name)
		return

	character_context = base.character_context

	if character_context == null:
		push_error("%s could not find the CharacterContext." % name)
