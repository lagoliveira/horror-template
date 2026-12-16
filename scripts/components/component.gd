class_name Component
extends Node
## Base of all character behavior (ADR-0001).
##
## The component does not schedule its own processing: CharacterBase runs the
## pipeline and calls explicit methods or the _process_component and
## _physics_process_component hooks. Components never locate others via
## get_node(); dependencies come through injection in initialize().


## Character that owns the component, injected by ComponentContainer.initialize().
var character: Node3D
## Shared character state, injected at initialization.
var context: CharacterContext
## Component container, used for lookup by ID (get_component).
var container: Node

var is_initialized: bool = false


## Injects the component's dependencies once. Returns true on success and on
## repeated calls (idempotent); returns false and logs an error when character,
## context, or container is null. Does not schedule processing.
func initialize(
	p_character: Node3D,
	p_context: CharacterContext,
	p_container: Node
) -> bool:
	if is_initialized:
		return true

	if p_character == null:
		push_error("Component %s needs a character." % name)
		return false

	if p_context == null:
		push_error("Component %s needs a CharacterContext." % name)
		return false

	if p_container == null:
		push_error("Component %s needs a ComponentContainer." % name)
		return false

	character = p_character
	context = p_context
	container = p_container
	is_initialized = true
	return true


## Unique component ID used by the container. Defaults to the node name;
## stable subclasses should return an explicit PascalCase ID.
func component_id() -> StringName:
	return name


## Shortcut to get another component by ID. Returns null before injection or
## when the ID does not exist; consumers should handle the null case (missing
## optional component).
func get_component(component_id: StringName) -> Node:
	if container == null:
		return null

	return container.get_component(component_id)


## Hook called once after injection completes. Subclasses override to resolve
## scene references; the default is a no-op.
func on_initialized() -> void:
	pass


## Hook called when the whole character finishes initializing (context,
## components, and HSM ready). The default is a no-op.
func on_character_ready() -> void:
	pass


## Optional hook run at the end of CharacterBase's physics pipeline.
## The default is a no-op; it does not replace the component's own
## _physics_process.
func _physics_process_component(_delta: float) -> void:
	pass


## Optional hook run in CharacterBase's _process. The default is a no-op; it
## does not replace the component's own _process.
func _process_component(_delta: float) -> void:
	pass
