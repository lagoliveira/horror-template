extends Node
## UI, música, SFX globais, ambiência e roteamento de buses (ADR-0003).
##
## Reage ao EventBus e não mantém cópia do estado global nem decide transições.
## Sons de gameplay posicionais (passos) pertencem ao AudioComponent; aqui ficam
## apenas camadas não posicionais: UI, música, stingers e ambiência por setor.
##
## Ambiência: cada setor tem um loop próprio, tocado por dois players com
## crossfade curto. A troca é disparada por EventBus.sector_changed, sem editar
## cenas nem adicionar sinais. O primeiro setor carregado da sessão estabelece a
## base e não toca som de porta; trocas seguintes tocam gate_transition.
##
## Encerramento: o mixer precisa de pelo menos um frame para descartar os
## playbacks. Por isso o fechamento da janela é interceptado, o áudio é parado e
## o quit é adiado por dois frames. `--quit-after` do motor ignora esse gancho
## (encerramento forçado), então esse caminho específico ainda pode reportar o
## playback vivo; o fechamento normal do jogo fica limpo.


## Mapa sound_id -> stream dos efeitos de UI. IDs ausentes são ignorados.
@export var ui_sounds: Dictionary[StringName, AudioStream] = {}
## Mapa context_id -> stream das trilhas (menu, gameplay, game_over, ending).
@export var music_tracks: Dictionary[StringName, AudioStream] = {}
## Mapa sound_id -> stream dos one-shots globais (foco, item, porta, stinger).
@export var sfx_sounds: Dictionary[StringName, AudioStream] = {}
## Mapa ambience_id -> stream dos loops de ambiente por setor/menu.
@export var ambience_tracks: Dictionary[StringName, AudioStream] = {}

## Placeholders CC0 gerados por tools/generate_audio_placeholders.py. Preenchem
## os dicionários quando o autoload é instanciado como script (exports vazios) e
## podem ser sobrescritos por quem registrar streams manualmente.
const DEFAULT_UI_SOUND_PATHS: Dictionary = {
	&"ui_confirm": "res://assets/audio/ui/ui_confirm.wav",
	&"ui_cancel": "res://assets/audio/ui/ui_cancel.wav",
	&"ui_pause": "res://assets/audio/ui/ui_pause.wav",
	&"ui_resume": "res://assets/audio/ui/ui_resume.wav",
}
const DEFAULT_MUSIC_PATHS: Dictionary = {
	&"menu": "res://assets/audio/music/menu_loop.wav",
	&"gameplay": "res://assets/audio/music/gameplay_loop.wav",
	&"game_over": "res://assets/audio/music/game_over.wav",
	&"ending": "res://assets/audio/music/ending.wav",
}
const DEFAULT_SFX_PATHS: Dictionary = {
	&"interaction_focus": "res://assets/audio/sfx/interaction_focus.wav",
	&"item_pickup": "res://assets/audio/sfx/sfx_item_evidence_01.wav",
	&"gate_transition": "res://assets/audio/sfx/gate_transition.wav",
	&"death_stinger": "res://assets/audio/sfx/death_stinger.wav",
	&"ending_stinger": "res://assets/audio/sfx/ending_stinger.wav",
}
const DEFAULT_AMBIENCE_PATHS: Dictionary = {
	&"menu": "res://assets/audio/ambience/menu_ambience.wav",
	&"sector_01": "res://assets/audio/ambience/sector_01_ambience.wav",
	&"sector_02": "res://assets/audio/ambience/sector_02_ambience.wav",
}
## Setores que possuem ambiência própria; IDs desconhecidos silenciam a camada.
const SECTOR_AMBIENCE: Dictionary = {
	&"sector_01": &"sector_01",
	&"sector_02": &"sector_02",
}

const SFX_VOICE_COUNT: int = 4
const AMBIENCE_FADE_SECONDS: float = 0.8
## Corte rápido quando o momento assinatura desliga a ambiência (ID vazio).
## O crossfade entre setores continua usando AMBIENCE_FADE_SECONDS.
const AMBIENCE_CUT_SECONDS: float = 0.2
const MUSIC_DUCK_ATTACK_SECONDS: float = 0.15
const MUSIC_DUCK_RELEASE_SECONDS: float = 0.35
const FOCUS_DEBOUNCE_MSEC: int = 120
const SILENT_DB: float = -60.0


var _music_player: AudioStreamPlayer
var _ui_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_voice: int = 0
var _ambience_players: Array[AudioStreamPlayer] = []
## Índice do player de ambiência atualmente audível (-1 = nenhum).
var _ambience_active: int = -1
var _ambience_tween: Tween
var _ambience_id: StringName = &""
var _current_sector: StringName = &""
var _has_sector: bool = false
## Duck temporário da música (momento assinatura). Guarda o volume de retorno.
var _music_duck_tween: Tween
var _music_duck_restore_db: float = 0.0
var _music_ducked: bool = false
## Motivo da pausa atual, preservado até o resume para escolher o som de UI.
var _pause_reason_audio: StringName = &""
## Debounce do foco de interação: evita spam quando o raycast oscila.
var _last_focus_msec: int = -FOCUS_DEBOUNCE_MSEC
var _last_focus_instance: int = 0
## Headless usa o driver Dummy: iniciar playback ali não produz som e deixa
## streams vivos no teardown. O roteamento continua sendo exercitado.
var _headless: bool = false
## Impede reentrância do encerramento gracioso.
var _shutting_down: bool = false


func _ready() -> void:
	# Música, SFX e ambiência continuam durante a pausa (a árvore pausa o
	# gameplay, mas menus e leitor de lore ainda emitem ui_sound_requested).
	process_mode = Node.PROCESS_MODE_ALWAYS
	_headless = DisplayServer.get_name() == "headless"

	if not _headless:
		# Assume o fechamento da janela para parar o áudio alguns frames antes do
		# quit; sem isso o mixer não tem tempo de descartar os playbacks e o
		# recurso fica "still in use" no teardown.
		get_tree().auto_accept_quit = false

	# Autoload é um script, não uma cena: os exports começam vazios. Carrega os
	# placeholders antes de conectar sinais para que o primeiro MENU/RUNNING já
	# encontre as trilhas registradas.
	_load_default_streams()

	# Players internos, criados em runtime e roteados para seus buses.
	_music_player = _create_player(&"MusicPlayer", &"Music")
	_ui_player = _create_player(&"UIPlayer", &"UI")

	for index in SFX_VOICE_COUNT:
		_sfx_players.append(
			_create_player(StringName("SfxPlayer%d" % (index + 1)), &"SFX")
		)

	# Dois players para crossfade: nunca cortam o loop anterior no ataque.
	_ambience_players.append(_create_player(&"AmbiencePlayerA", &"Ambience"))
	_ambience_players.append(_create_player(&"AmbiencePlayerB", &"Ambience"))

	_connect_events()


## Cria um AudioStreamPlayer não posicional no bus indicado, processando mesmo
## com a árvore pausada.
func _create_player(node_name: StringName, bus: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = node_name
	player.bus = bus
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(player)
	return player


## Liga todos os sinais consumidos por este autoload. Nenhum sinal novo é
## criado: o SoundManager apenas reage ao que o EventBus já publica.
func _connect_events() -> void:
	EventBus.game_state_changed.connect(_on_game_state_changed)
	EventBus.music_context_changed.connect(set_music_context)
	EventBus.ambience_requested.connect(set_ambience)
	EventBus.ui_sound_requested.connect(play_ui)
	EventBus.interaction_focus_changed.connect(_on_interaction_focus_changed)
	EventBus.item_collected.connect(_on_item_collected)
	EventBus.player_died.connect(_on_player_died)
	EventBus.ending_requested.connect(_on_ending_requested)
	EventBus.sector_changed.connect(_on_sector_changed)


## Completa os dicionários com os placeholders padrão sem sobrescrever entradas
## já definidas. Um arquivo ausente é erro de instalação do template: registra
## erro com o caminho para facilitar o diagnóstico.
func _load_default_streams() -> void:
	_load_streams_into(ui_sounds, DEFAULT_UI_SOUND_PATHS, "Stream de UI")
	_load_streams_into(music_tracks, DEFAULT_MUSIC_PATHS, "Trilha musical")
	_load_streams_into(sfx_sounds, DEFAULT_SFX_PATHS, "SFX global")
	_load_streams_into(ambience_tracks, DEFAULT_AMBIENCE_PATHS, "Ambiência")


## Carrega os caminhos default em target, preservando entradas já registradas.
func _load_streams_into(
	target: Dictionary,
	defaults: Dictionary,
	label: String,
) -> void:
	for sound_id: StringName in defaults:
		if target.has(sound_id):
			continue

		var path: String = defaults[sound_id]
		var stream := load(path) as AudioStream

		if stream == null:
			push_error("%s ausente: %s" % [label, path])
			continue

		target[sound_id] = stream


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_request_graceful_quit()


## Solicita encerramento gracioso (usado pelo botão Sair do menu). Para o áudio
## e deixa o mixer descartar os playbacks antes do quit; sem isso o último stream
## pode aparecer como "still in use" no teardown.
func request_quit() -> void:
	_request_graceful_quit()


## Para todo o áudio, deixa o mixer descartar os playbacks por dois frames e só
## então encerra. Ignorado quando o quit não veio de fechamento de janela.
func _request_graceful_quit() -> void:
	if _shutting_down:
		return

	_shutting_down = true
	_shutdown_audio()

	if _headless:
		get_tree().quit()
		return

	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit()


## Libera players e streams ao encerrar a árvore. Em headless o playback já não
## é iniciado; ainda assim, limpar referências mantém o teardown previsível.
func _exit_tree() -> void:
	_shutdown_audio()


## Encerramento idempotente: mata o crossfade, para todos os players, solta os
## streams e esvazia os dicionários para não manter recursos vivos até o fim.
func _shutdown_audio() -> void:
	if _ambience_tween != null and _ambience_tween.is_valid():
		_ambience_tween.kill()

	_ambience_tween = null
	_ambience_active = -1

	stop_music_duck()
	_stop_player(_music_player)
	_stop_player(_ui_player)

	for player in _sfx_players:
		_stop_player(player)

	for player in _ambience_players:
		_stop_player(player)

	ui_sounds.clear()
	music_tracks.clear()
	sfx_sounds.clear()
	ambience_tracks.clear()


## Para o player, solta o stream e restaura o volume, aceitando player nulo.
func _stop_player(player: AudioStreamPlayer) -> void:
	if player == null or not is_instance_valid(player):
		return

	player.stop()
	player.stream = null
	player.volume_db = 0.0


## Toca o efeito de UI associado a sound_id. IDs sem stream registrado são
## ignorados silenciosamente.
func play_ui(sound_id: StringName) -> void:
	if _shutting_down or _ui_player == null:
		return

	var stream: AudioStream = ui_sounds.get(sound_id)

	if stream == null:
		return

	_ui_player.stream = stream

	if not _headless:
		_ui_player.play()


## Toca um one-shot global no bus SFX usando um pool round-robin. O pool evita
## que um stinger corte um som de porta ou de coleta ainda em andamento.
func play_sfx(sound_id: StringName) -> void:
	if _shutting_down or _sfx_players.is_empty():
		return

	var stream: AudioStream = sfx_sounds.get(sound_id)

	if stream == null:
		return

	var player: AudioStreamPlayer = _sfx_players[_sfx_voice]
	_sfx_voice = (_sfx_voice + 1) % _sfx_players.size()
	player.stop()
	player.stream = stream

	if not _headless:
		player.play()


## Troca a trilha para o contexto dado. Se o contexto não tem trilha, para a
## música; se a mesma trilha já está tocando, não reinicia.
func set_music_context(context: StringName) -> void:
	var stream: AudioStream = music_tracks.get(context)

	if stream == null:
		stop_music()
		return

	if _music_player.stream == stream and (_headless or _music_player.playing):
		return

	_music_player.stream = stream

	if not _headless:
		_music_player.play()


## Para a música atual e limpa o stream para liberar a referência.
func stop_music() -> void:
	if _music_player == null:
		return

	_music_player.stop()
	_music_player.stream = null


## Abaixa a música por duck_db durante seconds e devolve ao volume anterior.
## Usado pelo momento assinatura para abrir espaço ao corte de ambiência e ao
## sub. Um novo duck reinicia a janela a partir do volume original, não do
## volume já abaixado.
func duck_music(duck_db: float = -10.0, seconds: float = 2.8) -> void:
	if _music_player == null or not is_instance_valid(_music_player):
		return

	if not _music_ducked:
		_music_duck_restore_db = _music_player.volume_db
		_music_ducked = true

	if _music_duck_tween != null and _music_duck_tween.is_valid():
		_music_duck_tween.kill()

	_music_duck_tween = null

	var hold_seconds: float = maxf(
		0.0,
		seconds - MUSIC_DUCK_ATTACK_SECONDS - MUSIC_DUCK_RELEASE_SECONDS,
	)
	var target_db: float = _music_duck_restore_db + minf(0.0, duck_db)

	_music_duck_tween = create_tween()
	_music_duck_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_music_duck_tween.tween_property(
		_music_player,
		"volume_db",
		target_db,
		MUSIC_DUCK_ATTACK_SECONDS,
	)
	_music_duck_tween.tween_interval(hold_seconds)
	_music_duck_tween.tween_property(
		_music_player,
		"volume_db",
		_music_duck_restore_db,
		MUSIC_DUCK_RELEASE_SECONDS,
	)
	_music_duck_tween.tween_callback(_finish_music_duck)


## Conclui o duck sem matar o tween que já restaurou o volume.
func _finish_music_duck() -> void:
	_music_duck_tween = null
	_music_ducked = false


## Cancela o duck e devolve a música ao volume anterior imediatamente.
func stop_music_duck() -> void:
	if _music_duck_tween != null and _music_duck_tween.is_valid():
		_music_duck_tween.kill()

	_music_duck_tween = null

	if _music_ducked and _music_player != null and is_instance_valid(_music_player):
		_music_player.volume_db = _music_duck_restore_db

	_music_ducked = false


## Troca a ambiência com crossfade curto. ID desconhecido ou vazio desliga a
## camada. Repetir o mesmo ID não reinicia o loop.
func set_ambience(ambience_id: StringName, fade_seconds: float = AMBIENCE_FADE_SECONDS) -> void:
	if _shutting_down or _ambience_players.size() < 2:
		return

	if ambience_id == _ambience_id and _ambience_active >= 0:
		return

	if _ambience_tween != null and _ambience_tween.is_valid():
		_ambience_tween.kill()

	_ambience_tween = null

	var stream: AudioStream = ambience_tracks.get(ambience_id)

	if stream == null:
		# O momento assinatura pede ID vazio para "cortar" a sala; um fade de
		# 0,8 s soaria como suck-out, não como buraco. Demais usos mantêm o fade.
		var effective_fade: float = fade_seconds

		if ambience_id.is_empty():
			effective_fade = minf(maxf(fade_seconds, 0.0), AMBIENCE_CUT_SECONDS)

		_fade_out_ambience(effective_fade)
		return

	var previous_index: int = _ambience_active
	var next_index: int = 0 if previous_index != 0 else 1
	var next_player: AudioStreamPlayer = _ambience_players[next_index]
	var previous_player: AudioStreamPlayer = null

	if previous_index >= 0:
		previous_player = _ambience_players[previous_index]

	_ambience_id = ambience_id
	_ambience_active = next_index
	next_player.stop()
	next_player.stream = stream
	next_player.volume_db = SILENT_DB

	if not _headless:
		next_player.play()

	if _headless or fade_seconds <= 0.0:
		next_player.volume_db = 0.0
		_stop_ambience_player(previous_player)
		return

	_ambience_tween = create_tween()
	_ambience_tween.set_parallel(true)
	_ambience_tween.tween_property(next_player, "volume_db", 0.0, fade_seconds)

	if previous_player != null:
		_ambience_tween.tween_property(
			previous_player, "volume_db", SILENT_DB, fade_seconds
		)
		_ambience_tween.chain().tween_callback(
			_stop_ambience_player.bind(previous_player)
		)


## Desliga a camada de ambiência com fade; usada ao voltar ao menu, morrer ou
## alcançar um ending (a música assume o primeiro plano).
func _fade_out_ambience(fade_seconds: float) -> void:
	_ambience_id = &""

	if _ambience_active < 0:
		return

	var player: AudioStreamPlayer = _ambience_players[_ambience_active]

	# Um crossfade em andamento pode ter deixado o player inativo ainda soando;
	# ele é cortado agora para não sobreviver ao fade-out.
	for index in _ambience_players.size():
		if index != _ambience_active:
			_stop_ambience_player(_ambience_players[index])

	if _headless or fade_seconds <= 0.0:
		_stop_ambience_player(player)
		_ambience_active = -1
		return

	_ambience_tween = create_tween()
	_ambience_tween.tween_property(player, "volume_db", SILENT_DB, fade_seconds)
	_ambience_tween.tween_callback(_finish_fade_out.bind(player))


## Conclui o fade-out: libera o player e marca a camada como inativa apenas se
## ele ainda for o ativo (um set_ambience durante o fade pode ter trocado isso).
func _finish_fade_out(player: AudioStreamPlayer) -> void:
	_stop_ambience_player(player)

	if _ambience_active >= 0 and _ambience_players[_ambience_active] == player:
		_ambience_active = -1


## Zera e libera um player de ambiência para reutilização no próximo crossfade.
func _stop_ambience_player(player: AudioStreamPlayer) -> void:
	if player == null or not is_instance_valid(player):
		return

	player.stop()
	player.stream = null
	player.volume_db = 0.0


## Foco de interação: tick curto e debounced. Foco perdido (target nulo) não
## toca nada; oscilações do raycast dentro da janela são ignoradas.
func _on_interaction_focus_changed(target: Node) -> void:
	if target == null:
		return

	var now := Time.get_ticks_msec()

	if now - _last_focus_msec < FOCUS_DEBOUNCE_MSEC:
		return

	if now == _last_focus_msec and target.get_instance_id() == _last_focus_instance:
		return

	_last_focus_msec = now
	_last_focus_instance = target.get_instance_id()
	play_sfx(&"interaction_focus")


func _on_item_collected(_item_id: StringName) -> void:
	play_sfx(&"item_pickup")


func _on_player_died(_cause: StringName) -> void:
	play_sfx(&"death_stinger")


func _on_ending_requested(_ending_id: StringName) -> void:
	play_sfx(&"ending_stinger")


## Setor carregado: primeira carga da sessão apenas estabelece a ambiência;
## trocas seguintes tocam a transição de porta e cruzam o loop do novo setor.
func _on_sector_changed(sector_id: StringName) -> void:
	if not _is_gameplay_state():
		return

	var previous_sector: StringName = _current_sector
	var first_sector: bool = not _has_sector

	_current_sector = sector_id
	_has_sector = true

	if not first_sector and previous_sector != sector_id:
		play_sfx(&"gate_transition")

	var ambience_id: StringName = &""

	if SECTOR_AMBIENCE.has(sector_id):
		ambience_id = SECTOR_AMBIENCE[sector_id]

	if ambience_id.is_empty():
		_fade_out_ambience(AMBIENCE_FADE_SECONDS)
		return

	set_ambience(ambience_id)


## Retorna true quando o estado global permite áudio de gameplay.
func _is_gameplay_state() -> bool:
	var game_manager := get_node_or_null("/root/GameManager")

	if game_manager == null:
		return true

	var state: StringName = game_manager.call("get_state")

	return state == &"RUNNING" or state == &"PAUSED"


## Lê o motivo da pausa atual no GameManager: &"menu", &"lore" ou vazio.
func _get_pause_reason() -> StringName:
	var game_manager := get_node_or_null("/root/GameManager")

	if game_manager == null:
		return &"menu"

	return StringName(game_manager.call("get_pause_reason"))


## Mapeia o estado global para trilha, ambiência e sons de pausa/retomada.
## PAUSED mantém a trilha de gameplay; qualquer estado não listado cai em menu.
func _on_game_state_changed(previous: StringName, current: StringName) -> void:
	match current:
		&"RUNNING", &"PAUSED":
			set_music_context(&"gameplay")
		&"GAME_OVER":
			set_music_context(&"game_over")
		&"ENDING":
			set_music_context(&"ending")
		_:
			set_music_context(&"menu")

	match current:
		&"MENU", &"BOOT":
			_has_sector = false
			_current_sector = &""
			set_ambience(&"menu")
		&"GAME_OVER", &"ENDING":
			# A música assume; o próximo setor carregado vira a nova base.
			_has_sector = false
			_current_sector = &""
			_fade_out_ambience(AMBIENCE_FADE_SECONDS)
		&"RUNNING":
			# Sem setor ainda: o menu continua soando até sector_changed fazer o
			# crossfade direto para o ambiente do setor inicial.
			pass
		&"PAUSED":
			pass

	if previous == &"RUNNING" and current == &"PAUSED":
		_pause_reason_audio = _get_pause_reason()

		if _pause_reason_audio == &"menu":
			play_ui(&"ui_pause")
	elif previous == &"PAUSED" and current == &"RUNNING":
		# Fechar o leitor de lore não deve disparar um blip de menu no t=0 do
		# momento assinatura; a retomada do menu mantém o som.
		if _pause_reason_audio != &"lore":
			play_ui(&"ui_resume")

		_pause_reason_audio = &""
	elif current in [&"MENU", &"BOOT", &"GAME_OVER", &"ENDING"]:
		_pause_reason_audio = &""
