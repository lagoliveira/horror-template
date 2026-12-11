extends Control
## Sobreposição de pausa do menu.
##
## Só aparece quando o GameManager está em PAUSED com motivo &"menu"; a pausa do
## leitor de lore usa &"lore" e não deve abrir este menu. Processa com a árvore
## pausada e publica intenções; não altera o estado global diretamente.


@onready var resume_button: Button = get_node_or_null("%ResumeButton") as Button
@onready var restart_button: Button = get_node_or_null("%RestartButton") as Button
@onready var options_button: Button = get_node_or_null("%OptionsButton") as Button
@onready var menu_button: Button = get_node_or_null("%MenuButton") as Button
@onready var options_menu: Control = get_node_or_null("OptionsMenu") as Control


## Configura o processamento em pausa, começa oculto e liga botões e sinais.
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


## Desconecta o sinal ao sair da árvore para não deixar conexão pendurada.
func _exit_tree() -> void:
	if EventBus.game_state_changed.is_connected(_on_game_state_changed):
		EventBus.game_state_changed.disconnect(_on_game_state_changed)


## Retoma com ui_cancel/pause quando o menu está visível. Com as opções abertas,
## o painel consome o cancel primeiro; este guarda evita despausar por engano.
func _unhandled_input(event: InputEvent) -> void:
	if not visible or options_menu.visible:
		return

	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		EventBus.resume_requested.emit()
		get_viewport().set_input_as_handled()


## Mostra apenas na pausa de menu; pausas de lore ficam com o LoreReader.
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


## Publica a intenção de retomada; quem despausa é o GameManager.
func _on_resume_pressed() -> void:
	EventBus.ui_sound_requested.emit(&"ui_confirm")
	EventBus.resume_requested.emit()


## Reinicia a sessão a partir da pausa.
func _on_restart_pressed() -> void:
	EventBus.ui_sound_requested.emit(&"ui_confirm")
	GameManager.start_new_game()


## Abre as opções sobre a pausa; a árvore continua pausada.
func _on_options_pressed() -> void:
	EventBus.ui_sound_requested.emit(&"ui_confirm")
	options_menu.call("open")


## Devolve o foco ao botão principal de retomada quando o painel fecha.
func _on_options_closed() -> void:
	EventBus.ui_sound_requested.emit(&"ui_cancel")
	resume_button.grab_focus()


## Volta ao menu principal.
func _on_menu_pressed() -> void:
	EventBus.ui_sound_requested.emit(&"ui_cancel")
	GameManager.go_to_menu()
