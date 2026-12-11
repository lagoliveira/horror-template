class_name ItemComponent
extends Component
## Apresenta o item equipado na mão (ADR-0006).
##
## Não decide coleta nem inventário: apenas instancia/remove a cena visual do
## ItemDefinition em um anchor fornecido pela cena. A coleta e o estado de itens
## pertencem ao ItemManager; a decisão de equipar é de quem chama equip().


## Emitido após um item ser equipado com sucesso (com a definição do item).
signal item_equipped(item: ItemDefinition)
## Emitido após o item ser removido, mesmo que não houvesse item equipado.
signal item_unequipped()


## Node3D que recebe o visual do item na mão. Ausente, o item é equipado
## logicamente mas sem representação visual (apenas warning).
@export var hand_anchor_path: NodePath


## Definição do item atualmente equipado, ou null.
var equipped_item: ItemDefinition
var _hand_anchor: Node3D
var _visual: Node3D


func component_id() -> StringName:
	return &"Item"


## Resolve o anchor da mão e avisa se ele não existe. Não equipa nada por conta
## própria; equip() é sempre explícito.
func on_initialized() -> void:
	_hand_anchor = get_node_or_null(hand_anchor_path) as Node3D

	if _hand_anchor == null:
		push_warning("ItemComponent sem hand_anchor; o item não terá representação visual.")


## Equipa item, substituindo qualquer item atual. Item nulo gera erro e não
## altera o estado. A cena visual é instanciada apenas se houver anchor e
## world_scene; emite item_equipped ao final.
func equip(item: ItemDefinition) -> void:
	if item == null:
		push_error("ItemComponent.equip recebeu um item nulo.")
		return

	unequip()

	equipped_item = item

	if _hand_anchor != null and item.world_scene != null:
		_visual = item.world_scene.instantiate() as Node3D

		if _visual != null:
			_hand_anchor.add_child(_visual)

	item_equipped.emit(item)


## Remove o visual atual e limpa a definição equipada. Idempotente: sempre emite
## item_unequipped, mesmo sem item equipado.
func unequip() -> void:
	if _visual != null and is_instance_valid(_visual):
		_visual.queue_free()

	_visual = null
	equipped_item = null
	item_unequipped.emit()
