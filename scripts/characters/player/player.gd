class_name Player
extends CharacterBase
## Protagonist: concrete instance of CharacterBase (ADR-0001).
##
## Adds no behavior of its own; all capability comes from the scene's components
## and HSM. The only extra responsibility is announcing spawn via EventBus after
## character initialization.


## CharacterBase hook called at the end of initialization: announces that the
## Player is ready for consumers that depend on the EventBus.player_spawned signal.
func _on_character_initialized() -> void:
	EventBus.player_spawned.emit(self)
