class_name ComponentContainer
extends Node
## Component registry and injection (ADR-0001).
##
## The container discovers child nodes that are Component, validates unique IDs,
## and injects character, context, and container. It does not schedule
## processing: it is a registry, not a scheduler. The pipeline belongs to
## CharacterBase.


## Character that owns the components, injected by CharacterBase.
var character: Node3D
## Shared context, injected by CharacterBase.
var context: CharacterContext

var is_initialized: bool = false

var _components: Dictionary[StringName, Component] = {}


## Initializes the registry and injects dependencies into child Components.
## Returns true on success or repeated calls; returns false and logs an error if
## character or context is null. Components with an empty/duplicate ID or that
## fail injection are reported and ignored, without breaking the container.
func initialize(p_character: Node3D, p_context: CharacterContext) -> bool:
	if is_initialized:
		return true

	if p_character == null:
		push_error("ComponentContainer needs a character.")
		return false

	if p_context == null:
		push_error("ComponentContainer needs a CharacterContext.")
		return false

	character = p_character
	context = p_context

	_register_child_components()

	is_initialized = true
	return true


## Returns the component registered for component_id, or null if absent.
## Consumers should assume that every component is optional.
func get_component(component_id: StringName) -> Node:
	return _components.get(component_id) as Node


## Returns true if a component is registered with the given ID.
func has_component(component_id: StringName) -> bool:
	return _components.has(component_id)


## Returns a list of all registered components, in dictionary order. Useful for
## running hooks without coupling to specific IDs.
func get_components() -> Array[Component]:
	var result: Array[Component] = []
	result.assign(_components.values())
	return result


## Returns how many components were successfully registered.
func get_component_count() -> int:
	return _components.size()


## Notifies all components that the character is ready, calling
## on_character_ready() once per component.
func notify_character_ready() -> void:
	for component in _components.values():
		component.on_character_ready()


## Scans children, injects dependencies, and registers valid Components. Empty
## or duplicate IDs and initialize() failures produce push_error and the
## problematic component is kept out of the registry.
func _register_child_components() -> void:
	for child in get_children():
		if child is not Component:
			continue

		var component := child as Component
		var component_id := component.component_id()

		if component_id.is_empty():
			push_error("Component without an ID: %s" % component.name)
			continue

		if _components.has(component_id):
			push_error("Duplicate component ID: %s" % component_id)
			continue

		if not component.initialize(character, context, self):
			push_error("Failed to initialize component: %s" % component_id)
			continue

		_components[component_id] = component
		component.on_initialized()
