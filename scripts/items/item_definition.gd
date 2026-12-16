class_name ItemDefinition
extends Resource
## Data for a narrative or utility item (ADR-0006).
##
## Purely descriptive resource: does not collect, equip, or open UI. ItemManager
## registers/queries it, PickupItem triggers collection, and ItemComponent
## presents the visual scene.


## Stable item ID in snake_case; required for is_valid().
@export var id: StringName = &""
## Display name shown in UI.
@export var display_name: String = ""
## Description for UI/lore; free text.
@export_multiline var description: String = ""
## Icon for UI (inventory/reader), when available.
@export var icon: Texture2D
## Visual scene instantiated by ItemComponent when equipping the item.
@export var world_scene: PackedScene
## Lore entries registered/unlocked together with the item.
@export var lore_entries: Array[LoreEntry] = []


## Returns true when the item has the required minimum: a non-empty id.
func is_valid() -> bool:
	return not id.is_empty()
