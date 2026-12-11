extends Control
## Menu principal do template.
##
## Cena inicial do projeto. Apenas publica intenções (novo jogo, opções, sair) e
## delega ao GameManager; não altera estado de jogo diretamente. O painel de
## opções é uma cena reutilizável (`options_menu.tscn`) também usada na pausa.


@onready var new_game_button: Button = get_node_or_null("%NewGameButton") as Button
@onready var options_button: Button = get_node_or_null("%OptionsButton") as Button
@onready var quit_button: Button = get_node_or_null("%QuitButton") as Button
@onready var options_menu: Control = get_node_or_null("OptionsMenu") as Control


## Entra no estado MENU, libera o mouse e liga os botões. O foco inicial fica em
## Novo Jogo para navegação por teclado e gamepad.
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


## Retorna true quando o binário foi iniciado com `-- --release-smoke`.
func _is_release_smoke() -> bool:
	return OS.get_cmdline_user_args().has("--release-smoke")


## Inicia um novo jogo automaticamente para a validação do binário exportado.
func _start_release_smoke() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_on_new_game_pressed()


## Inicia uma nova sessão; o GameManager carrega game.tscn e reseta o progresso.
func _on_new_game_pressed() -> void:
	EventBus.ui_sound_requested.emit(&"ui_confirm")
	GameManager.start_new_game()


## Abre o painel de opções sobre o menu.
func _on_options_pressed() -> void:
	EventBus.ui_sound_requested.emit(&"ui_confirm")
	options_menu.call("open")


## Devolve o foco ao menu quando o painel de opções fecha.
func _on_options_closed() -> void:
	EventBus.ui_sound_requested.emit(&"ui_cancel")
	new_game_button.grab_focus()


## Encerra a aplicação pelo caminho gracioso do SoundManager: o áudio é parado e
## o quit espera dois frames para o mixer descartar os playbacks.
func _on_quit_pressed() -> void:
	EventBus.ui_sound_requested.emit(&"ui_cancel")
	SoundManager.request_quit()
