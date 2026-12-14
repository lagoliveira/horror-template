class_name SignatureMoment
extends Node
## Reação ambiental única ao completar uma condição de exploração (S1-21).
##
## Não bloqueia portas nem altera o fluxo de setores: quando o número de itens
## coletados atinge o limite, abre visualmente o painel da passagem, apaga a luz
## de corredor, silencia a ambiência e toca um som distante. O início é adiado
## até o jogo voltar a RUNNING, para que a reação aconteça à vista do jogador em
## vez de ficar atrás do leitor de lore.
##
## O estado final é reaplicado se o setor for recarregado com a condição já
## cumprida (por exemplo, ao voltar do setor 02), sem repetir áudio nem sinais.

## Quantidade de itens coletados que dispara o momento.
@export var required_item_count: int = 2
## Painel visual da passagem que desliza para abrir.
@export var door_panel_path: NodePath
## Deslocamento local aplicado ao painel ao abrir.
@export var door_open_offset: Vector3 = Vector3(2.0, 0.0, 0.0)
## Duração do deslizamento do painel.
@export var door_open_seconds: float = 1.2
## Luz de corredor que falha e apaga.
@export var light_path: NodePath
## Duração total da sequência de falha da luz.
@export var light_failure_seconds: float = 1.4
## Player posicional do som distante da passagem.
@export var distant_player_path: NodePath
## Player da falha elétrica do corredor (L3).
@export var light_failure_player_path: NodePath
## Camada não posicional de pressão: funciona com o jogador de costas.
@export var pressure_player_path: NodePath
## Segunda batida posicional, aos ~1,8 s, para recompensar quem vira.
@export var second_beat_player_path: NodePath
## Pulso não posicional curto que confirma a segunda batida de costas.
@export var second_pulse_player_path: NodePath
## Ambiência pedida ao SoundManager; vazio desliga a camada.
@export var ambience_id: StringName = &""
## Quanto o ending automático espera a reação terminar antes de aparecer. O QA
## de S1-21 mediu 2,4 s como curto para o jogador virar (~157°); 3,2 s mantém a
## porta/luz legíveis sem alongar demais o silêncio.
@export var ending_hold_seconds: float = 3.2
## Atraso da segunda batida dentro da janela do ending.
@export var second_beat_delay_seconds: float = 1.8
## Duck aplicado à música durante a janela; 0 desliga.
@export var music_duck_db: float = -10.0
## Duração total do duck (ataque + espera + retorno).
@export var music_duck_seconds: float = 2.8

## Chaves de legenda de som. O HUD traduz e enfileira uma por vez; o texto
## descreve o som, não o significado, para não estragar a leitura do jogador.
const CAPTION_OPEN_KEY: StringName = &"CAPTION_SIGNATURE_OPEN"
const CAPTION_SECOND_BEAT_KEY: StringName = &"CAPTION_SIGNATURE_SECOND_BEAT"
const CAPTION_OPEN_SECONDS: float = 2.0
const CAPTION_SECOND_BEAT_SECONDS: float = 1.4

var _armed: bool = false
var _triggered: bool = false
var _door_panel: Node3D
var _light: Light3D
var _distant_player: AudioStreamPlayer3D
var _light_failure_player: AudioStreamPlayer
var _pressure_player: AudioStreamPlayer
var _second_beat_player: AudioStreamPlayer3D
var _second_pulse_player: AudioStreamPlayer
var _door_start: Vector3
var _second_beat_tween: Tween
## Flags de diagnóstico para o smoke test; o playback real é omitido headless.
var _pressure_fired: bool = false
var _second_beat_fired: bool = false
var _light_failure_fired: bool = false


func _ready() -> void:
	# A árvore pausa quando o leitor de lore abre; o momento precisa continuar.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_door_panel = get_node_or_null(door_panel_path) as Node3D
	_light = get_node_or_null(light_path) as Light3D
	_distant_player = get_node_or_null(distant_player_path) as AudioStreamPlayer3D
	_light_failure_player = (
		get_node_or_null(light_failure_player_path) as AudioStreamPlayer
	)
	_pressure_player = get_node_or_null(pressure_player_path) as AudioStreamPlayer
	_second_beat_player = (
		get_node_or_null(second_beat_player_path) as AudioStreamPlayer3D
	)
	_second_pulse_player = (
		get_node_or_null(second_pulse_player_path) as AudioStreamPlayer
	)

	if _door_panel != null:
		_door_start = _door_panel.position

	EventBus.item_collected.connect(_on_item_collected)
	EventBus.game_state_changed.connect(_on_game_state_changed)

	if _is_condition_met():
		_triggered = true
		_apply_final_state()


## Desconecta os sinais globais ao sair da árvore (setor recarregado) e cancela
## a segunda batida/duck pendentes para não vazarem para a sessão nova.
func _exit_tree() -> void:
	if EventBus.item_collected.is_connected(_on_item_collected):
		EventBus.item_collected.disconnect(_on_item_collected)

	if EventBus.game_state_changed.is_connected(_on_game_state_changed):
		EventBus.game_state_changed.disconnect(_on_game_state_changed)

	if _second_beat_tween != null and _second_beat_tween.is_valid():
		_second_beat_tween.kill()

	_second_beat_tween = null

	if is_instance_valid(SoundManager):
		SoundManager.stop_music_duck()


## Arma a reação na coleta. O início efetivo é adiado porque a mesma coleta abre
## o leitor de lore e pausa a árvore no fim do frame. A espera do ending só é
## pedida quando há um ending automático pronto, evitando que ela vaze para um
## desfecho futuro sem relação com a reação.
func _on_item_collected(_item_id: StringName) -> void:
	if _armed or _triggered or not _is_condition_met():
		return

	_armed = true
	_arm_ending_hold.call_deferred()
	_start_if_running.call_deferred()


## Pede ao GameManager a espera do ending apenas se a progressão liberou um.
func _arm_ending_hold() -> void:
	if not _armed or _triggered:
		return

	if not ItemManager.get_ready_ending_ids().is_empty():
		GameManager.hold_next_ending(ending_hold_seconds)


## Inicia a reação quando o jogo está em RUNNING (coleta sem leitor de lore).
func _start_if_running() -> void:
	if not _armed or _triggered:
		return

	if GameManager.get_state() == &"RUNNING":
		_start()


## Retomada após o leitor de lore: o jogador vê a reação antes do ending.
func _on_game_state_changed(_previous: StringName, current: StringName) -> void:
	if not _armed or _triggered or current != &"RUNNING":
		return

	_start()


## Retorna true quando a sessão já coletou itens suficientes.
func _is_condition_met() -> bool:
	return ItemManager.get_collected_item_count() >= required_item_count


## Marca a reação como executada e dispara a resposta audiovisual única.
func _start() -> void:
	if _triggered:
		return

	_triggered = true
	_play_moment()


## Executa a resposta audiovisual única: pressão, porta, luz, ambiência e som
## distante; agenda a segunda batida para preencher a janela do ending.
func _play_moment() -> void:
	_play_pressure()
	_emit_caption(CAPTION_OPEN_KEY, CAPTION_OPEN_SECONDS)
	_duck_music()
	_open_door()
	_fail_light()
	EventBus.ambience_requested.emit(ambience_id)
	_play_if_audible(_distant_player)
	_schedule_second_beat()


## Toca a camada não posicional que funciona com o jogador de costas e pede o
## primeiro pulso de vibração (batida grave).
func _play_pressure() -> void:
	_pressure_fired = true
	_play_if_audible(_pressure_player)
	EventBus.haptic_requested.emit(0.20, 0.55, 0.40)


## Abaixa a música para o silêncio escuro não competir com o beat.
func _duck_music() -> void:
	if music_duck_db >= 0.0 or music_duck_seconds <= 0.0:
		return

	if is_instance_valid(SoundManager):
		SoundManager.duck_music(music_duck_db, music_duck_seconds)


## Agenda a segunda batida dentro da janela; o tween morre com o nó/setor.
func _schedule_second_beat() -> void:
	if second_beat_delay_seconds <= 0.0:
		_play_second_beat()
		return

	if _second_beat_tween != null and _second_beat_tween.is_valid():
		_second_beat_tween.kill()

	_second_beat_tween = create_tween()
	_second_beat_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_second_beat_tween.tween_interval(second_beat_delay_seconds)
	_second_beat_tween.tween_callback(_play_second_beat)


## Segunda batida: metal no corredor + pulso não posicional de confirmação.
func _play_second_beat() -> void:
	if not _triggered:
		return

	_second_beat_fired = true
	_play_if_audible(_second_beat_player)
	_play_if_audible(_second_pulse_player)
	_emit_caption(CAPTION_SECOND_BEAT_KEY, CAPTION_SECOND_BEAT_SECONDS)
	EventBus.haptic_requested.emit(0.15, 0.28, 0.22)


## Envia uma legenda de som para o HUD; a preferência é checada no HUD.
func _emit_caption(caption_key: StringName, duration: float) -> void:
	EventBus.caption_requested.emit(caption_key, duration)


## Inicia playback apenas em runtime com áudio real; headless só exercita a
## fiação para não deixar streams vivos no teardown.
func _play_if_audible(player: Node) -> void:
	if player == null or DisplayServer.get_name() == "headless":
		return

	if player is AudioStreamPlayer:
		(player as AudioStreamPlayer).play()
	elif player is AudioStreamPlayer3D:
		(player as AudioStreamPlayer3D).play()


## Desliza o painel da passagem para fora do vão.
func _open_door() -> void:
	if _door_panel == null:
		return

	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(
		_door_panel,
		"position",
		_door_start + door_open_offset,
		door_open_seconds
	)


## Pisca e apaga a luz do corredor. Se a luz usar LightFlicker, desliga o
## flicker procedural para o tween controlar a energia até o apagão.
func _fail_light() -> void:
	_light_failure_fired = true
	_play_if_audible(_light_failure_player)

	if _light == null:
		return

	if _light.get("enabled") != null:
		_light.set("enabled", false)

	var base_energy := _light.light_energy
	var flicker_total := maxf(0.2, light_failure_seconds - 0.25)
	var step := flicker_total / 6.0
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)

	for _i in 3:
		tween.tween_property(_light, "light_energy", base_energy * 0.12, step)
		tween.tween_property(_light, "light_energy", base_energy, step)

	tween.tween_property(_light, "light_energy", 0.0, 0.25)


## Aplica o estado final sem animação nem áudio (setor recarregado).
func _apply_final_state() -> void:
	if _door_panel != null:
		_door_panel.position = _door_start + door_open_offset

	if _light != null:
		if _light.get("enabled") != null:
			_light.set("enabled", false)

		_light.light_energy = 0.0
