extends Control
## Game over screen.
##
## Listens to EventBus.player_died, displays the narrative cause, and offers restart or
## return to menu. Does not change global state; only publishes intents.


## Narrative causes with their own text; others use the generic format.
const CAUSE_KEYS := {
	&"environment": "GAMEOVER_CAUSE_ENVIRONMENT",
	&"void": "GAMEOVER_CAUSE_VOID",
}

@onready var cause_label: Label = get_node_or_null("%CauseLabel") as Label
@onready var restart_button: Button = get_node_or_null("%RestartButton") as Button
@onready var menu_button: Button = get_node_or_null("%MenuButton") as Button


## Configures processing during pause, starts hidden, and wires buttons and signals.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	restart_button.pressed.connect(_on_restart_pressed)
	menu_button.pressed.connect(_on_menu_pressed)

	EventBus.player_died.connect(_on_player_died)
	EventBus.game_state_changed.connect(_on_game_state_changed)


## Disconnects signals when leaving the tree.
func _exit_tree() -> void:
	if EventBus.player_died.is_connected(_on_player_died):
		EventBus.player_died.disconnect(_on_player_died)

	if EventBus.game_state_changed.is_connected(_on_game_state_changed):
		EventBus.game_state_changed.disconnect(_on_game_state_changed)


## Displays the screen with the received cause and focuses Try Again.
func _on_player_died(cause: StringName) -> void:
	if cause.is_empty():
		cause_label.text = tr("GAMEOVER_CAUSE_ENVIRONMENT")
	elif CAUSE_KEYS.has(cause):
		cause_label.text = tr(CAUSE_KEYS[cause])
	else:
		cause_label.text = tr("GAMEOVER_CAUSE_GENERIC") % String(cause)

	visible = true
	restart_button.grab_focus()


## Hides the screen when the state leaves GAME_OVER.
func _on_game_state_changed(_previous: StringName, current: StringName) -> void:
	if current != &"GAME_OVER":
		visible = false


## Restarts the session from game over.
func _on_restart_pressed() -> void:
	EventBus.ui_sound_requested.emit(&"ui_confirm")
	GameManager.start_new_game()


## Returns to the main menu.
func _on_menu_pressed() -> void:
	EventBus.ui_sound_requested.emit(&"ui_cancel")
	GameManager.go_to_menu()
