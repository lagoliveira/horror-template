extends SceneTree
## Smoke test manual do fluxo de UI (S1-01..S1-03).
##
## Executar com:
##   godot --headless --path . --script res://tests/ui_smoke.gd
## Cobre boot em MENU, confirmação por interact, novo jogo, pausa/retomada, fila
## de lore, ending pendente e visibilidade das telas. Sai com código 0 em sucesso
## e 1 na primeira falha.
##
## Autoloads são acessados via root.get_node() porque --script compila antes da
## criação dos singletons globais; nomes de classe (LoreEntry etc.) continuam
## disponíveis pelo cache de classes do projeto.

## Alvo de interação falso: evita instanciar PickupItem no modo --script, onde
## scripts que referenciam autoloads não compilam antes dos singletons.
class FakeTarget extends Node:
	var interaction_prompt: String = "Pegar"
	var requires_interaction: bool = true


var _step: int = 0
var _game_manager: Node
var _event_bus: Node
var _item_manager: Node
var _reader: Node
var _pause_menu: Node
var _ending_screen: Node


func _initialize() -> void:
	# Textos de cena guardam a chave crua; a tradução acontece na saída. Fixar
	# pt_BR mantém as asserções independentes do locale da máquina.
	TranslationServer.set_locale("pt_BR")
	_game_manager = root.get_node_or_null("GameManager")
	_event_bus = root.get_node_or_null("EventBus")
	_item_manager = root.get_node_or_null("ItemManager")

	_check(_game_manager != null, "GameManager disponível")
	_check(_event_bus != null, "EventBus disponível")
	_check(_item_manager != null, "ItemManager disponível")

	change_scene_to_file("res://scenes/ui/main_menu.tscn")


func _process(_delta: float) -> bool:
	_step += 1

	match _step:
		5:
			_check(_get_state() == &"MENU", "boot entra em MENU")
			_check(_interact_mirrors_ui_accept(), "interact está espelhado em ui_accept")
			_check_options_menu(current_scene, "menu principal")
			_press_interact()
		10:
			_check(_get_state() == &"RUNNING", "novo jogo entra em RUNNING")
			_check(
				current_scene != null
				and current_scene.scene_file_path == "res://scenes/main/game.tscn",
				"game.tscn carregada"
			)
			_pause_menu = current_scene.get_node_or_null("UILayer/PauseMenu")
			_check(_pause_menu != null, "PauseMenu existe")
			_event_bus.emit_signal("pause_requested")
		12:
			_check(_get_state() == &"PAUSED", "pausa entra em PAUSED")
			_check(_get_pause_reason() == &"menu", "motivo da pausa é menu")
			_check(bool(_pause_menu.get("visible")), "PauseMenu visível na pausa")
			_check_options_menu(_pause_menu, "pausa")
			_press_interact_gamepad()
		14:
			_check(_get_state() == &"RUNNING", "interact do gamepad retoma a pausa")
			_setup_lore()
		18:
			_check(_get_state() == &"PAUSED", "lore pausa o jogo")
			_check(_get_pause_reason() == &"lore", "motivo da pausa é lore")
			_reader = current_scene.get_node_or_null("UILayer/LoreReader")
			_check(_reader != null and bool(_reader.get("visible")), "LoreReader visível")
			_reader.call("close")
		20:
			_check(bool(_reader.get("visible")), "segundo lore entra na fila")
			_reader.call("close")
		22:
			_check(_get_state() == &"ENDING", "ending pendente dispara ao retomar")
			_ending_screen = current_scene.get_node_or_null("UILayer/EndingScreen")
			_check(
				_ending_screen != null and bool(_ending_screen.get("visible")),
				"EndingScreen visível"
			)
			_game_manager.call("start_new_game")
		28:
			_check(_get_state() == &"RUNNING", "restart a partir do ending volta a RUNNING")
			_check(
				current_scene != null
				and current_scene.scene_file_path == "res://scenes/main/game.tscn",
				"restart recarrega game.tscn"
			)
			_check(int(_item_manager.call("get_collected_item_count")) == 0, "restart zera itens")
			_check(int(_item_manager.call("get_unlocked_lore_count")) == 0, "restart zera lore")
			_check_hud()
			_test_prompt()
		30:
			_check_prompt_visible()
			_event_bus.emit_signal("interaction_focus_changed", null)
			_event_bus.emit_signal("status_requested")
		32:
			_check_status_visible()
			_event_bus.emit_signal("status_requested")
			_game_manager.call("trigger_game_over", &"smoke")
		34:
			_check(_get_state() == &"GAME_OVER", "trigger_game_over entra em GAME_OVER")
			_check_game_over_visible()
			_game_manager.call("go_to_menu")
		38:
			_check(_get_state() == &"MENU", "go_to_menu volta a MENU")
			_check(
				current_scene != null
				and current_scene.scene_file_path == "res://scenes/ui/main_menu.tscn",
				"main_menu.tscn carregada"
			)
			quit(0)

	return false


## Abre e fecha o painel de opções dentro de uma tela (menu ou pausa).
func _check_options_menu(screen: Node, label: String) -> void:
	var options: Node = screen.get_node_or_null("OptionsMenu") if screen != null else null
	_check(options != null, "painel de opções existe na %s" % label)

	if options == null:
		return

	options.call("open")
	_check(bool(options.get("visible")), "opções abrem na %s" % label)
	options.call("close")
	_check(not bool(options.get("visible")), "opções fecham na %s" % label)


## Verifica que o HUD está visível em RUNNING e que a dica usa os botões
## corretos do gamepad (B para status e Start para pausa).
func _check_hud() -> void:
	var hud: Node = current_scene.get_node_or_null("UILayer/HUD")
	_check(hud != null and bool(hud.get("visible")), "HUD visível em RUNNING")

	if hud == null:
		return

	var hint: Node = hud.get_node_or_null("ControlsHint")
	var hint_text: String = _visible_text(hint)
	_check(
		hint_text.contains("B") and hint_text.contains("Start") and not hint_text.contains("L3"),
		"dica de controles mostra B e Start no gamepad"
	)


## Cria um alvo falso e publica o foco para o HUD montar o prompt. O nó é
## liberado logo após o sinal, pois o HUD já copiou o texto para o label.
func _test_prompt() -> void:
	var target := FakeTarget.new()
	_event_bus.emit_signal("interaction_focus_changed", target)
	target.free()


## Verifica o texto e a visibilidade do prompt contextual.
func _check_prompt_visible() -> void:
	var hud: Node = current_scene.get_node_or_null("UILayer/HUD")
	_check(hud != null, "HUD existe para o prompt")
	var prompt: Node = hud.get_node_or_null("InteractionPrompt")
	_check(prompt != null and bool(prompt.get("visible")), "prompt de interação visível")
	var prompt_text: String = String(prompt.get("text")) if prompt != null else ""
	_check(prompt_text.contains("Pegar"), "prompt contém o verbo do item")
	_check(
		prompt_text.contains("E / X") and not prompt_text.contains("L3"),
		"prompt mostra o botão X do gamepad"
	)


## Verifica o painel de status aberto por status_requested.
func _check_status_visible() -> void:
	var hud: Node = current_scene.get_node_or_null("UILayer/HUD")
	_check(hud != null, "HUD existe para o status")
	var status: Node = hud.get_node_or_null("StatusPanel")
	_check(status != null and bool(status.get("visible")), "painel de status visível")

	var hint: Node = hud.get_node_or_null("StatusPanel/Margin/VBox/Hint")
	var hint_text: String = _visible_text(hint)
	_check(hint_text.contains("B"), "painel de status mostra o botão B do gamepad")


## Verifica a tela de game over após player_died.
func _check_game_over_visible() -> void:
	var screen: Node = current_scene.get_node_or_null("UILayer/GameOverScreen")
	_check(
		screen != null and bool(screen.get("visible")),
		"GameOverScreen visível"
	)


## Registra um item com dois lore; o segundo exige o primeiro e libera um ending.
func _setup_lore() -> void:
	var lore_a := LoreEntry.new()
	lore_a.id = &"smoke_a"
	lore_a.title = "A"
	lore_a.body = "A"

	var lore_b := LoreEntry.new()
	lore_b.id = &"smoke_b"
	lore_b.title = "B"
	lore_b.body = "B"
	lore_b.required_lore_ids.append(&"smoke_a")
	lore_b.ending_id = &"smoke_ending"

	var item := ItemDefinition.new()
	item.id = &"smoke_item"
	item.display_name = "Item de teste"
	item.lore_entries.append(lore_a)
	item.lore_entries.append(lore_b)

	_item_manager.call("register_item", item)
	_item_manager.call("collect", &"smoke_item")


## Resolve o texto exibido de um nó de cena (que mantém a chave crua em text).
func _visible_text(node: Node) -> String:
	if node == null:
		return ""

	return node.atr(String(node.get("text")))


## Lê o estado global via chamada dinâmica para não depender do identificador
## autoload em tempo de compilação.
func _get_state() -> StringName:
	return StringName(_game_manager.call("get_state"))


## Lê o motivo da pausa via chamada dinâmica.
func _get_pause_reason() -> StringName:
	return StringName(_game_manager.call("get_pause_reason"))


## Retorna true quando todos os eventos de "interact" também estão em
## "ui_accept", permitindo confirmar menus com E e com o botão do gamepad.
func _interact_mirrors_ui_accept() -> bool:
	for event in InputMap.action_get_events(&"interact"):
		if not InputMap.action_has_event(&"ui_accept", event):
			return false

	return true


## Simula E fisicamente para validar que o controle focado recebe ui_accept.
func _press_interact() -> void:
	var press := InputEventKey.new()
	press.physical_keycode = KEY_E
	press.pressed = true
	Input.parse_input_event(press)

	var release := InputEventKey.new()
	release.physical_keycode = KEY_E
	release.pressed = false
	Input.parse_input_event(release)

	Input.flush_buffered_events()


## Simula o botão de interação do gamepad (X/Square) para validar ui_accept.
func _press_interact_gamepad() -> void:
	var press := InputEventJoypadButton.new()
	press.button_index = JOY_BUTTON_X
	press.pressed = true
	press.device = -1
	Input.parse_input_event(press)

	var release := InputEventJoypadButton.new()
	release.button_index = JOY_BUTTON_X
	release.pressed = false
	release.device = -1
	Input.parse_input_event(release)

	Input.flush_buffered_events()


## Encerra com falha e mensagem clara quando uma verificação não passa.
func _check(condition: bool, message: String) -> void:
	if condition:
		print("OK: ", message)
		return

	push_error("FAIL: " + message)
	quit(1)
