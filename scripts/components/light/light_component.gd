class_name LightComponent
extends Component
## Flashlight: on/off and beam (ADR-0002).
##
## Consumes context.input_state.flashlight_pressed. Oil and intensity are
## reserved for later content. Does not alter global state or read input
## directly.


## SpotLight3D that represents the beam; if absent, state is kept but has no
## visual effect (warning only).
@export var light_path: NodePath
## Initial flashlight state on initialization.
@export var starts_on: bool = false


## Logical flashlight state, independent of whether a light node is assigned.
var flashlight_on: bool = false

var _light: SpotLight3D


func component_id() -> StringName:
	return &"Light"


## Resolves the SpotLight3D and applies the initial state. Without a light, logs
## a warning instead of an error: the component remains functional as logical
## state.
func on_initialized() -> void:
	_light = get_node_or_null(light_path) as SpotLight3D

	if _light == null:
		push_warning("LightComponent has no SpotLight3D; the flashlight will have no visual effect.")

	flashlight_on = starts_on
	_apply_state()


## Toggles the flashlight when input records flashlight_pressed for the frame.
## Does not read Input directly; consumes the published InputState.
func update_from_context(_delta: float) -> void:
	if not is_initialized:
		return

	if context.input_state.flashlight_pressed:
		toggle()


## Flips the flashlight state and applies it to the light node.
func toggle() -> void:
	flashlight_on = not flashlight_on
	_apply_state()


## Synchronizes the light node's visibility with the logical state.
func _apply_state() -> void:
	if _light != null:
		_light.visible = flashlight_on
