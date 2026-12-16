class_name InputComponent
extends Component
## Single Input/InputEvent reader for the character (ADR-0002).
##
## Accumulates mouse motion in _unhandled_input, samples actions in
## collect_physics(), and publishes an InputState in CharacterContext. No other
## component or state calls Input.* for gameplay. Publishes intents; does not
## apply gameplay state.


@export_group("Movement Actions")
## Canonical InputMap actions for the movement axis. The input profile is
## resolved in project.godot, not here.
@export var move_left_action: StringName = &"move_left"
@export var move_right_action: StringName = &"move_right"
@export var move_forward_action: StringName = &"move_forward"
@export var move_backward_action: StringName = &"move_backward"

@export_group("Look Actions")
## Analog actions for look (the mouse is handled by InputEventMouseMotion).
@export var look_left_action: StringName = &"look_left"
@export var look_right_action: StringName = &"look_right"
@export var look_up_action: StringName = &"look_up"
@export var look_down_action: StringName = &"look_down"

@export_group("Actions")
@export var run_action: StringName = &"run"
@export var interact_action: StringName = &"interact"
@export var status_action: StringName = &"check_status"
@export var pause_action: StringName = &"pause"
@export var flashlight_action: StringName = &"flashlight"
@export var zoom_action: StringName = &"zoom"

@export_group("Look")
## Analog speed converted to "pixels" of look per second.
@export_range(1.0, 3000.0, 1.0) var gamepad_look_speed: float = 600.0

@export_group("Mouse")
## Captures the mouse when gameplay is enabled (ignored in headless).
@export var capture_mouse: bool = true


## Mirrors CharacterBase._gameplay_enabled. When false, publishes a zeroed
## InputState while still reading events only for the UI.
var gameplay_enabled: bool = true

var _mouse_captured: bool = false


func component_id() -> StringName:
	return &"Input"


## Accumulates relative mouse motion into look_delta when gameplay is active and
## the mouse is captured. Mouse events are not InputMap actions.
func _unhandled_input(event: InputEvent) -> void:
	if not is_initialized or not gameplay_enabled:
		return

	var mouse_motion := event as InputEventMouseMotion

	if mouse_motion != null:
		if _mouse_captured:
			context.input_state.look_delta += mouse_motion.relative
			get_viewport().set_input_as_handled()

		return


## Samples all actions and writes them to the context's InputState. Called at the
## start of the physics pipeline. With gameplay disabled, resets the state
## instead of reading actions, ensuring menu/pause do not move the character.
func collect_physics() -> void:
	if not is_initialized:
		return

	var state := context.input_state

	if not gameplay_enabled:
		state.reset()
		return

	state.move = Input.get_vector(
		move_left_action,
		move_right_action,
		move_forward_action,
		move_backward_action
	)

	var gamepad_look := Input.get_vector(
		look_left_action,
		look_right_action,
		look_up_action,
		look_down_action
	)

	state.look_delta += gamepad_look * gamepad_look_speed * get_physics_process_delta_time()

	state.run = Input.is_action_pressed(run_action)
	state.interact_pressed = Input.is_action_just_pressed(interact_action)
	state.interact_held = Input.is_action_pressed(interact_action)
	state.pause_pressed = Input.is_action_just_pressed(pause_action)
	state.status_pressed = Input.is_action_just_pressed(status_action)
	state.flashlight_pressed = Input.is_action_just_pressed(flashlight_action)
	state.zoom_held = Input.is_action_pressed(zoom_action)


## Enables/disables gameplay and adjusts mouse capture. When disabling, resets
## the InputState so no residual intents remain.
func set_gameplay_enabled(enabled: bool) -> void:
	gameplay_enabled = enabled

	if context != null and not enabled:
		context.input_state.reset()

	if enabled:
		_capture_mouse_if_requested()
	else:
		_release_mouse()


## Returns true when gameplay is enabled for the component.
func is_gameplay_enabled() -> bool:
	return gameplay_enabled


## Returns true when the mouse is captured by this component.
func is_mouse_captured() -> bool:
	return _mouse_captured


## Captures the mouse if requested; never captures in headless (no DisplayServer).
func _capture_mouse_if_requested() -> void:
	if not capture_mouse:
		return

	if DisplayServer.get_name() == "headless":
		return

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_mouse_captured = true


## Releases the mouse only if it was captured by this component, avoiding
## interfering with a mouse mode controlled by another screen.
func _release_mouse() -> void:
	if not _mouse_captured:
		return

	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_mouse_captured = false


## Ensures the mouse is released when leaving the tree (reloaded scene).
func _exit_tree() -> void:
	_release_mouse()
