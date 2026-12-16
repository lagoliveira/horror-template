extends Control
## Menu pause overlay.
##
## Only appears when GameManager is in PAUSED with reason &"menu"; the lore
## reader pause uses &"lore" and must not open this menu. Processes with the tree
## paused and publishes intents; does not change global state directly.


@onready var resume_button: Button = get_node_or_null("%ResumeButton") as Button
@onready var restart_button: Button = get_node_or_null("%RestartButton") as Button
@onready var options_button: Button = get_node_or_null("%OptionsButton") as Button
@onready var menu_button: Button = get_node_or_null("%MenuButton") as Button
@onready var options_menu: Control = get_node_or_null("OptionsMenu") as Control


## Configures processing during pause, starts hidden, and wires buttons and signals.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	resume_button.pressed.connect(_on_resume_pressed)
	restart_button.pressed.connect(_on_restart_pressed)
	options_button.pressed.connect(_on_options_pressed)
	menu_button.pressed.connect(_on_menu_pressed)
	options_menu.closed.connect(_on_options_closed)

	EventBus.game_state_changed.connect(_on_game_state_changed)
	_on_game_state_changed(&"", GameManager.get_state())


## Disconnects the signal when leaving the tree to avoid a dangling connection.
func _exit_tree() -> void:
	if EventBus.game_state_changed.is_connected(_on_game_state_changed):
		EventBus.game_state_changed.disconnect(_on_game_state_changed)


## Resumes with ui_cancel/pause when the menu is visible. With options open,
## the panel consumes cancel first; this guard prevents accidentally unpausing.
func _unhandled_input(event: InputEvent) -> void:
	if not visible or options_menu.visible:
		return

	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		EventBus.resume_requested.emit()
		get_viewport().set_input_as_handled()


## Shows only during a menu pause; lore pauses stay with LoreReader.
func _on_game_state_changed(_previous: StringName, current: StringName) -> void:
	var should_show: bool = (
		current == &"PAUSED"
		and GameManager.get_pause_reason() == &"menu"
	)

	visible = should_show

	if should_show:
		resume_button.grab_focus()
	else:
		options_menu.call("force_close")


## Publishes the resume intent; GameManager performs the unpause.
func _on_resume_pressed() -> void:
	EventBus.ui_sound_requested.emit(&"ui_confirm")
	EventBus.resume_requested.emit()


## Restarts the session from pause.
func _on_restart_pressed() -> void:
	EventBus.ui_sound_requested.emit(&"ui_confirm")
	GameManager.start_new_game()


## Opens options over pause; the tree remains paused.
func _on_options_pressed() -> void:
	EventBus.ui_sound_requested.emit(&"ui_confirm")
	options_menu.call("open")


## Returns focus to the main resume button when the panel closes.
func _on_options_closed() -> void:
	EventBus.ui_sound_requested.emit(&"ui_cancel")
	resume_button.grab_focus()


## Returns to the main menu.
func _on_menu_pressed() -> void:
	EventBus.ui_sound_requested.emit(&"ui_cancel")
	GameManager.go_to_menu()
