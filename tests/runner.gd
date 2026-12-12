extends SceneTree
## Runner de testes headless do template (S1-06).
##
## Executar com:
##   godot --headless --path . --script res://tests/runner.gd
##
## Cobre casos unitários (ItemManager e LevelManager) e integração (boot do
## menu, novo jogo, lore em fila, ending pendente, pausa/resume, game over,
## setores, e triggers de morte/ending). Sai com código 0 quando tudo passa e 1
## se qualquer verificação falhar.
##
## Autoloads são acessados via root.get_node() porque --script compila o teste
## antes de os singletons globais existirem. Nomes de classe (ItemDefinition,
## LoreEntry, SectorData e LevelManager) vêm do cache global do projeto.

const GAME_SCENE := "res://scenes/main/game.tscn"
const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const SECTOR_01_DATA := "res://resources/levels/sector_01_data.tres"
const ITEM_A := "res://resources/items/item_a.tres"
const ITEM_B := "res://resources/items/item_b.tres"


var _game_manager: Node
var _event_bus: Node
var _item_manager: Node

var _passed: int = 0
var _failed: int = 0
var _case: String = ""

var _item_collected_count: int = 0
var _lore_unlocked_count: int = 0
var _ending_id: StringName = &""


func _initialize() -> void:
	_game_manager = root.get_node_or_null("GameManager")
	_event_bus = root.get_node_or_null("EventBus")
	_item_manager = root.get_node_or_null("ItemManager")

	_check(_game_manager != null, "GameManager disponível")
	_check(_event_bus != null, "EventBus disponível")
	_check(_item_manager != null, "ItemManager disponível")

	if _game_manager == null or _event_bus == null or _item_manager == null:
		_finish()
		return

	_event_bus.connect("item_collected", _on_item_collected)
	_event_bus.connect("lore_unlocked", _on_lore_unlocked)
	_event_bus.connect("ending_requested", _on_ending_requested)
	_run()


## Executa os casos na ordem em que dependem de estado de cena.
func _run() -> void:
	await process_frame

	_case = "unit/conhecimento de recursos"
	_test_resource_contracts()

	_case = "unit/ItemManager"
	_test_item_manager_unit()

	_case = "unit/LevelManager"
	_test_level_manager_unit()

	_case = "integration/menu"
	await _test_main_menu_boot()

	_case = "integration/conteúdo"
	await _test_content_flow()

	_case = "integration/pausa e game over"
	await _test_pause_and_game_over()

	_case = "integration/setores e triggers"
	await _test_sector_and_triggers()

	_finish()


## Unitário: garante que os recursos não voltaram a expor campos reservados sem
## consumidor (S1-14). A lista de propriedades é a fonte da verdade para saves e
## para o inspetor; manter o contrato enxuto evita dados mortos em jogos
## derivados.
func _test_resource_contracts() -> void:
	var character := CharacterDefinition.new()
	character.character_id = &"teste"
	_check(character.is_valid(), "CharacterDefinition mínimo é válido")

	var character_props := _property_names(character)
	_check(not character_props.has("stats"), "CharacterDefinition sem stats órfão")
	_check(not character_props.has("stamina"), "CharacterDefinition sem stamina órfão")
	_check(
		not character_props.has("input_profile"),
		"CharacterDefinition sem input_profile órfão"
	)
	_check(
		not character_props.has("camera_mode"),
		"CharacterDefinition sem camera_mode órfão"
	)
	_check(character_props.has("movement"), "CharacterDefinition mantém movement")

	var item := ItemDefinition.new()
	item.id = &"item_teste"
	_check(item.is_valid(), "ItemDefinition mínimo é válido")
	_check(
		not _property_names(item).has("effects"),
		"ItemDefinition sem effects órfão"
	)


## Nomes de propriedades exportadas/script de um objeto, sem as internas do Node.
func _property_names(object: Object) -> PackedStringArray:
	var names := PackedStringArray()

	for property in object.get_property_list():
		var name: String = property["name"]

		if name.begins_with("_") or name.contains("/"):
			continue

		names.append(name)

	return names


## Unitário: registro, coleta idempotente, desbloqueio de lore, conclusão e
## prontidão de ending usando os recursos reais de demonstração.
func _test_item_manager_unit() -> void:
	_item_manager.call("reset_session")
	_item_collected_count = 0
	_lore_unlocked_count = 0

	var item_a := load(ITEM_A) as ItemDefinition
	var item_b := load(ITEM_B) as ItemDefinition
	_check(item_a != null, "item_a carrega")
	_check(item_b != null, "item_b carrega")

	if item_a == null or item_b == null:
		return

	_item_manager.call("register_item", item_a)
	_item_manager.call("register_item", item_b)

	_check(int(_item_manager.call("get_registered_item_count")) == 2, "2 itens registrados")
	_check(int(_item_manager.call("get_registered_lore_count")) == 2, "2 lore registrados")
	_check(_item_manager.call("get_item", &"item_a") != null, "lookup de item_a")
	_check(_item_manager.call("get_lore_entry", &"lore_a") != null, "lookup de lore_a")
	_check(_item_manager.call("get_item", &"ausente") == null, "lookup ausente retorna null")

	_check(
		not bool(_item_manager.call("is_lore_complete", &"lore_b")),
		"lore_b não completa antes do lore_a"
	)

	_check(bool(_item_manager.call("collect", &"item_a")), "primeira coleta de A retorna true")
	_check(int(_item_manager.call("get_collected_item_count")) == 1, "A conta 1 item coletado")
	_check(_item_collected_count == 1, "A emite item_collected uma vez")
	_check(bool(_item_manager.call("has_lore", &"lore_a")), "A desbloqueia lore_a")
	_check(_lore_unlocked_count == 1, "A emite lore_unlocked uma vez")

	_check(not bool(_item_manager.call("collect", &"item_a")), "segunda coleta de A retorna false")
	_check(int(_item_manager.call("get_collected_item_count")) == 1, "coleta de A é idempotente")
	_check(_item_collected_count == 1, "A não reemite item_collected")
	_check(_lore_unlocked_count == 1, "A não reemite lore_unlocked")

	_check(bool(_item_manager.call("collect", &"item_b")), "coleta de B retorna true")
	_check(bool(_item_manager.call("has_lore", &"lore_b")), "B desbloqueia lore_b")
	_check(int(_item_manager.call("get_collected_item_count")) == 2, "A+B contam 2 itens")
	_check(_lore_unlocked_count == 2, "A+B emitem 2 lore_unlocked")
	_check(
		bool(_item_manager.call("is_lore_complete", &"lore_b")),
		"lore_b completa com lore_a desbloqueado"
	)

	var ready_endings: Array = _item_manager.call("get_ready_ending_ids")
	_check(ready_endings.has(&"ending_truth"), "lore completo libera ending_truth")
	_check(ready_endings.size() == 1, "ending_truth não é duplicado")

	_check(
		not bool(_item_manager.call("unlock_lore", &"lore_a")),
		"desbloqueio repetido de lore retorna false"
	)
	_check(_lore_unlocked_count == 2, "desbloqueio repetido não reemite sinal")

	_item_manager.call("reset_session")
	_check(int(_item_manager.call("get_collected_item_count")) == 0, "reset zera coletados")
	_check(int(_item_manager.call("get_unlocked_lore_count")) == 0, "reset zera lore")
	_check(
		int(_item_manager.call("get_registered_item_count")) == 2,
		"reset mantém os registros de itens"
	)
	_check(
		int(_item_manager.call("get_registered_lore_count")) == 2,
		"reset mantém os registros de lore"
	)


## Unitário: validação e duplicata de setor sem emitir erro esperado no log.
##
## O script do LevelManager é carregado em runtime (e não pelo identificador de
## classe) porque ele referencia o autoload GameManager e não compila antes dos
## singletons em modo --script.
func _test_level_manager_unit() -> void:
	var level_manager_script := load("res://scripts/main/level_manager.gd") as GDScript
	var valid := load(SECTOR_01_DATA) as SectorData
	var invalid := SectorData.new()

	_check(level_manager_script != null, "script do LevelManager carrega")

	if level_manager_script == null or valid == null:
		return

	var manager: Node = level_manager_script.new()
	_check(manager != null, "LevelManager instancia sem cena")

	if manager == null:
		return

	_check(
		not bool(manager.call("try_register_sector", null)),
		"setor nulo é recusado"
	)
	_check(
		not bool(manager.call("try_register_sector", invalid)),
		"setor sem id/cena é recusado"
	)
	_check(
		bool(manager.call("try_register_sector", valid)),
		"setor válido é registrado"
	)
	_check(
		not bool(manager.call("try_register_sector", valid)),
		"setor duplicado é recusado sem sobrescrever"
	)
	manager.free()


## Integração: boot no menu, espelhamento de interact em ui_accept e entrada no
## jogo por injeção física da tecla E.
func _test_main_menu_boot() -> void:
	_ending_id = &""
	change_scene_to_file(MENU_SCENE)
	await _wait_frames(3)

	_check(_get_state() == &"MENU", "boot cai em MENU")
	_check(_current_scene_path() == MENU_SCENE, "main_menu.tscn é a cena atual")
	_check(_interact_mirrors_ui_accept(), "interact espelha ui_accept")

	_press_interact_key()
	await _wait_frames(4)

	_check(_get_state() == &"RUNNING", "E inicia novo jogo em RUNNING")
	_check(_current_scene_path() == GAME_SCENE, "game.tscn carregada")


## Integração: carregamento do setor, fila de lore, ending automático e restart.
func _test_content_flow() -> void:
	_check(await _wait_for_sector(&"sector_01"), "game.tscn carrega sector_01")
	_check(_current_scene_path() == GAME_SCENE, "composition root é game.tscn")
	_check(_get_state() == &"RUNNING", "gameplay inicia em RUNNING")
	_check(int(_item_manager.call("get_registered_item_count")) == 2, "setor registra 2 itens")
	_check(int(_item_manager.call("get_registered_lore_count")) == 2, "setor registra 2 lore")
	_check(_hud_visible(), "HUD visível em RUNNING")
	_check(_get_player() != null, "Player existe no composition root")

	# Fila de lore: dois unlocks no mesmo frame mantêm o leitor aberto uma vez.
	_setup_lore_queue()
	await _wait_frames(2)

	_check(_get_state() == &"PAUSED", "fila de lore pausa o jogo")
	_check(_get_pause_reason() == &"lore", "pausa da fila tem motivo lore")
	_check(_lore_reader_visible(), "primeiro lore da fila abre o leitor")
	_check(_close_lore_reader(), "fecha o primeiro lore da fila")
	await _wait_frames(2)
	_check(_lore_reader_visible(), "segundo lore da fila permanece aberto")
	_check(_close_lore_reader(), "fecha o segundo lore da fila")
	await _wait_frames(2)
	_check(_get_state() == &"RUNNING", "fila de lore retoma RUNNING uma vez")

	var pickup_a := _find_pickup(&"item_a")
	_check(pickup_a != null, "pickup de item_a existe")
	if pickup_a == null:
		return

	pickup_a.call("interact", _get_player())
	await _wait_frames(2)
	_check(bool(_item_manager.call("has_lore", &"lore_a")), "coletar A desbloqueia lore_a")
	_check(_get_state() == &"PAUSED", "lore A pausa o jogo")
	_check(_close_lore_reader(), "fecha o leitor de lore A")
	await _wait_frames(2)
	_check(_get_state() == &"RUNNING", "fechar lore A retoma RUNNING")

	var pickup_b := _find_pickup(&"item_b")
	_check(pickup_b != null, "pickup de item_b existe")
	if pickup_b == null:
		return

	pickup_b.call("interact", _get_player())
	await _wait_frames(2)
	_check(bool(_item_manager.call("has_lore", &"lore_b")), "coletar B desbloqueia lore_b")
	_check(_get_state() == &"PAUSED", "lore B pausa o jogo")
	_check(_close_lore_reader(), "fecha o leitor de lore B")
	await _wait_frames(2)

	_check(_get_state() == &"RUNNING", "momento assinatura segura o ending")
	await create_timer(2.6).timeout
	_check(_get_state() == &"ENDING", "A+B dispara o ending após a reação")
	_check(_ending_id == &"ending_truth", "ending automático é ending_truth")
	_check(_ending_screen_visible(), "EndingScreen visível")

	_game_manager.call("start_new_game")
	_check(await _wait_for_sector(&"sector_01"), "restart pós-ending recarrega sector_01")
	_check(_get_state() == &"RUNNING", "restart pós-ending volta a RUNNING")
	_check(
		int(_item_manager.call("get_collected_item_count")) == 0,
		"restart zera itens coletados"
	)
	_check(
		int(_item_manager.call("get_unlocked_lore_count")) == 0,
		"restart zera lore desbloqueado"
	)


## Integração: pausa pelo EventBus, resume por gamepad, game over e volta ao menu.
func _test_pause_and_game_over() -> void:
	_check(_get_state() == &"RUNNING", "pré-condição de pausa é RUNNING")

	_event_bus.emit_signal("pause_requested")
	await _wait_frames(2)
	_check(_get_state() == &"PAUSED", "pause_requested entra em PAUSED")
	_check(_get_pause_reason() == &"menu", "pausa de menu tem motivo menu")
	_check(_pause_menu_visible(), "PauseMenu visível na pausa")

	_press_interact_gamepad()
	await _wait_frames(2)
	_check(_get_state() == &"RUNNING", "interact do gamepad retoma a pausa")

	_game_manager.call("trigger_game_over", &"runner")
	await _wait_frames(2)
	_check(_get_state() == &"GAME_OVER", "trigger_game_over entra em GAME_OVER")
	_check(_game_over_screen_visible(), "GameOverScreen visível")

	_game_manager.call("go_to_menu")
	await _wait_frames(4)
	_check(_get_state() == &"MENU", "go_to_menu volta a MENU")
	_check(_current_scene_path() == MENU_SCENE, "go_to_menu carrega main_menu.tscn")


## Integração: troca de setor, posicionamento no spawn e triggers de morte/ending.
func _test_sector_and_triggers() -> void:
	_game_manager.call("start_new_game")
	_check(await _wait_for_sector(&"sector_01"), "novo jogo recarrega sector_01")

	var gate := _find_script_node("sector_gate.gd")
	_check(gate != null, "sector_01 tem SectorGate")
	if gate == null:
		return

	gate.call("interact", _get_player())
	_check(await _wait_for_sector(&"sector_02"), "SectorGate carrega sector_02")
	_check(_get_state() == &"RUNNING", "troca de setor mantém RUNNING")
	_check(
		_get_player() != null
		and _get_player().global_position.distance_to(Vector3(0, 0.1, 6)) < 1.0,
		"Player reposicionado no spawn de sector_02"
	)

	var ending_trigger := _find_script_node("ending_trigger.gd") as Area3D
	_check(ending_trigger != null, "sector_02 tem EndingTrigger")
	if ending_trigger == null:
		return

	_check(_trigger_wiring_ok(ending_trigger), "EndingTrigger detecta a camada do Player")
	_ending_id = &""
	var player := _get_player()

	if player == null:
		_check(false, "Player disponível para o EndingTrigger")
		return

	player.global_position = Vector3(0, 0.1, 6)
	await physics_frame

	for _i in 60:
		player.global_position.z -= 0.25
		await physics_frame

		if _get_state() == &"ENDING":
			break

	_check(_get_state() == &"ENDING", "EndingTrigger dispara o ending ao entrar")
	_check(_ending_id == &"ending_escape", "EndingTrigger emite ending_escape")
	_check(_ending_screen_visible(), "EndingScreen visível após o trigger")

	_game_manager.call("start_new_game")
	_check(await _wait_for_sector(&"sector_01"), "restart pós-trigger recarrega sector_01")

	var death_trigger := _find_script_node("death_trigger.gd") as Area3D
	_check(death_trigger != null, "DeathTrigger disponível após restart")
	if death_trigger == null:
		return

	_check(_trigger_wiring_ok(death_trigger), "DeathTrigger detecta a camada do Player")
	player = _get_player()

	if player == null:
		_check(false, "Player disponível para o DeathTrigger")
		return

	player.global_position = Vector3(8, 0.1, -5.5)
	await physics_frame

	for _i in 20:
		player.global_position.z -= 0.15
		await physics_frame

		if _get_state() == &"GAME_OVER":
			break

	_check(_get_state() == &"GAME_OVER", "DeathTrigger dispara game over ao entrar")
	_check(_game_over_screen_visible(), "GameOverScreen visível após o trigger")

	_game_manager.call("go_to_menu")
	await _wait_frames(4)
	_check(_get_state() == &"MENU", "runner encerra no MENU")


## Desbloqueia dois lore no mesmo frame para exercitar a fila do LoreReader.
func _setup_lore_queue() -> void:
	var lore_a := LoreEntry.new()
	lore_a.id = &"runner_queue_a"
	lore_a.title = "Fila A"
	lore_a.body = "A"

	var lore_b := LoreEntry.new()
	lore_b.id = &"runner_queue_b"
	lore_b.title = "Fila B"
	lore_b.body = "B"
	lore_b.required_lore_ids.append(&"runner_queue_a")

	# Desbloqueia lore diretamente: a fila do leitor não depende de um item
	# extra, que contaminaria a contagem usada pelo momento assinatura.
	_item_manager.call("register_lore", lore_a)
	_item_manager.call("register_lore", lore_b)
	_item_manager.call("unlock_lore", &"runner_queue_a")
	_item_manager.call("unlock_lore", &"runner_queue_b")


## Aguarda o LevelManager concluir a carga do setor esperado.
func _wait_for_sector(sector_id: StringName, max_frames: int = 600) -> bool:
	for _i in max_frames:
		await process_frame

		var level_manager := get_first_node_in_group(&"level_manager")

		if level_manager == null:
			continue

		if bool(level_manager.call("is_loading")):
			continue

		if StringName(level_manager.call("get_current_sector_id")) == sector_id:
			return true

	return false


## Aguarda N frames de processo.
func _wait_frames(count: int) -> void:
	for _i in count:
		await process_frame


## Retorna o estado global atual.
func _get_state() -> StringName:
	return StringName(_game_manager.call("get_state"))


## Retorna o motivo da pausa atual.
func _get_pause_reason() -> StringName:
	return StringName(_game_manager.call("get_pause_reason"))


## Retorna o caminho da cena atual, ou vazio quando não há cena.
func _current_scene_path() -> String:
	return current_scene.scene_file_path if current_scene != null else ""


## Retorna o Player da cena atual.
func _get_player() -> Node3D:
	return current_scene.get_node_or_null("Player") as Node3D if current_scene != null else null


## Retorna true quando o HUD está visível.
func _hud_visible() -> bool:
	var hud := current_scene.get_node_or_null("UILayer/HUD") if current_scene != null else null

	return hud != null and bool(hud.get("visible"))


## Retorna true quando o leitor de lore está visível.
func _lore_reader_visible() -> bool:
	return _ui_visible("UILayer/LoreReader")


## Retorna true quando o menu de pausa está visível.
func _pause_menu_visible() -> bool:
	return _ui_visible("UILayer/PauseMenu")


## Retorna true quando a tela de game over está visível.
func _game_over_screen_visible() -> bool:
	return _ui_visible("UILayer/GameOverScreen")


## Retorna true quando a tela de ending está visível.
func _ending_screen_visible() -> bool:
	return _ui_visible("UILayer/EndingScreen")


## Helper para visibilidade de um Control no UILayer.
func _ui_visible(path: String) -> bool:
	if current_scene == null:
		return false

	var control := current_scene.get_node_or_null(path) as Control

	return control != null and control.visible


## Fecha o leitor de lore se estiver visível.
func _close_lore_reader() -> bool:
	if current_scene == null:
		return false

	var reader := current_scene.get_node_or_null("UILayer/LoreReader") as Control

	if reader == null or not reader.visible:
		return false

	reader.call("close")
	return true


## Retorna o PickupItem com o item_id informado, ou null.
func _find_pickup(item_id: StringName) -> Node:
	for node in _collect_script_nodes("pickup_item.gd"):
		if StringName(node.get("item_id")) == item_id:
			return node

	return null


## Retorna o primeiro nó do setor atual cujo script termina com o sufixo.
func _find_script_node(script_suffix: String) -> Node:
	var nodes := _collect_script_nodes(script_suffix)

	return nodes[0] if not nodes.is_empty() else null


## Coleta nós sob LevelContainer cujo script casa com o sufixo.
func _collect_script_nodes(script_suffix: String) -> Array[Node]:
	var result: Array[Node] = []

	if current_scene == null:
		return result

	var container := current_scene.get_node_or_null("LevelContainer")

	if container != null:
		_collect_recursive(container, script_suffix, result)

	return result


## Percorre a árvore acumulando nós com o script desejado.
func _collect_recursive(node: Node, script_suffix: String, result: Array[Node]) -> void:
	for child in node.get_children():
		var script := child.get_script() as Script

		if script != null and script.resource_path.ends_with(script_suffix):
			result.append(child)

		_collect_recursive(child, script_suffix, result)


## Confere máscara e conexão de body_entered de um trigger.
func _trigger_wiring_ok(trigger: Area3D) -> bool:
	var player := _get_player()

	if player == null:
		return false

	return (
		trigger.collision_mask == player.collision_layer
		and trigger.body_entered.get_connections().size() > 0
	)


## Retorna true quando todo evento de interact também existe em ui_accept.
func _interact_mirrors_ui_accept() -> bool:
	for event in InputMap.action_get_events(&"interact"):
		if not InputMap.action_has_event(&"ui_accept", event):
			return false

	return true


## Simula E fisicamente, o caminho real do jogador para confirmar menus.
func _press_interact_key() -> void:
	var press := InputEventKey.new()
	press.physical_keycode = KEY_E
	press.pressed = true
	Input.parse_input_event(press)

	var release := InputEventKey.new()
	release.physical_keycode = KEY_E
	release.pressed = false
	Input.parse_input_event(release)

	Input.flush_buffered_events()


## Simula o botão X/Square do gamepad para validar ui_accept.
func _press_interact_gamepad() -> void:
	var press := InputEventJoypadButton.new()
	press.button_index = JOY_BUTTON_X
	press.pressed = true
	press.device = 0
	Input.parse_input_event(press)

	var release := InputEventJoypadButton.new()
	release.button_index = JOY_BUTTON_X
	release.pressed = false
	release.device = 0
	Input.parse_input_event(release)

	Input.flush_buffered_events()


## Contadores usados pelo caso unitário do ItemManager.
func _on_item_collected(_item_id: StringName) -> void:
	_item_collected_count += 1


func _on_lore_unlocked(_lore_id: StringName) -> void:
	_lore_unlocked_count += 1


func _on_ending_requested(ending_id: StringName) -> void:
	_ending_id = ending_id


## Registra uma verificação; falhas usam push_error e derrubam o exit code.
func _check(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("PASS: ", message)
		return

	_failed += 1
	push_error("FAIL [%s]: %s" % [_case, message])


## Imprime o resumo e encerra com o código adequado.
func _finish() -> void:
	print("")
	print("Resumo do runner: %d passaram, %d falharam." % [_passed, _failed])

	if _failed > 0:
		quit(1)
		return

	print("Runner: OK")
	quit(0)
