extends SceneTree
## Smoke test do conteúdo de demonstração (S1-04).
##
## Executar com:
##   godot --headless --path . --script res://tests/content_smoke.gd
##
## Cobre: carregamento do setor 01, registro de 2 itens/2 lore, coleta de A e B,
## ending automático por lore completo, restart, SectorGate trocando de setor e
## reposicionando o player, EndingTrigger e DeathTrigger. Sai com código 0 em
## sucesso e 1 se qualquer verificação falhar.
##
## Autoloads são acessados via root.get_node() e nós de conteúdo por caminho de
## script, porque --script compila o teste antes dos singletons globais.

var _game_manager: Node
var _event_bus: Node
var _item_manager: Node

var _ending_id: StringName = &""
var _failed: bool = false
## Espiões dos sinais de acessibilidade do momento assinatura.
var _caption_keys: Array[StringName] = []
var _haptic_count: int = 0


func _initialize() -> void:
	_game_manager = root.get_node_or_null("GameManager")
	_event_bus = root.get_node_or_null("EventBus")
	_item_manager = root.get_node_or_null("ItemManager")

	_check(_game_manager != null, "GameManager disponível")
	_check(_event_bus != null, "EventBus disponível")
	_check(_item_manager != null, "ItemManager disponível")

	_event_bus.connect("ending_requested", _on_ending_requested)
	_event_bus.connect("caption_requested", _on_caption_requested)
	_event_bus.connect("haptic_requested", _on_haptic_requested)
	_run()


## Fluxo principal do teste. Corrotina: cada await devolve o controle ao loop.
func _run() -> void:
	change_scene_to_file("res://scenes/main/game.tscn")
	await process_frame
	await process_frame

	_check(await _wait_for_sector(&"sector_01"), "sector_01 carregado")
	_check(_get_state() == &"RUNNING", "boot do jogo entra em RUNNING")
	_check(int(_item_manager.call("get_registered_item_count")) == 2, "2 itens registrados")
	_check(int(_item_manager.call("get_registered_lore_count")) == 2, "2 lore registrados")
	_check(_count_script_nodes("pickup_item.gd") == 2, "setor 01 tem 2 pickups")
	_check(_has_pickup(&"item_a"), "pickup de item_a existe")
	_check(_has_pickup(&"item_b"), "pickup de item_b existe")
	_check(_find_script_node("sector_gate.gd") != null, "sector 01 tem SectorGate")
	_check(_find_script_node("death_trigger.gd") != null, "sector 01 tem DeathTrigger")
	var signature := _find_script_node("signature_moment.gd")
	_check(signature != null, "sector 01 tem SignatureMoment")

	var door_panel := current_scene.get_node_or_null(
		"LevelContainer/Sector01/DoorPanel"
	) as Node3D
	var light_cold := current_scene.get_node_or_null(
		"LevelContainer/Sector01/LightCold"
	) as Light3D
	_check(door_panel != null, "painel da passagem disponível")
	_check(light_cold != null, "luz do corredor disponível")
	var door_start := door_panel.position if door_panel != null else Vector3.ZERO

	var pickup_a := _find_pickup(&"item_a")
	_check(pickup_a != null, "pickup de item_a acessível")
	pickup_a.call("interact", _get_player())
	await process_frame
	await process_frame

	_check(bool(_item_manager.call("has_lore", &"lore_a")), "coletar A desbloqueia lore_a")
	_check(
		(_item_manager.call("get_ready_ending_ids") as Array).is_empty(),
		"lore_a sozinho não libera ending"
	)
	_check(_get_state() == &"PAUSED", "lore A pausa o jogo")
	_check(_get_pause_reason() == &"lore", "pausa do lore tem motivo lore")
	_check(_close_lore_reader(), "leitor de lore fechou lore A")
	await process_frame
	await process_frame
	_check(_get_state() == &"RUNNING", "fechar lore A retoma RUNNING")

	var pickup_b := _find_pickup(&"item_b")
	_check(pickup_b != null, "pickup de item_b acessível")
	pickup_b.call("interact", _get_player())
	await process_frame
	await process_frame

	_check(bool(_item_manager.call("has_lore", &"lore_b")), "coletar B desbloqueia lore_b")
	_check(_get_state() == &"PAUSED", "lore B pausa o jogo")

	# Fechar o leitor de lore não pode tocar ui_resume no t=0 do beat.
	var ui_player := root.get_node_or_null("SoundManager/UIPlayer") as AudioStreamPlayer

	if ui_player != null:
		ui_player.stop()
		ui_player.stream = null

	_check(_close_lore_reader(), "leitor de lore fechou lore B")
	await process_frame
	await process_frame

	_check(_get_state() == &"RUNNING", "momento assinatura segura o ending")
	_check(
		ui_player == null or ui_player.stream == null,
		"fechar lore não toca ui_resume"
	)

	await create_timer(1.6).timeout
	_check(_get_state() == &"RUNNING", "reação roda antes do ending")
	_check(
		door_panel != null and door_panel.position.distance_to(door_start) > 0.5,
		"painel da passagem abriu"
	)
	_check(light_cold != null and light_cold.light_energy <= 0.05, "luz do corredor falhou")

	var pressure: AudioStreamPlayer = null
	var second_beat: AudioStreamPlayer3D = null
	var second_pulse: AudioStreamPlayer = null

	if signature != null:
		pressure = signature.get_node_or_null("SignaturePressure") as AudioStreamPlayer
		second_beat = signature.get_node_or_null(
			"SignatureSecondBeat"
		) as AudioStreamPlayer3D
		second_pulse = signature.get_node_or_null(
			"SignatureSecondPulse"
		) as AudioStreamPlayer

	var music_player := root.get_node_or_null("SoundManager/MusicPlayer") as AudioStreamPlayer
	_check(pressure != null and pressure.stream != null, "camada de pressão carregada")
	_check(signature != null and bool(signature.get("_pressure_fired")), "pressão disparou no beat")
	_check(
		second_beat != null and second_beat.stream != null,
		"segunda batida posicional carregada"
	)
	_check(
		second_pulse != null and second_pulse.stream != null,
		"pulso não posicional carregado"
	)
	_check(
		music_player != null and music_player.volume_db <= -8.0,
		"música ducked durante o beat"
	)

	var distant := current_scene.get_node_or_null(
		"LevelContainer/Sector01/SignatureDistant"
	) as AudioStreamPlayer3D
	var light_failure: AudioStreamPlayer = null

	if signature != null:
		light_failure = signature.get_node_or_null(
			"SignatureLightFailure"
		) as AudioStreamPlayer

	_check(
		distant != null
		and distant.stream != null
		and distant.stream.resource_path.ends_with("sfx_signature_distant_door_01.wav"),
		"L2 usa a porta distante própria"
	)
	_check(
		light_failure != null and light_failure.stream != null,
		"L3 falha elétrica carregada"
	)
	_check(
		signature != null and bool(signature.get("_light_failure_fired")),
		"falha elétrica disparou"
	)
	_check(
		_caption_keys.has(&"CAPTION_SIGNATURE_OPEN"),
		"legenda de abertura emitida"
	)

	await create_timer(1.9).timeout
	_check(_get_state() == &"ENDING", "A+B dispara o ending após a reação")
	_check(_ending_id == &"ending_truth", "ending automático é ending_truth")
	_check(_ending_screen_visible(), "EndingScreen visível")
	_check(
		signature != null and bool(signature.get("_second_beat_fired")),
		"segunda batida disparou"
	)
	_check(
		_caption_keys.has(&"CAPTION_SIGNATURE_SECOND_BEAT"),
		"legenda da segunda batida emitida"
	)
	_check(_haptic_count >= 2, "duas batidas pedem vibração")
	_check(
		music_player == null or is_equal_approx(music_player.volume_db, 0.0),
		"música volta após a janela do beat"
	)

	_game_manager.call("start_new_game")
	_check(await _wait_for_sector(&"sector_01"), "restart recarrega sector_01")
	_check(_get_state() == &"RUNNING", "restart volta a RUNNING")
	_check(
		int(_item_manager.call("get_collected_item_count")) == 0,
		"restart zera itens coletados"
	)
	_check(
		int(_item_manager.call("get_unlocked_lore_count")) == 0,
		"restart zera lore desbloqueado"
	)

	var gate: Node = _find_script_node("sector_gate.gd")
	_check(gate != null, "gate disponível após restart")
	gate.call("interact", _get_player())
	_check(await _wait_for_sector(&"sector_02"), "SectorGate carrega sector_02")
	_check(_get_state() == &"RUNNING", "troca de setor mantém RUNNING")
	_check(
		_get_player().global_position.distance_to(Vector3(0, 0.1, 6)) < 1.0,
		"player reposicionado no spawn de sector_02"
	)

	var ending_trigger := _find_script_node("ending_trigger.gd") as Area3D
	_check(ending_trigger != null, "sector 02 tem EndingTrigger")
	_check(_trigger_wiring_ok(ending_trigger), "EndingTrigger detecta a camada do player")
	_ending_id = &""
	var ending_player := _get_player()
	ending_player.global_position = Vector3(0, 0.1, 6)
	await physics_frame

	for _i in 60:
		ending_player.global_position.z -= 0.25
		await physics_frame

		if _get_state() == &"ENDING":
			break

	_check(_get_state() == &"ENDING", "EndingTrigger dispara o ending ao entrar")
	_check(_ending_id == &"ending_escape", "EndingTrigger emite ending_escape")

	_game_manager.call("start_new_game")
	_check(await _wait_for_sector(&"sector_01"), "restart pós-EndingTrigger carrega sector_01")

	var death_trigger := _find_script_node("death_trigger.gd") as Area3D
	_check(death_trigger != null, "DeathTrigger disponível após restart")
	_check(_trigger_wiring_ok(death_trigger), "DeathTrigger detecta a camada do player")
	var player := _get_player()
	player.global_position = Vector3(8, 0.1, -5.5)
	await physics_frame

	for _i in 20:
		player.global_position.z -= 0.15
		await physics_frame

		if _get_state() == &"GAME_OVER":
			break

	_check(_get_state() == &"GAME_OVER", "DeathTrigger dispara game over ao entrar")

	# Regressão QA-S1-21-01: reiniciar dentro da espera não pode vazar o ending
	# automático para a sessão nova (a corrotina de espera precisa ser invalidada).
	_game_manager.call("start_new_game")
	_check(await _wait_for_sector(&"sector_01"), "restart pós-morte carrega sector_01")

	var pickup_a_hold := _find_pickup(&"item_a")
	_check(pickup_a_hold != null, "pickup A disponível no teste de espera")
	pickup_a_hold.call("interact", _get_player())
	await process_frame
	await process_frame
	_check(_close_lore_reader(), "fecha lore A no teste de espera")
	await process_frame
	await process_frame

	var pickup_b_hold := _find_pickup(&"item_b")
	_check(pickup_b_hold != null, "pickup B disponível no teste de espera")
	pickup_b_hold.call("interact", _get_player())
	await process_frame
	await process_frame
	_check(_close_lore_reader(), "fecha lore B no teste de espera")
	await process_frame
	await process_frame

	_game_manager.call("pause_game", &"menu")
	_game_manager.call("start_new_game")
	_check(await _wait_for_sector(&"sector_01"), "restart durante a espera recarrega sector_01")
	_ending_id = &""
	await create_timer(3.6).timeout
	_check(_get_state() == &"RUNNING", "restart cancela a espera em voo")
	_check(_ending_id.is_empty(), "restart não emite ending fantasma")
	_check(
		int(_item_manager.call("get_collected_item_count")) == 0,
		"restart durante a espera zera itens"
	)

	print("OK: conteúdo S1-04 validado")
	quit(1 if _failed else 0)


## Aguarda o LevelManager terminar de carregar o setor esperado.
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


## Retorna o estado global atual.
func _get_state() -> StringName:
	return StringName(_game_manager.call("get_state"))


## Retorna o motivo da pausa atual (menu, lore ou vazio).
func _get_pause_reason() -> StringName:
	return StringName(_game_manager.call("get_pause_reason"))


## Fecha o LoreReader da cena de jogo, se estiver visível. Retorna true quando
## havia um leitor aberto para fechar.
func _close_lore_reader() -> bool:
	var reader := current_scene.get_node_or_null("UILayer/LoreReader") as Control

	if reader == null or not reader.visible:
		return false

	reader.call("close")
	return true


## Retorna o Player da cena atual.
func _get_player() -> Node3D:
	return current_scene.get_node_or_null("Player") as Node3D


## Retorna true quando a tela de ending está visível na cena de jogo.
func _ending_screen_visible() -> bool:
	var screen := current_scene.get_node_or_null("UILayer/EndingScreen") as Control

	return screen != null and screen.visible


## Conta nós do setor atual cujo script termina com o sufixo informado.
func _count_script_nodes(script_suffix: String) -> int:
	return _collect_script_nodes(script_suffix).size()


## Retorna true quando existe um PickupItem com o item_id informado.
func _has_pickup(item_id: StringName) -> bool:
	return _find_pickup(item_id) != null


## Retorna o PickupItem com o item_id informado, ou null se não existir.
func _find_pickup(item_id: StringName) -> Node:
	for node in _collect_script_nodes("pickup_item.gd"):
		if StringName(node.get("item_id")) == item_id:
			return node

	return null


## Retorna o primeiro nó do setor atual cujo script termina com o sufixo.
func _find_script_node(script_suffix: String) -> Node:
	var nodes := _collect_script_nodes(script_suffix)

	return nodes[0] if not nodes.is_empty() else null


## Coleta recursivamente os nós sob LevelContainer cujo script casa com o sufixo.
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


## Retorna true quando o gatilho tem a máscara do player e o body_entered ligado.
## Valida a fiação da base PlayerTriggerArea sem depender de teleporte físico.
func _trigger_wiring_ok(trigger: Area3D) -> bool:
	var player := _get_player()
	var mask_ok: bool = trigger.collision_mask == player.collision_layer
	var signal_ok: bool = trigger.body_entered.get_connections().size() > 0

	return mask_ok and signal_ok


## Guarda o último ending emitido para validar a cadeia de progressão.
func _on_ending_requested(ending_id: StringName) -> void:
	_ending_id = ending_id


## Registra as chaves de legenda pedidas pelo momento assinatura.
func _on_caption_requested(caption_key: StringName, _duration: float) -> void:
	_caption_keys.append(caption_key)


## Conta os pedidos de vibração emitidos pelo momento assinatura.
func _on_haptic_requested(_weak: float, _strong: float, _duration: float) -> void:
	_haptic_count += 1


## Registra a falha sem interromper a corrotina; o quit final usa _failed.
func _check(condition: bool, message: String) -> void:
	if condition:
		print("OK: ", message)
		return

	_failed = true
	push_error("FAIL: " + message)
