extends Control
## Template main menu.
##
## Initial scene of the project. Only publishes intents (new game, options, quit) and
## delegates to GameManager; does not change game state directly. The options
## panel is a reusable scene (`options_menu.tscn`) also used in pause.


@onready var new_game_button: Button = get_node_or_null("%NewGameButton") as Button
@onready var options_button: Button = get_node_or_null("%OptionsButton") as Button
@onready var quit_button: Button = get_node_or_null("%QuitButton") as Button
@onready var options_menu: Control = get_node_or_null("OptionsMenu") as Control


## Enters the MENU state, releases the mouse, and wires the buttons. Initial focus stays on
## New Game for keyboard and gamepad navigation.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameManager.enter_menu_state()

	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	new_game_button.pressed.connect(_on_new_game_pressed)
	options_button.pressed.connect(_on_options_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	options_menu.closed.connect(_on_options_closed)

	new_game_button.grab_focus()

	if _is_release_smoke():
		print("RELEASE_SMOKE_MENU")
		_start_release_smoke.call_deferred()


## Returns true when the binary was started with `-- --release-smoke`.
func _is_release_smoke() -> bool:
	return OS.get_cmdline_user_args().has("--release-smoke")


## Starts a new game automatically for validation of the exported binary.
func _start_release_smoke() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_on_new_game_pressed()


## Starts a new session; GameManager loads game.tscn and resets progress.
func _on_new_game_pressed() -> void:
	EventBus.ui_sound_requested.emit(&"ui_confirm")
	GameManager.start_new_game()


## Opens the options panel over the menu.
func _on_options_pressed() -> void:
	EventBus.ui_sound_requested.emit(&"ui_confirm")
	options_menu.call("open")


## Returns focus to the menu when the options panel closes.
func _on_options_closed() -> void:
	EventBus.ui_sound_requested.emit(&"ui_cancel")
	new_game_button.grab_focus()


## Quits the application through SoundManager's graceful path: audio is stopped and
## quit waits two frames for the mixer to discard playbacks.
func _on_quit_pressed() -> void:
	EventBus.ui_sound_requested.emit(&"ui_cancel")
	SoundManager.request_quit()
