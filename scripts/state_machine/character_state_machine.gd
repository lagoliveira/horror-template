class_name CharacterStateMachine
extends LimboHSM
## HSM de locomoção do personagem (ADR-0001).
##
## Não sobrescreve _update(): o HSM é atualizado manualmente pelo pipeline do
## CharacterBase com update_mode = MANUAL. A lógica vive nos estados-folha
## (IdleState/MoveState), que decidem intenção e disparam eventos de transição.


var character_context: CharacterContext


## Configura a HSM para atualização manual e guarda o contexto que será lido
## pelos estados. Deve ser chamado antes de initialize()/set_active().
func setup(p_context: CharacterContext) -> void:
	character_context = p_context
	update_mode = LimboHSM.UpdateMode.MANUAL
