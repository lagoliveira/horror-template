class_name PhysicsLayers
extends RefCounted
## Canonical 3D physics layer table (ADR-0001, section 6).
##
## Semantic names are resolved to bits here. No script or scene should
## use loose layer numbers. Layers 7–32 are free; do not reserve them without
## an ADR. The names must also be registered in project.godot [layer_names].


const WORLD := 1
const PLAYER := 2
const INTERACTABLE := 3
const TRIGGER := 4
const ITEM := 5
const NPC := 6

## Semantic name -> bit number (1-based) map used by layer_value/mask_for.
const LAYER_BITS: Dictionary = {
	&"world": WORLD,
	&"player": PLAYER,
	&"interactable": INTERACTABLE,
	&"trigger": TRIGGER,
	&"item": ITEM,
	&"npc": NPC,
}


## Returns the layer bit (1-based). Unknown name logs an error and returns 0,
## which callers treat as an invalid layer.
static func layer_bit(layer_name: StringName) -> int:
	var bit: int = LAYER_BITS.get(layer_name, 0)

	if bit == 0:
		push_error("Unknown physics layer: %s" % layer_name)

	return bit


## Returns the mask value (1 << (bit - 1)) for a single layer. Unknown
## name results in 0 (no bits) after the layer_bit() error.
static func layer_value(layer_name: StringName) -> int:
	var bit := layer_bit(layer_name)

	if bit == 0:
		return 0

	return 1 << (bit - 1)


## Combines multiple layers with OR into a mask. Invalid names contribute 0
## (and log an error via layer_value), without interrupting the others.
static func mask_for(layer_names: Array) -> int:
	var mask := 0

	for layer_name in layer_names:
		mask |= layer_value(StringName(layer_name))

	return mask
