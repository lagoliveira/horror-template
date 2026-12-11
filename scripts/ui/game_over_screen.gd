extends Control
## Tela de game over.
##
## Escuta EventBus.player_died, exibe a causa narrativa e oferece reiniciar ou
## voltar ao menu. Não altera o estado global; apenas publica intenções.


## Causas narrativas com texto próprio; demais usam o formato genérico.
const CAUSE_KEYS := {
	&"environment": "GAMEOVER_CAUSE_ENVIRONMENT",
	&"void": "GAMEOVER_CAUSE_VOID",
}

@onready var cause_label: Label = get_node_or_null("%CauseLabel") as Label
@onready var restart_button: Button = get_node_or_null("%RestartButton") as Button
@onready var menu_button: Button = get_node_or_null("%MenuButton") as Button


## Configura o processamento em pausa, começa oculto e liga botões e sinais.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	restart_button.pressed.connect(_on_restart_pressed)
	menu_button.pressed.connect(_on_menu_pressed)

	EventBus.player_died.connect(_on_player_died)
	EventBus.game_state_changed.connect(_on_game_state_changed)


## Desconecta os sinais ao sair da árvore.
func _exit_tree() -> void:
	if EventBus.player_died.is_connected(_on_player_died):
		EventBus.player_died.disconnect(_on_player_died)

	if EventBus.game_state_changed.is_connected(_on_game_state_changed):
		EventBus.game_state_changed.disconnect(_on_game_state_changed)


## Exibe a tela com a causa recebida e foca em Tentar de Novo.
func _on_player_died(cause: StringName) -> void:
	if cause.is_empty():
		cause_label.text = tr("GAMEOVER_CAUSE_ENVIRONMENT")
	elif CAUSE_KEYS.has(cause):
		cause_label.text = tr(CAUSE_KEYS[cause])
	else:
		cause_label.text = tr("GAMEOVER_CAUSE_GENERIC") % String(cause)

	visible = true
	restart_button.grab_focus()


## Oculta a tela quando o estado deixa de ser GAME_OVER.
func _on_game_state_changed(_previous: StringName, current: StringName) -> void:
	if current != &"GAME_OVER":
		visible = false


## Reinicia a sessão a partir do game over.
func _on_restart_pressed() -> void:
	EventBus.ui_sound_requested.emit(&"ui_confirm")
	GameManager.start_new_game()


## Volta ao menu principal.
func _on_menu_pressed() -> void:
	EventBus.ui_sound_requested.emit(&"ui_cancel")
	GameManager.go_to_menu()
