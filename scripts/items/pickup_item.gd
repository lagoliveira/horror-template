class_name PickupItem
extends Area3D
## Collectible item in the world (ADR-0006).
##
## Validates the item, delegates collection to ItemManager, equips it in ItemComponent if
## requested, and removes the scene. Collection is idempotent in ItemManager; this script
## keeps no inventory and opens no UI.


## Definition registered when entering the tree. Optional: can be left null if
## the item was already registered elsewhere.
@export var definition: ItemDefinition
## ID to collect. If empty, it is derived from definition.id in _ready().
@export var item_id: StringName = &""
## If true, asks the character's ItemComponent to equip the collected item.
@export var equip_on_pickup: bool = false
## Short text displayed by the HUD when the item is focused.
@export var interaction_prompt: String = "PROMPT_PICK_UP"


## Configures the canonical layers (item detects player) and registers the definition
## in ItemManager, filling item_id from it when necessary.
func _ready() -> void:
	collision_layer = PhysicsLayers.layer_value(&"item")
	collision_mask = PhysicsLayers.layer_value(&"player")

	if definition != null:
		ItemManager.register_item(definition)

		if item_id.is_empty():
			item_id = definition.id


## Interaction contract (duck typing) called by InteractionComponent. Collects
## idempotently; if ItemManager.collect() returns false, nothing changes.
## On success, optionally equips and removes the scene from the world.
func interact(character: Node) -> void:
	if item_id.is_empty():
		push_error("PickupItem has no item_id.")
		return

	if not ItemManager.collect(item_id):
		return

	if equip_on_pickup:
		var item_component := character.get_component(&"Item") as ItemComponent
		var item: ItemDefinition = ItemManager.get_item(item_id)

		if item_component != null and item != null:
			item_component.equip(item)

	queue_free()
