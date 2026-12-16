class_name CharacterBase
extends CharacterBody3D
## Character composition root (ADR-0001 and ADR-0002).
##
## It is the sole owner of the pipeline: initializes context/components/HSM,
## runs gameplay in _physics_process and camera look in _process. It does not
## read input directly, does not call move_and_slide(), and does not implement
## state _update(). Components and states only execute/decide; the order here is
## deterministic.


const STATE_RUNNING: StringName = &"RUNNING"

const COMPONENT_INPUT: StringName = &"Input"
const COMPONENT_MOVEMENT: StringName = &"Movement"
const COMPONENT_CAMERA: StringName = &"Camera"
const COMPONENT_INTERACTION: StringName = &"Interaction"
const COMPONENT_AUDIO: StringName = &"Audio"
const COMPONENT_LIGHT: StringName = &"Light"

const EVENT_TO_MOVE: StringName = &"to_move"
const EVENT_TO_IDLE: StringName = &"to_idle"


## Data-driven character definition; required and validated on initialization.
@export var character_definition: CharacterDefinition

@onready var component_container: ComponentContainer = (
	get_node_or_null("Components") as ComponentContainer
)

@onready var character_state_machine: CharacterStateMachine = (
	get_node_or_null("CharacterStateMachine") as CharacterStateMachine
)

## Shared context, created in _initialize() and injected into components.
var character_context: CharacterContext
var is_initialized: bool = false

# true only when the global state is RUNNING; see _on_game_state_changed.
var _gameplay_enabled: bool = false


func _ready() -> void:
	if not _initialize():
		return

	EventBus.game_state_changed.connect(_on_game_state_changed)
	# Synchronizes with the current state: if the player is born before the
	# GameManager, gameplay starts disabled until the next signal.
	_on_game_state_changed(&"", GameManager.get_state())


func _exit_tree() -> void:
	# Disconnects to avoid leaving a dangling connection in a reloaded scene.
	if EventBus.game_state_changed.is_connected(_on_game_state_changed):
		EventBus.game_state_changed.disconnect(_on_game_state_changed)


func _physics_process(delta: float) -> void:
	if not is_initialized or not _gameplay_enabled:
		return

	_run_gameplay_pipeline(delta)


func _process(delta: float) -> void:
	if not is_initialized:
		return

	# Look runs outside physics for visual smoothness; update_look consumes and
	# clears context.input_state.look_delta.
	var camera := get_component(COMPONENT_CAMERA) as CameraComponent

	if camera != null:
		camera.update_look(delta)

	if component_container != null:
		for component in component_container.get_components():
			component._process_component(delta)


## Initializes the character idempotently. Validates children and the definition,
## applies layers, creates the context, initializes components and the HSM, and
## fires the _on_character_initialized() hook. Returns false (with an error) if
## something essential is missing, leaving the character inert instead of
## partially configured.
func _initialize() -> bool:
	if is_initialized:
		return true

	if component_container == null:
		push_error("CharacterBase needs a child 'Components' with a ComponentContainer.")
		return false

	if character_state_machine == null:
		push_error("CharacterBase needs a child 'CharacterStateMachine'.")
		return false

	if character_definition == null:
		push_error("CharacterBase needs a CharacterDefinition.")
		return false

	if not character_definition.is_valid():
		push_error("CharacterDefinition assigned to CharacterBase is invalid.")
		return false

	_apply_definition_config()

	character_context = CharacterContext.new()

	if not character_context.initialize(self, character_definition):
		push_error("Could not initialize CharacterContext.")
		return false

	if not component_container.initialize(self, character_context):
		push_error("Could not initialize ComponentContainer.")
		return false

	character_context.set_component_container(component_container)
	component_container.notify_character_ready()
	_setup_state_machine()

	is_initialized = true
	_on_character_initialized()
	return true


## Resolves the physics layers from the definition's semantic names, using the
## canonical PhysicsLayers table. Never uses raw layer numbers.
func _apply_definition_config() -> void:
	var layer_name: StringName = StringName(
		character_definition.physics_layers.get("layer", &"player")
	)
	var mask_names: Array = character_definition.physics_layers.get("mask", [])

	set_collision_layer(PhysicsLayers.mask_for([layer_name]))
	set_collision_mask(PhysicsLayers.mask_for(mask_names))


## Configures the HSM in MANUAL mode: registers Idle <-> Move transitions,
## injects the context, and activates the HSM. Order matters: setup/transitions
## before initialize, and set_active(true) last so the initial state enters.
func _setup_state_machine() -> void:
	var idle_state := character_state_machine.get_node_or_null("IdleState") as LimboState
	var move_state := character_state_machine.get_node_or_null("MoveState") as LimboState

	if idle_state == null or move_state == null:
		push_error("CharacterStateMachine needs the IdleState and MoveState states.")
		return

	character_state_machine.setup(character_context)
	character_state_machine.add_transition(idle_state, move_state, EVENT_TO_MOVE)
	character_state_machine.add_transition(move_state, idle_state, EVENT_TO_IDLE)
	character_state_machine.initialize(self)
	character_state_machine.set_active(true)


## Runs the canonical gameplay order (ADR-0002): 1) input, 2) HSM, 3) the single
## move_and_slide(), 4) interaction, 5) audio, 6) light, 7) global intents, and 8)
## component hooks. Any missing component is ignored (optional).
func _run_gameplay_pipeline(delta: float) -> void:
	var input := get_component(COMPONENT_INPUT) as InputComponent

	if input != null:
		input.collect_physics()

	if character_state_machine != null and character_state_machine.is_active():
		character_state_machine.update(delta)

	var movement := get_component(COMPONENT_MOVEMENT) as MovementComponent

	if movement != null:
		movement.physics_step(delta)

	var interaction := get_component(COMPONENT_INTERACTION) as InteractionComponent

	if interaction != null:
		interaction.evaluate()

	var audio := get_component(COMPONENT_AUDIO) as AudioComponent

	if audio != null:
		audio.update_from_context(delta)

	var light := get_component(COMPONENT_LIGHT) as LightComponent

	if light != null:
		light.update_from_context(delta)

	_handle_global_intents()

	if component_container != null:
		for component in component_container.get_components():
			component._physics_process_component(delta)


## Converts InputState one-shot intents into global signals (pause/status) and
## clears the one-shots at the end, ensuring each press is consumed exactly once.
func _handle_global_intents() -> void:
	if character_context == null:
		return

	var state := character_context.input_state

	if state.pause_pressed:
		EventBus.pause_requested.emit()

	if state.status_pressed:
		EventBus.status_requested.emit()

	state.clear_one_shot()


## Reacts to the global state change (ADR-0002, section 6). Maintains
## _gameplay_enabled and propagates to InputComponent. On the enabled-to-disabled
## transition, zeroes the body's horizontal velocity once via MovementComponent.stop().
func _on_game_state_changed(_previous: StringName, current: StringName) -> void:
	var enabled := current == STATE_RUNNING
	var was_enabled := _gameplay_enabled

	_gameplay_enabled = enabled

	var input := get_component(COMPONENT_INPUT) as InputComponent

	if input != null:
		input.set_gameplay_enabled(enabled)

	if was_enabled and not enabled:
		var movement := get_component(COMPONENT_MOVEMENT) as MovementComponent

		if movement != null:
			movement.stop()


## Shortcut to get a component by ID. Returns null during initialization or when
## the optional component does not exist.
func get_component(component_id: StringName) -> Node:
	if component_container == null:
		return null

	return component_container.get_component(component_id)


## Returns true when gameplay is enabled (global state RUNNING).
func is_gameplay_enabled() -> bool:
	return _gameplay_enabled


## Hook for subclasses to react to the end of initialization. The default is a
## no-op; Player overrides it to emit EventBus.player_spawned.
func _on_character_initialized() -> void:
	pass
