class_name PickupItem
extends Area3D
## Item coletável no mundo (ADR-0006).
##
## Valida o item, delega a coleta ao ItemManager, equipa no ItemComponent se
## solicitado e remove a cena. A coleta é idempotente no ItemManager; este script
## não guarda inventário nem abre UI.


## Definição registrada ao entrar na árvore. Opcional: pode ser deixada nula se
## o item já foi registrado em outro lugar.
@export var definition: ItemDefinition
## ID a coletar. Se vazio, é derivado de definition.id em _ready().
@export var item_id: StringName = &""
## Se true, pede ao ItemComponent do personagem que equipe o item coletado.
@export var equip_on_pickup: bool = false
## Texto curto exibido pelo HUD quando o item está em foco.
@export var interaction_prompt: String = "PROMPT_PICK_UP"


## Configura as camadas canônicas (item detecta player) e registra a definição
## no ItemManager, preenchendo item_id a partir dela quando necessário.
func _ready() -> void:
	collision_layer = PhysicsLayers.layer_value(&"item")
	collision_mask = PhysicsLayers.layer_value(&"player")

	if definition != null:
		ItemManager.register_item(definition)

		if item_id.is_empty():
			item_id = definition.id


## Contrato de interação (duck typing) chamado pelo InteractionComponent. Coleta
## de forma idempotente; se ItemManager.collect() retornar false, nada muda.
## Em sucesso, opcionalmente equipa e remove a cena do mundo.
func interact(character: Node) -> void:
	if item_id.is_empty():
		push_error("PickupItem sem item_id.")
		return

	if not ItemManager.collect(item_id):
		return

	if equip_on_pickup:
		var item_component := character.get_component(&"Item") as ItemComponent
		var item: ItemDefinition = ItemManager.get_item(item_id)

		if item_component != null and item != null:
			item_component.equip(item)

	queue_free()
