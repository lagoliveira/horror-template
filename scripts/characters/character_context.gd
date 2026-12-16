class_name CharacterContext
extends RefCounted
## Shared state of a character during the session.
##
## The context does not read input or apply physics. It only carries the state
## that components and the HSM exchange with each other (ADR-0001 and ADR-0002).
## It is the only communication channel between components, states, and
## CharacterBase.


## Character that owns the context.
var character: Node3D
## Definition used on initialization; provides MovementData and physics layers.
var definition: CharacterDefinition
## Component container, used for lookup by ID.
var component_container: Node

## Intents published by InputComponent (single input reader).
var input_state: InputState = InputState.new()

## Desired direction in local space (x = strafe, y = forward), written by HSM
## states and consumed by MovementComponent.
var move_intent: Vector2 = Vector2.ZERO
## Result of the last physics_step(): true when the body is on the floor.
var is_grounded: bool = false
## Resulting velocity published by MovementComponent for audio/camera.
var movement_velocity: Vector3 = Vector3.ZERO
## Camera yaw in radians, written by CameraComponent and used by MovementComponent
## to convert local intent into a world direction.
var camera_yaw: float = 0.0
## Current interaction target (or null), written by InteractionComponent.
var interaction_target: Node = null

var is_initialized: bool = false


## Initializes the context with valid character and definition. Returns true on
## success or repeated calls; returns false and logs an error if any argument is
## null or the definition is invalid.
func initialize(p_character: Node3D, p_definition: CharacterDefinition) -> bool:
	if is_initialized:
		return true

	if p_character == null:
		push_error("CharacterContext needs a character.")
		return false

	if p_definition == null:
		push_error("CharacterContext needs a CharacterDefinition.")
		return false

	if not p_definition.is_valid():
		push_error("Invalid CharacterDefinition in CharacterContext.")
		return false

	character = p_character
	definition = p_definition
	is_initialized = true
	return true


## Registers the component container after it is initialized. Called once by
## CharacterBase; does not validate the argument to allow the current chaining.
func set_component_container(container: Node) -> void:
	component_container = container


## Returns the component registered for component_id, or null if the container
## has not been set yet or the ID does not exist.
func get_component(component_id: StringName) -> Node:
	if component_container == null:
		return null

	return component_container.get_component(component_id)


## Clears the interaction target. Used when focus is lost, preventing consumers
## from keeping a reference to an already invalid target.
func clear_interaction_target() -> void:
	interaction_target = null
