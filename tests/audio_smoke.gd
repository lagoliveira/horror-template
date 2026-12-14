extends SceneTree
## Smoke test do áudio placeholder e do mix básico (S1-05).
##
## Executar com:
##   godot --headless --path . --script res://tests/audio_smoke.gd
##
## Cobre: streams de UI, SFX, música e ambiência registrados, loops de
## menu/gameplay e ambiência ativos, buses Music/SFX/UI/Ambience existentes e não
## mudos, roteamento dos players internos do SoundManager e stream de passos no
## AudioComponent do Player. Sai com código 0 em sucesso e 1 na primeira falha.
##
## A audibilidade subjetiva e o balanço final do mix exigem escuta manual; este
## teste garante a fiação e os limites técnicos do mix.

const EXPECTED_UI_SOUNDS: Array[StringName] = [
	&"ui_confirm", &"ui_cancel", &"ui_pause", &"ui_resume",
]
const EXPECTED_MUSIC_TRACKS: Array[StringName] = [
	&"menu", &"gameplay", &"game_over", &"ending",
]
const EXPECTED_SFX_SOUNDS: Array[StringName] = [
	&"interaction_focus",
	&"item_pickup",
	&"gate_transition",
	&"death_stinger",
	&"ending_stinger",
]
const EXPECTED_AMBIENCE_TRACKS: Array[StringName] = [
	&"menu", &"sector_01", &"sector_02",
]
const LOOPING_TRACKS: Array[StringName] = [&"menu", &"gameplay"]
const EXPECTED_BUSES: Array[StringName] = [&"Music", &"SFX", &"UI", &"Ambience"]


var _sound_manager: Node
var _event_bus: Node
var _failed: bool = false


func _initialize() -> void:
	_sound_manager = root.get_node_or_null("SoundManager")
	_event_bus = root.get_node_or_null("EventBus")

	_check(_sound_manager != null, "SoundManager disponível")
	_check(_event_bus != null, "EventBus disponível")
	_run()


func _run() -> void:
	# Um frame garante que o _ready dos autoloads já carregou os placeholders.
	await process_frame

	var ui_sounds: Dictionary = _sound_manager.get("ui_sounds")
	var music_tracks: Dictionary = _sound_manager.get("music_tracks")
	var sfx_sounds: Dictionary = _sound_manager.get("sfx_sounds")
	var ambience_tracks: Dictionary = _sound_manager.get("ambience_tracks")

	_check_streams(ui_sounds, music_tracks, sfx_sounds, ambience_tracks)
	_check_item_evidence(sfx_sounds)
	_check_buses()
	await _check_routing(ui_sounds, music_tracks, sfx_sounds, ambience_tracks)
	_check_player_scene()
	_check_game_listener()
	_stop_audio()

	# O mixer descarta os playbacks no próximo frame; sem isso, o encerramento
	# imediato reporta streams/playbacks ainda em uso.
	await process_frame
	await process_frame

	if _failed:
		quit(1)
		return

	print("OK: áudio S1-05 validado")
	quit(0)


## Confere que todos os IDs esperados têm stream não nulo e com duração, e que
## as trilhas de menu/gameplay e a ambiência estão em loop.
func _check_streams(
	ui_sounds: Dictionary,
	music_tracks: Dictionary,
	sfx_sounds: Dictionary,
	ambience_tracks: Dictionary,
) -> void:
	for sound_id in EXPECTED_UI_SOUNDS:
		var stream: AudioStream = ui_sounds.get(sound_id)
		_check(stream != null, "UI registrada: %s" % sound_id)
		_check(
			stream != null and stream.get_length() > 0.0,
			"UI com duração: %s" % sound_id
		)

	for sound_id in EXPECTED_SFX_SOUNDS:
		var stream: AudioStream = sfx_sounds.get(sound_id)
		_check(stream != null, "SFX registrado: %s" % sound_id)
		_check(
			stream != null and stream.get_length() > 0.0,
			"SFX com duração: %s" % sound_id
		)

	for context in EXPECTED_MUSIC_TRACKS:
		var stream: AudioStream = music_tracks.get(context)
		_check(stream != null, "trilha registrada: %s" % context)
		_check(
			stream != null and stream.get_length() > 0.0,
			"trilha com duração: %s" % context
		)

	for context in LOOPING_TRACKS:
		_check_looping(music_tracks.get(context), "trilha", context)

	for ambience_id in EXPECTED_AMBIENCE_TRACKS:
		var stream: AudioStream = ambience_tracks.get(ambience_id)
		_check(stream != null, "ambiência registrada: %s" % ambience_id)
		_check_looping(stream, "ambiência", ambience_id)


## Confere que a coleta deixou de usar o chime genérico e usa o som diegético
## de papel/fita (item como evidência).
func _check_item_evidence(sfx_sounds: Dictionary) -> void:
	var stream: AudioStream = sfx_sounds.get(&"item_pickup")
	_check(stream != null, "coleta tem stream registrado")

	_check(
		stream != null and stream.resource_path.ends_with("sfx_item_evidence_01.wav"),
		"coleta usa o som de evidência (papel/fita)"
	)


## Confere que o stream é um WAV com loop habilitado.
func _check_looping(stream: AudioStream, label: String, id: StringName) -> void:
	_check(stream is AudioStreamWAV, "%s é WAV: %s" % [label, id])

	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		_check(
			wav.loop_mode != AudioStreamWAV.LOOP_DISABLED,
			"%s em loop: %s" % [label, id]
		)


## Confere que os buses de jogo existem, não estão mudos, têm volume audível
## dentro do mix básico e enviam para o Master.
func _check_buses() -> void:
	var master := AudioServer.get_bus_index(&"Master")
	_check(master == 0, "bus Master existe")
	_check(not AudioServer.is_bus_mute(master), "bus Master não está mudo")

	for bus_name in EXPECTED_BUSES:
		var index := AudioServer.get_bus_index(bus_name)
		_check(index >= 0, "bus existe: %s" % bus_name)

		if index < 0:
			continue

		_check(not AudioServer.is_bus_mute(index), "bus não está mudo: %s" % bus_name)
		_check(
			AudioServer.get_bus_send(index) == &"Master",
			"bus envia ao Master: %s" % bus_name
		)

		var volume_db := AudioServer.get_bus_volume_db(index)
		_check(
			volume_db > -24.0 and volume_db <= 0.0,
			"volume audível: %s (%.1f dB)" % [bus_name, volume_db]
		)


## Confere o roteamento dos players internos e a troca de contexto via EventBus.
func _check_routing(
	ui_sounds: Dictionary,
	music_tracks: Dictionary,
	sfx_sounds: Dictionary,
	ambience_tracks: Dictionary,
) -> void:
	var music_player := _sound_manager.get_node_or_null("MusicPlayer") as AudioStreamPlayer
	var ui_player := _sound_manager.get_node_or_null("UIPlayer") as AudioStreamPlayer

	_check(
		_sound_manager.process_mode == Node.PROCESS_MODE_ALWAYS,
		"SoundManager processa durante a pausa"
	)
	_check(music_player != null, "MusicPlayer criado")
	_check(ui_player != null, "UIPlayer criado")

	if music_player == null or ui_player == null:
		return

	_check(music_player.bus == &"Music", "MusicPlayer no bus Music")
	_check(ui_player.bus == &"UI", "UIPlayer no bus UI")

	_event_bus.emit_signal("ui_sound_requested", &"ui_confirm")
	_check(
		ui_player.stream == ui_sounds.get(&"ui_confirm"),
		"UI roteia ui_confirm para o UIPlayer"
	)

	_event_bus.emit_signal("music_context_changed", &"menu")
	_check(
		music_player.stream == music_tracks.get(&"menu"),
		"contexto menu roteia a trilha de menu"
	)

	_event_bus.emit_signal("music_context_changed", &"gameplay")
	_check(
		music_player.stream == music_tracks.get(&"gameplay"),
		"contexto gameplay troca a trilha"
	)

	_event_bus.emit_signal("music_context_changed", &"contexto_inexistente")
	_check(music_player.stream == null, "contexto desconhecido limpa a trilha")

	await _check_music_duck(music_player)
	_check_sfx_pool(sfx_sounds)
	_check_ambience(ambience_tracks)
	_check_edge_cases(ui_sounds, sfx_sounds, ambience_tracks)


## Confere o duck temporário da música usado pelo momento assinatura.
func _check_music_duck(music_player: AudioStreamPlayer) -> void:
	_sound_manager.call("set_music_context", &"gameplay")
	music_player.volume_db = 0.0
	_sound_manager.call("duck_music", -10.0, 0.8)
	await create_timer(0.25).timeout
	_check(
		music_player.volume_db <= -8.0,
		"duck de música abaixa o volume"
	)
	await create_timer(0.8).timeout
	_check(
		is_equal_approx(music_player.volume_db, 0.0),
		"duck de música restaura o volume"
	)


## Confere que o pool de SFX existe no bus SFX e recebe os one-shots globais.
func _check_sfx_pool(sfx_sounds: Dictionary) -> void:
	var sfx_player := _sound_manager.get_node_or_null("SfxPlayer1") as AudioStreamPlayer

	_check(sfx_player != null, "SfxPlayer1 criado")

	if sfx_player == null:
		return

	_check(sfx_player.bus == &"SFX", "SfxPlayer1 no bus SFX")
	_sound_manager.call("play_sfx", &"item_pickup")
	_check(
		sfx_player.stream == sfx_sounds.get(&"item_pickup"),
		"SFX roteia item_pickup para o pool"
	)


## Confere o par de players de ambiência e a troca de loop com crossfade.
func _check_ambience(ambience_tracks: Dictionary) -> void:
	var player_a := _sound_manager.get_node_or_null("AmbiencePlayerA") as AudioStreamPlayer
	var player_b := _sound_manager.get_node_or_null("AmbiencePlayerB") as AudioStreamPlayer

	_check(player_a != null, "AmbiencePlayerA criado")
	_check(player_b != null, "AmbiencePlayerB criado")

	if player_a == null or player_b == null:
		return

	_check(player_a.bus == &"Ambience", "AmbiencePlayerA no bus Ambience")
	_check(player_b.bus == &"Ambience", "AmbiencePlayerB no bus Ambience")

	_sound_manager.call("set_ambience", &"sector_01")
	_check(
		player_a.stream == ambience_tracks.get(&"sector_01"),
		"ambiência do setor 01 ocupa o primeiro player"
	)

	_sound_manager.call("set_ambience", &"sector_02")
	_check(
		player_b.stream == ambience_tracks.get(&"sector_02"),
		"ambiência do setor 02 ocupa o segundo player"
	)


## Casos de borda: IDs desconhecidos são ignorados sem alterar o estado atual e
## repetir a ambiência ativa não reinicia o loop.
func _check_edge_cases(
	ui_sounds: Dictionary,
	sfx_sounds: Dictionary,
	ambience_tracks: Dictionary,
) -> void:
	var ui_player := _sound_manager.get_node_or_null("UIPlayer") as AudioStreamPlayer
	var sfx_player := _sound_manager.get_node_or_null("SfxPlayer1") as AudioStreamPlayer
	var ambience_b := _sound_manager.get_node_or_null("AmbiencePlayerB") as AudioStreamPlayer

	if ui_player != null:
		_event_bus.emit_signal("ui_sound_requested", &"ui_inexistente")
		_check(
			ui_player.stream == ui_sounds.get(&"ui_confirm"),
			"UI desconhecida não troca o stream"
		)

	if sfx_player != null:
		_sound_manager.call("play_sfx", &"sfx_inexistente")
		_check(
			sfx_player.stream == sfx_sounds.get(&"item_pickup"),
			"SFX desconhecido não troca o stream"
		)

	# Repetir o ID ativo não deve reiniciar nem recarregar o loop.
	_sound_manager.call("set_ambience", &"sector_02")
	if ambience_b != null:
		_check(
			ambience_b.stream == ambience_tracks.get(&"sector_02"),
			"repetir ambiência ativa preserva o stream"
		)
		_check(
			is_equal_approx(ambience_b.volume_db, 0.0),
			"repetir ambiência ativa preserva o volume"
		)

	# ID desconhecido desliga a camada de ambiência sem erro.
	_sound_manager.call("set_ambience", &"setor_inexistente")
	_check(_sound_manager.get("_ambience_active") == -1, "ambiência desconhecida desliga a camada")


## Confere o stream de passos exportado pelo AudioComponent e o bus do player 3D
## na cena do Player, sem depender de inicializar o personagem inteiro.
func _check_player_scene() -> void:
	var packed := load("res://scenes/player/player.tscn") as PackedScene
	_check(packed != null, "player.tscn carrega")

	if packed == null:
		return

	var player := packed.instantiate()
	var audio_component := player.get_node_or_null("Components/AudioComponent")
	var footstep_player := player.get_node_or_null("Components/FootstepPlayer") as AudioStreamPlayer3D

	_check(audio_component != null, "AudioComponent existe")
	_check(footstep_player != null, "FootstepPlayer existe")

	if audio_component != null:
		var footstep_stream: AudioStream = audio_component.get("footstep_stream")
		_check(footstep_stream != null, "AudioComponent tem stream de passos")

		audio_component.call("on_initialized")
		_check(
			footstep_player != null and footstep_player.stream == footstep_stream,
			"AudioComponent injeta o stream no FootstepPlayer"
		)

	if footstep_player != null:
		_check(footstep_player.bus == &"SFX", "FootstepPlayer no bus SFX")

	player.free()


## Confere que o listener 3D do jogo é a câmera do Player, e não um
## AudioListener3D fixo no mapa. Um listener fixo faria todo som posicional ser
## ouvido a partir da origem, sem seguir o jogador nem girar com a câmera.
func _check_game_listener() -> void:
	var packed := load("res://scenes/main/game.tscn") as PackedScene
	_check(packed != null, "game.tscn carrega")

	if packed == null:
		return

	var game := packed.instantiate()
	_check(
		_find_audio_listener(game) == null,
		"game.tscn não sobrepõe o listener 3D com AudioListener3D fixo"
	)

	var camera := game.get_node_or_null("Player/CameraRig/Camera3D") as Camera3D
	_check(camera != null, "game.tscn tem a câmera do Player")
	_check(camera != null and camera.current, "câmera do Player é o listener 3D")
	game.free()


## Procura um AudioListener3D em qualquer ponto da árvore instanciada.
func _find_audio_listener(node: Node) -> AudioListener3D:
	if node is AudioListener3D:
		return node as AudioListener3D

	for child in node.get_children():
		var found := _find_audio_listener(child)

		if found != null:
			return found

	return null


## Para o playback antes de sair para não deixar playbacks/streams vivos no
## desligamento do SceneTree.
func _stop_audio() -> void:
	_sound_manager.call("stop_music")
	_sound_manager.call("set_ambience", &"")

	var ui_player := _sound_manager.get_node_or_null("UIPlayer") as AudioStreamPlayer

	if ui_player != null:
		ui_player.stop()
		ui_player.stream = null


## Registra o resultado; falhas usam push_error para aparecerem no log do runner.
func _check(condition: bool, message: String) -> void:
	if condition:
		print("OK: ", message)
		return

	_failed = true
	push_error("FAIL: " + message)
