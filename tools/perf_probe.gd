extends SceneTree
## Sonda de performance reutilizável (Fase 1 / team-polish).
##
## Mede o loop jogável do template sem alterar cenas, scripts de jogo ou
## project.godot. Roda como main loop de teste (--script) e troca de cena por
## conta própria, exatamente como tests/runner.gd faz.
##
## Uso típico (com janela real e GPU, para medir render):
##   godot --path . --disable-vsync --script res://tools/perf_probe.gd -- \
##       --scenario=sector01
##
## Uso headless (renderer dummy): mede CPU/física/memória, mas NÃO mede render.
##
## Cenários disponíveis:
##   menu             - cena do menu principal
##   sector01         - game.tscn com sector_01 parado no spawn
##   sector01_active  - sector_01 com movimento/corrida/câmera/lanterna ligada
##   sector02         - game.tscn com transição real para sector_02
##   sector02_active  - sector_02 com movimento/corrida/câmera/lanterna ligada
##   pause            - sector_01 com a árvore pausada (overlay de pausa)
##   game_over        - sector_01 no estado GAME_OVER
##   ending           - sector_01 no estado ENDING
##   startup          - tempos de carga até o menu e até o setor jogável
##   leak_cycles      - alterna setores N vezes e observa crescimento de objetos
##
## Saída: linhas estáveis com prefixo PERF_ para parsing (ver
## production/reports/polish-01-performance.md). Nunca usa push_warning/push_error.

const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const GAME_SCENE := "res://scenes/main/game.tscn"
const SECTOR_01 := &"sector_01"
const SECTOR_02 := &"sector_02"

## Aquecimento e janela de medição padrão, em frames.
const DEFAULT_WARMUP_FRAMES := 120
const DEFAULT_MEASURE_FRAMES := 600

var _args: Dictionary = {}
var _scenario: String = "menu"
var _warmup_frames: int = DEFAULT_WARMUP_FRAMES
var _measure_frames: int = DEFAULT_MEASURE_FRAMES

var _t0_usec: int = 0
var _last_frame_usec: int = 0
var _recording: bool = false
var _samples: Array[Dictionary] = []

## Nó do jogador e componente de câmera do cenário atual (quando aplicável).
var _player: Node = null
var _camera_component: Node = null

## Modo "ativo": liga input de movimento, corrida, lanterna e giro de câmera.
var _active: bool = false
var _sweep_yaw: bool = false


func _initialize() -> void:
	_t0_usec = Time.get_ticks_usec()
	_last_frame_usec = _t0_usec
	_parse_args()
	_configure_window()
	process_frame.connect(_on_process_frame)
	_run.call_deferred()


## Lê argumentos após `--` (OS.get_cmdline_user_args), no formato --chave=valor.
func _parse_args() -> void:
	for raw in OS.get_cmdline_user_args():
		if not raw.begins_with("--"):
			continue

		var body: String = raw.substr(2)
		var eq: int = body.find("=")

		if eq < 0:
			_args[body] = ""
			continue

		_args[body.substr(0, eq)] = body.substr(eq + 1)

	if _args.has("scenario"):
		_scenario = String(_args["scenario"])

	if _args.has("warmup"):
		_warmup_frames = maxi(0, int(_args["warmup"]))

	if _args.has("frames"):
		_measure_frames = maxi(1, int(_args["frames"]))


## Ajusta vsync e max_fps. O tamanho da janela é deixado para o gerenciador de
## janelas / flag --resolution: forçar window_set_size neste ambiente faz a
## janela parar de apresentar e invalida o tempo de frame (mediria só a CPU).
##
## IMPORTANTE: a sonda mede SEMPRE uncapped. Forçamos `max_fps = 0` inclusive em
## headless, senão a política de produção (`application/run/max_fps`) limitaria
## o loop de teste e falsearia o frame_ms (ex.: 16,67 ms de teto). Vsync também
## é desligado quando há janela real.
func _configure_window() -> void:
	Engine.max_fps = 0

	if DisplayServer.get_name() == "headless":
		return

	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)


## Executa o cenário pedido e encerra com código 0 (falha de carga = código 1).
func _run() -> void:
	await process_frame

	# Dá alguns frames para a janela estabilizar antes de medir.
	await _wait_frames(3)

	if DisplayServer.get_name() != "headless":
		var size := DisplayServer.window_get_size()
		print("PERF_WINDOW display=%s width=%d height=%d" % [DisplayServer.get_name(), size.x, size.y])

	var ok := true

	match _scenario:
		"menu":
			ok = await _scenario_menu()
		"sector01":
			ok = await _scenario_sector(SECTOR_01, false)
		"sector01_active":
			ok = await _scenario_sector(SECTOR_01, true)
		"sector02":
			ok = await _scenario_sector(SECTOR_02, false)
		"sector02_active":
			ok = await _scenario_sector(SECTOR_02, true)
		"pause":
			ok = await _scenario_state(&"pause")
		"game_over":
			ok = await _scenario_state(&"game_over")
		"ending":
			ok = await _scenario_state(&"ending")
		"startup":
			ok = await _scenario_startup()
		"leak_cycles":
			ok = await _scenario_leak_cycles()
		_:
			print("PERF_ERROR motivo=cenario_desconhecido nome=", _scenario)
			ok = false

	await _shutdown(0 if ok else 1)


# ---------------------------------------------------------------------------
# Cenários
# ---------------------------------------------------------------------------


## Menu principal: a cena inicial leve do projeto.
func _scenario_menu() -> bool:
	if change_scene_to_file(MENU_SCENE) != OK:
		print("PERF_ERROR motivo=falha_ao_carregar_menu")
		return false

	if not await _wait_for_scene(MENU_SCENE, 300):
		print("PERF_ERROR motivo=menu_nao_carregou")
		return false

	await _wait_frames(10)
	await _measure("menu")
	return true


## Setor pedido: sobe game.tscn, espera o setor e mede parado ou em movimento.
## Para sector_02, faz a transição real a partir de sector_01.
func _scenario_sector(target_sector: StringName, active: bool) -> bool:
	if not await _boot_game(SECTOR_01):
		return false

	if target_sector == SECTOR_02:
		if not await _switch_sector(SECTOR_02):
			print("PERF_ERROR motivo=transicao_sector_02_falhou")
			return false

	await _wait_frames(10)

	if active:
		_start_active_mode()

	await _measure(String(_scenario))
	return true


## Estados de tela: pausa, game over e ending a partir de sector_01.
func _scenario_state(kind: StringName) -> bool:
	if not await _boot_game(SECTOR_01):
		return false

	await _wait_frames(5)

	var game_manager := get_root().get_node_or_null("GameManager")

	if game_manager == null:
		print("PERF_ERROR motivo=game_manager_ausente")
		return false

	match kind:
		&"pause":
			game_manager.call("pause_game", &"menu")
		&"game_over":
			game_manager.call("trigger_game_over", &"perf_probe")
		&"ending":
			game_manager.call("trigger_ending", &"ending_truth")

	await _wait_frames(10)
	await _measure(String(_scenario))
	return true


## Tempos de carga: até o menu e até o setor jogável, medidos a partir do
## primeiro frame de script (não inclui a inicialização do engine em si).
func _scenario_startup() -> bool:
	if change_scene_to_file(MENU_SCENE) != OK:
		print("PERF_ERROR motivo=falha_ao_carregar_menu")
		return false

	if not await _wait_for_scene(MENU_SCENE, 300):
		print("PERF_ERROR motivo=menu_nao_carregou")
		return false

	var menu_ms := _elapsed_ms(_t0_usec)
	await _wait_frames(5)

	var game_manager := get_root().get_node_or_null("GameManager")

	if game_manager == null:
		print("PERF_ERROR motivo=game_manager_ausente")
		return false

	var request_usec := Time.get_ticks_usec()
	game_manager.call("start_new_game")

	if not await _wait_for_playable(SECTOR_01, 900):
		print("PERF_ERROR motivo=setor_nao_ficou_jogavel")
		return false

	var sector_from_request_ms := _elapsed_ms(request_usec)
	var sector_from_init_ms := _elapsed_ms(_t0_usec)

	var fmt: String = (
		"PERF_LOAD scenario=startup menu_ready_ms=%.1f sector_from_request_ms=%.1f "
		+ "sector_from_init_ms=%.1f"
	)
	print(fmt % [menu_ms, sector_from_request_ms, sector_from_init_ms])
	return true


## Alterna setores repetidamente e observa crescimento de objetos/memória.
## Não mede FPS: é um teste de vazamento/recriação de nós na troca de setor.
func _scenario_leak_cycles() -> bool:
	if not await _boot_game(SECTOR_01):
		return false

	await _wait_frames(30)
	var base := _snapshot()

	var mid := {}
	var peak_nodes := 0
	var peak_orphans := 0

	for cycle in 20:
		if not await _switch_sector(SECTOR_02):
			print("PERF_ERROR motivo=transicao_sector_02_falhou ciclo=", cycle)
			return false

		if not await _switch_sector(SECTOR_01):
			print("PERF_ERROR motivo=transicao_sector_01_falhou ciclo=", cycle)
			return false

		var snap := _snapshot()
		peak_nodes = maxi(peak_nodes, int(snap["object_nodes"]))
		peak_orphans = maxi(peak_orphans, int(snap["orphan_nodes"]))

		if cycle == 9:
			mid = snap

	await _wait_frames(30)
	var final := _snapshot()

	var line: String = (
		"PERF_LEAK cycles=20 "
		+ "base_objects=%d final_objects=%d delta_objects=%d "
		+ "base_nodes=%d final_nodes=%d mid_nodes=%d peak_nodes=%d "
		+ "base_orphans=%d final_orphans=%d peak_orphans=%d "
		+ "base_mem_mb=%.2f final_mem_mb=%.2f delta_mem_mb=%.2f "
		+ "base_resources=%d final_resources=%d"
	)
	print(
		line
		% [
			int(base["objects"]),
			int(final["objects"]),
			int(final["objects"]) - int(base["objects"]),
			int(base["object_nodes"]),
			int(final["object_nodes"]),
			int(mid.get("object_nodes", -1)),
			peak_nodes,
			int(base["orphan_nodes"]),
			int(final["orphan_nodes"]),
			peak_orphans,
			float(base["mem_static"]) / 1048576.0,
			float(final["mem_static"]) / 1048576.0,
			(float(final["mem_static"]) - float(base["mem_static"])) / 1048576.0,
			int(base["resources"]),
			int(final["resources"]),
		]
	)
	return true


# ---------------------------------------------------------------------------
# Boot, transições e input simulado
# ---------------------------------------------------------------------------


## Sobe game.tscn, espera o setor pedido e prepara referências do jogador.
func _boot_game(sector_id: StringName) -> bool:
	if change_scene_to_file(GAME_SCENE) != OK:
		print("PERF_ERROR motivo=falha_ao_carregar_game")
		return false

	if not await _wait_for_playable(sector_id, 900):
		print("PERF_ERROR motivo=setor_nao_ficou_jogavel id=", sector_id)
		return false

	return true


## Reposiciona e espera o LevelManager concluir a troca para o setor alvo.
func _switch_sector(sector_id: StringName) -> bool:
	var level_manager := get_first_node_in_group(&"level_manager")

	if level_manager == null:
		return false

	level_manager.call("request_sector_change", sector_id, &"default")

	if not await _wait_for_sector(sector_id, 900):
		return false

	await _wait_frames(3)
	return true


## Espera o setor ficar carregado e o Player inicializado e em RUNNING.
func _wait_for_playable(sector_id: StringName, max_frames: int) -> bool:
	for _i in max_frames:
		if await _is_playable(sector_id):
			return true

		await process_frame

	return false


## Confere setor atual, ausência de carga em andamento e Player pronto.
func _is_playable(sector_id: StringName) -> bool:
	var level_manager := get_first_node_in_group(&"level_manager")

	if level_manager == null:
		return false

	if bool(level_manager.call("is_loading")):
		return false

	if StringName(level_manager.call("get_current_sector_id")) != sector_id:
		return false

	if current_scene == null or current_scene.scene_file_path != GAME_SCENE:
		return false

	_resolve_player()

	if _player == null:
		return false

	if not bool(_player.get("is_initialized")):
		return false

	return bool(_player.call("is_gameplay_enabled"))


## Guarda referências do Player e do componente de câmera do cenário atual.
func _resolve_player() -> void:
	_player = null
	_camera_component = null

	if current_scene == null:
		return

	_player = current_scene.get_node_or_null("Player")

	if _player == null:
		return

	_camera_component = _player.call("get_component", &"Camera")


## Liga o modo ativo: andar, correr, lanterna ligada e giro suave de câmera.
func _start_active_mode() -> void:
	_active = true
	_sweep_yaw = true

	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	Input.action_press(&"flashlight")


## Desliga o modo ativo ao final do cenário (não altera estado do jogo em si).
func _stop_active_mode() -> void:
	_active = false
	_sweep_yaw = false

	Input.action_release(&"move_forward")
	Input.action_release(&"run")
	Input.action_release(&"flashlight")


# ---------------------------------------------------------------------------
# Amostragem
# ---------------------------------------------------------------------------


## Chamado a cada iteração do main loop. Coleta wall-time e monitores.
func _on_process_frame() -> void:
	var now := Time.get_ticks_usec()

	if _recording and _samples.size() < _measure_frames:
		_samples.append(_collect_sample(now))

	if _active:
		_tick_active_input()

	_last_frame_usec = now


## Aplica o giro de câmera e solta a tecla de lanterna após o primeiro frame.
func _tick_active_input() -> void:
	# Solta o "flashlight" depois de um frame para o one-shot ser consumido uma vez.
	if Input.is_action_pressed(&"flashlight"):
		Input.action_release(&"flashlight")

	if not _sweep_yaw or _camera_component == null:
		return

	var yaw: float = float(_camera_component.get("yaw"))
	_camera_component.set("yaw", wrapf(yaw + 0.012, -PI, PI))


## Executa aquecimento + janela de medição e publica o resumo do cenário.
func _measure(label: String) -> void:
	await _wait_frames(_warmup_frames)

	_samples.clear()
	_recording = true
	_last_frame_usec = Time.get_ticks_usec()

	await _wait_frames(_measure_frames)
	_recording = false

	if _active:
		_stop_active_mode()

	_emit_summary(label)


## Monta um dicionário com os monitores do frame. Valores indisponíveis
## (renderer dummy) aparecem como 0; o resumo marca render=off nesse caso.
func _collect_sample(now_usec: int) -> Dictionary:
	var delta_usec: int = now_usec - _last_frame_usec

	return {
		"dt_us": delta_usec,
		"fps": Performance.get_monitor(Performance.TIME_FPS),
		"time_process": Performance.get_monitor(Performance.TIME_PROCESS),
		"time_physics": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS),
		"time_navigation": Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS),
		"mem_static": Performance.get_monitor(Performance.MEMORY_STATIC),
		"mem_static_max": Performance.get_monitor(Performance.MEMORY_STATIC_MAX),
		"objects": Performance.get_monitor(Performance.OBJECT_COUNT),
		"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"object_nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"orphan_nodes": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"objects_in_frame": Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		"video_mem": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
		"texture_mem": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED),
		"buffer_mem": Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED),
		"phys3d_active": Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS),
		"phys3d_pairs": Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS),
		"phys3d_islands": Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT),
	}


## Instantâneo único de memória/objetos (usado pelo cenário de vazamento).
func _snapshot() -> Dictionary:
	return {
		"mem_static": Performance.get_monitor(Performance.MEMORY_STATIC),
		"objects": Performance.get_monitor(Performance.OBJECT_COUNT),
		"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"object_nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"orphan_nodes": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
	}


## Calcula estatísticas da janela e imprime uma linha PERF_SUMMARY parseável.
func _emit_summary(label: String) -> void:
	if _samples.is_empty():
		print("PERF_ERROR motivo=sem_amostras cenario=", label)
		return

	var dts: Array[float] = []
	var draw_calls: Array[float] = []
	var primitives: Array[float] = []
	var objects_in_frame: Array[float] = []
	var fps_values: Array[float] = []

	for sample in _samples:
		# O primeiro delta após ligar a gravação pode incluir o próprio setup.
		var dt_ms: float = float(sample["dt_us"]) / 1000.0

		if dt_ms <= 0.0:
			continue

		dts.append(dt_ms)
		draw_calls.append(float(sample["draw_calls"]))
		primitives.append(float(sample["primitives"]))
		objects_in_frame.append(float(sample["objects_in_frame"]))
		# FPS derivado do delta real: o monitor TIME_FPS do Godot retorna 1.0 em
		# headless (renderer dummy), então não serve para medir CPU.
		fps_values.append(1000.0 / dt_ms)

	var last: Dictionary = _samples[_samples.size() - 1]
	var headless := DisplayServer.get_name() == "headless"
	var counts := _count_scene_nodes()

	# O `%` tem precedência maior que `+` em GDScript, então montamos a string de
	# formato completa numa variável antes de aplicar os argumentos.
	var fmt: String = (
		"PERF_SUMMARY scenario=%s frames=%d headless=%s display=%s window=%dx%d "
		+ "frame_ms_mean=%.3f frame_ms_p50=%.3f frame_ms_p95=%.3f frame_ms_max=%.3f "
		+ "fps_mean=%.1f fps_p50=%.1f fps_min=%.1f fps_max=%.1f "
		+ "draw_calls_mean=%.1f draw_calls_max=%.1f "
		+ "primitives_mean=%.0f primitives_max=%.0f objects_in_frame_mean=%.1f "
		+ "mem_static_mb=%.2f mem_static_max_mb=%.2f objects=%d resources=%d "
		+ "object_nodes=%d orphan_nodes=%d "
		+ "video_mem_mb=%.2f texture_mem_mb=%.2f buffer_mem_mb=%.2f "
		+ "phys3d_active=%d phys3d_pairs=%d phys3d_islands=%d "
		+ "scene_total_nodes=%d scene_meshes=%d scene_lights=%d "
		+ "scene_shadow_lights=%d scene_shadow_lights_sector=%d "
		+ "scene_areas=%d scene_static_bodies=%d scene_character_bodies=%d"
	)

	print(
		fmt
		% [
			label,
			dts.size(),
			"true" if headless else "false",
			DisplayServer.get_name(),
			DisplayServer.window_get_size().x,
			DisplayServer.window_get_size().y,
			_mean(dts),
			_percentile(dts, 50.0),
			_percentile(dts, 95.0),
			_max(dts),
			_mean(fps_values),
			_percentile(fps_values, 50.0),
			_min(fps_values),
			_max(fps_values),
			_mean(draw_calls),
			_max(draw_calls),
			_mean(primitives),
			_max(primitives),
			_mean(objects_in_frame),
			float(last["mem_static"]) / 1048576.0,
			float(last["mem_static_max"]) / 1048576.0,
			int(last["objects"]),
			int(last["resources"]),
			int(last["object_nodes"]),
			int(last["orphan_nodes"]),
			float(last["video_mem"]) / 1048576.0,
			float(last["texture_mem"]) / 1048576.0,
			float(last["buffer_mem"]) / 1048576.0,
			int(last["phys3d_active"]),
			int(last["phys3d_pairs"]),
			int(last["phys3d_islands"]),
			int(counts["total"]),
			int(counts["meshes"]),
			int(counts["lights"]),
			int(counts["shadow_lights"]),
			int(counts["shadow_lights_sector"]),
			int(counts["areas"]),
			int(counts["static_bodies"]),
			int(counts["character_bodies"]),
		]
	)


## Conta nós relevantes da cena atual para contextualizar draw calls/luzes.
func _count_scene_nodes() -> Dictionary:
	var counts := {
		"total": 0,
		"meshes": 0,
		"lights": 0,
		"shadow_lights": 0,
		"shadow_lights_sector": 0,
		"areas": 0,
		"static_bodies": 0,
		"character_bodies": 0,
	}

	if current_scene == null:
		return counts

	# A lanterna do player também projeta sombra, mas não é uma "luz do setor".
	# O orçamento de ≤3 luzes com sombra é por setor, então separamos as duas.
	var player := current_scene.get_node_or_null("Player")
	_count_recursive(current_scene, counts, player)
	return counts


## Recursão de contagem por tipo de nó. `player` (quando existir) é usado para
## excluir a lanterna do player da contagem de luzes com sombra do setor.
func _count_recursive(node: Node, counts: Dictionary, player: Node) -> void:
	counts["total"] = int(counts["total"]) + 1

	if node is MeshInstance3D:
		counts["meshes"] = int(counts["meshes"]) + 1
	elif node is Light3D:
		counts["lights"] = int(counts["lights"]) + 1

		if (node as Light3D).shadow_enabled:
			counts["shadow_lights"] = int(counts["shadow_lights"]) + 1

			var inside_player := player != null and (node == player or player.is_ancestor_of(node))

			if not inside_player:
				counts["shadow_lights_sector"] = int(counts["shadow_lights_sector"]) + 1
	elif node is Area3D:
		counts["areas"] = int(counts["areas"]) + 1
	elif node is StaticBody3D:
		counts["static_bodies"] = int(counts["static_bodies"]) + 1
	elif node is CharacterBody3D:
		counts["character_bodies"] = int(counts["character_bodies"]) + 1

	for child in node.get_children():
		_count_recursive(child, counts, player)


# ---------------------------------------------------------------------------
# Utilitários
# ---------------------------------------------------------------------------


## Espera N frames de processo.
func _wait_frames(count: int) -> void:
	for _i in count:
		await process_frame


## Espera a cena atual virar o caminho informado.
func _wait_for_scene(path: String, max_frames: int) -> bool:
	for _i in max_frames:
		if current_scene != null and current_scene.scene_file_path == path:
			return true

		await process_frame

	return false


## Espera o LevelManager concluir a carga do setor informado.
func _wait_for_sector(sector_id: StringName, max_frames: int) -> bool:
	for _i in max_frames:
		var level_manager := get_first_node_in_group(&"level_manager")

		if level_manager != null:
			if not bool(level_manager.call("is_loading")):
				if StringName(level_manager.call("get_current_sector_id")) == sector_id:
					return true

		await process_frame

	return false


## Retorna milissegundos decorridos desde um instante em microssegundos.
func _elapsed_ms(since_usec: int) -> float:
	return float(Time.get_ticks_usec() - since_usec) / 1000.0


## Para a música e libera o áudio antes de encerrar, evitando o aviso de
## playback retido que o engine emite em builds com janela (pré-existente).
func _shutdown(exit_code: int) -> void:
	if _active:
		_stop_active_mode()

	var sound_manager := get_root().get_node_or_null("SoundManager")

	if sound_manager != null:
		sound_manager.call("stop_music")

	await _wait_frames(8)
	quit(exit_code)


## Média aritmética simples; retorna 0 para lista vazia.
func _mean(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0

	var total := 0.0

	for value in values:
		total += value

	return total / float(values.size())


## Máximo de uma lista; retorna 0 para lista vazia.
func _max(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0

	var result := values[0]

	for value in values:
		result = maxf(result, value)

	return result


## Mínimo de uma lista; retorna 0 para lista vazia.
func _min(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0

	var result := values[0]

	for value in values:
		result = minf(result, value)

	return result


## Percentil por interpolação linear sobre uma cópia ordenada.
func _percentile(values: Array[float], pct: float) -> float:
	if values.is_empty():
		return 0.0

	var sorted := values.duplicate()
	sorted.sort()

	if sorted.size() == 1:
		return sorted[0]

	var rank: float = (pct / 100.0) * float(sorted.size() - 1)
	var low: int = int(floor(rank))
	var high: int = mini(low + 1, sorted.size() - 1)
	var weight: float = rank - float(low)

	return sorted[low] * (1.0 - weight) + sorted[high] * weight
