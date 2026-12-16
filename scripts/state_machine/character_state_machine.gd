class_name CharacterStateMachine
extends LimboHSM
## Character locomotion HSM (ADR-0001).
##
## Does not override _update(): the HSM is updated manually by the CharacterBase
## pipeline with update_mode = MANUAL. Logic lives in the leaf states
## (IdleState/MoveState), which decide intent and dispatch transition events.


var character_context: CharacterContext


## Configures the HSM for manual updates and stores the context that will be read
## by the states. Must be called before initialize()/set_active().
func setup(p_context: CharacterContext) -> void:
	character_context = p_context
	update_mode = LimboHSM.UpdateMode.MANUAL
