class_name ItemComponent
extends Component
## Presents the equipped item in the hand (ADR-0006).
##
## Does not decide collection or inventory: it only instantiates/removes the
## ItemDefinition's visual scene at an anchor provided by the scene. Collection
## and item state belong to the ItemManager; the decision to equip belongs to
## whoever calls equip().


## Emitted after an item is equipped successfully (with the item definition).
signal item_equipped(item: ItemDefinition)
## Emitted after the item is removed, even if no item was equipped.
signal item_unequipped()


## Node3D that receives the item visual in the hand. If absent, the item is
## equipped logically but without visual representation (warning only).
@export var hand_anchor_path: NodePath


## Definition of the currently equipped item, or null.
var equipped_item: ItemDefinition
var _hand_anchor: Node3D
var _visual: Node3D


func component_id() -> StringName:
	return &"Item"


## Resolves the hand anchor and warns if it does not exist. Does not equip
## anything on its own; equip() is always explicit.
func on_initialized() -> void:
	_hand_anchor = get_node_or_null(hand_anchor_path) as Node3D

	if _hand_anchor == null:
		push_warning("ItemComponent has no hand_anchor; the item will have no visual representation.")


## Equips an item, replacing any current item. A null item logs an error and
## does not alter state. The visual scene is instantiated only if there is an
## anchor and world_scene; emits item_equipped at the end.
func equip(item: ItemDefinition) -> void:
	if item == null:
		push_error("ItemComponent.equip received a null item.")
		return

	unequip()

	equipped_item = item

	if _hand_anchor != null and item.world_scene != null:
		_visual = item.world_scene.instantiate() as Node3D

		if _visual != null:
			_hand_anchor.add_child(_visual)

	item_equipped.emit(item)


## Removes the current visual and clears the equipped definition. Idempotent:
## always emits item_unequipped, even without an equipped item.
func unequip() -> void:
	if _visual != null and is_instance_valid(_visual):
		_visual.queue_free()

	_visual = null
	equipped_item = null
	item_unequipped.emit()
