class_name CharacterDefinition
extends Resource
## Data-driven identity and configuration of a character (ADR-0001).
##
## Gathers the data read by CharacterBase on initialization: identity, movement
## data, and physics layers. It is a purely descriptive resource: it contains no
## gameplay logic, does not read input, and stores no session state.


@export_group("Identity")
## Stable snake_case character ID; required for is_valid().
@export var character_id: StringName = &""
## Display name shown in UI. Not queried by gameplay logic.
@export var display_name: String = ""
## Free-form description for documentation/UI; no mechanical effect.
@export_multiline var description: String = ""

@export_group("Data")
## Movement parameters read by MovementComponent. When absent, the component
## uses its own exported fallback values.
@export var movement: MovementData

@export_group("Configuration")
## Physics layers by semantic name (ADR-0001, section 6): "layer" is the body
## layer and "mask" is the list of detected layers. Names are resolved by
## PhysicsLayers; never use raw layer bits.
@export var physics_layers: Dictionary = {
	"layer": &"player",
	"mask": [&"world", &"interactable", &"trigger", &"item"],
}


## Returns true when the resource has the minimum needed to be used:
## a non-empty character_id.
func is_valid() -> bool:
	return not character_id.is_empty()
