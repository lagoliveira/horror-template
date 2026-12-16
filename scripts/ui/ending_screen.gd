extends Control
## Ending screen.
##
## Listens to EventBus.ending_requested, displays the reached ending, and offers
## restart or return to menu. Does not change global state.


## Known endings with their own title; others show the raw ID.
const ENDING_KEYS := {
	&"ending_truth": "ENDING_TRUTH_TITLE",
}

@onready var ending_label: Label = get_node_or_null("%EndingLabel") as Label
@onready var restart_button: Button = get_node_or_null("%RestartButton") as Button
@onready var menu_button: Button = get_node_or_null("%MenuButton") as Button


## Configures processing during pause, starts hidden, and wires buttons and signals.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	restart_button.pressed.connect(_on_restart_pressed)
	menu_button.pressed.connect(_on_menu_pressed)

	EventBus.ending_requested.connect(_on_ending_requested)
	EventBus.game_state_changed.connect(_on_game_state_changed)


## Disconnects signals when leaving the tree.
func _exit_tree() -> void:
	if EventBus.ending_requested.is_connected(_on_ending_requested):
		EventBus.ending_requested.disconnect(_on_ending_requested)

	if EventBus.game_state_changed.is_connected(_on_game_state_changed):
		EventBus.game_state_changed.disconnect(_on_game_state_changed)


## Displays the screen with the received ending and focuses Restart.
func _on_ending_requested(ending_id: StringName) -> void:
	if ending_id.is_empty():
		ending_label.text = tr("ENDING_FALLBACK")
	elif ENDING_KEYS.has(ending_id):
		ending_label.text = tr(ENDING_KEYS[ending_id])
	else:
		ending_label.text = tr("ENDING_GENERIC") % String(ending_id)

	visible = true
	restart_button.grab_focus()


## Hides the screen when the state leaves ENDING.
func _on_game_state_changed(_previous: StringName, current: StringName) -> void:
	if current != &"ENDING":
		visible = false


## Restarts the session from the ending.
func _on_restart_pressed() -> void:
	EventBus.ui_sound_requested.emit(&"ui_confirm")
	GameManager.start_new_game()


## Returns to the main menu.
func _on_menu_pressed() -> void:
	EventBus.ui_sound_requested.emit(&"ui_cancel")
	GameManager.go_to_menu()
