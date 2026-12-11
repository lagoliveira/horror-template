class_name AudioComponent
extends Component
## Sons do passo atrelados ao movimento (ADR-0003).
##
## O SoundManager cuida de UI e música; este componente cuida do áudio do
## personagem. Consome context.movement_velocity/is_grounded em vez de recalcular
## movimento. Sem stream atribuído, o componente permanece silencioso.


## Player de passos na cena; se ausente, um AudioStreamPlayer3D é criado em
## runtime no bus SFX.
@export var footstep_player_path: NodePath
## Intervalo base entre passos (segundos), modulado pela velocidade.
@export var step_interval: float = 0.45
## Velocidade horizontal mínima para emitir passos.
@export var min_speed: float = 0.5
## Stream do passo. Atribuído no Player; se nulo, o componente fica silencioso.
@export var footstep_stream: AudioStream

@export_group("Variação de passos")
## Variantes de passo andando; vazio usa os placeholders CC0 do template.
@export var walk_variants: Array[AudioStream] = []
## Variantes de passo correndo; vazio usa os placeholders CC0 do template.
@export var run_variants: Array[AudioStream] = []
## Velocidade horizontal (unidades/s) a partir da qual usa as variantes de corrida.
@export var run_speed_threshold: float = 4.0
## Jitter de pitch por passo, em fração (0,04 = ±4%).
@export_range(0.0, 0.2, 0.005) var pitch_jitter: float = 0.04


const DEFAULT_WALK_PATHS: Array[String] = [
	"res://assets/audio/sfx/footstep.wav",
	"res://assets/audio/sfx/footstep_walk_02.wav",
	"res://assets/audio/sfx/footstep_walk_03.wav",
]
const DEFAULT_RUN_PATHS: Array[String] = [
	"res://assets/audio/sfx/footstep_run_01.wav",
	"res://assets/audio/sfx/footstep_run_02.wav",
]


var _footstep_player: AudioStreamPlayer3D
var _step_timer: float = 0.0
var _walk_variants: Array[AudioStream] = []
var _run_variants: Array[AudioStream] = []
var _variant_index: int = 0


func component_id() -> StringName:
	return &"Audio"


## Resolve o player de passos; se não houver, cria um no bus SFX para não
## depender da cena. O stream é opcional e pode ser atribuído depois.
func on_initialized() -> void:
	_footstep_player = get_node_or_null(footstep_player_path) as AudioStreamPlayer3D

	if _footstep_player == null:
		_footstep_player = AudioStreamPlayer3D.new()
		_footstep_player.name = "FootstepPlayer"
		_footstep_player.bus = &"SFX"
		add_child(_footstep_player)

	# O stream pode vir da cena (player.tscn); não sobrescreve um stream já
	# configurado diretamente no player.
	if _footstep_player.stream == null and footstep_stream != null:
		_footstep_player.stream = footstep_stream

	_load_variants()


## Carrega as variantes de passo: usa os arrays exportados quando preenchidos e,
## caso contrário, os placeholders CC0 do template. Ausências são ignoradas para
## não derrubar o componente em instalações parciais.
func _load_variants() -> void:
	_walk_variants.clear()
	_run_variants.clear()

	if walk_variants.is_empty():
		_append_loaded(DEFAULT_WALK_PATHS, _walk_variants)
	else:
		_append_non_null(walk_variants, _walk_variants)

	if run_variants.is_empty():
		_append_loaded(DEFAULT_RUN_PATHS, _run_variants)
	else:
		_append_non_null(run_variants, _run_variants)


## Carrega os caminhos existentes para o pool de destino.
func _append_loaded(paths: Array[String], target: Array[AudioStream]) -> void:
	for path in paths:
		var stream := load(path) as AudioStream

		if stream != null:
			target.append(stream)


## Copia streams não nulos de um array exportado para o pool interno.
func _append_non_null(source: Array[AudioStream], target: Array[AudioStream]) -> void:
	for stream in source:
		if stream != null:
			target.append(stream)


## Emite passos com base na velocidade horizontal e no contato com o chão.
## Zera o timer quando parado ou no ar; toca apenas se houver stream. O intervalo
## diminui com o aumento da velocidade, dentro de uma faixa limitada.
func update_from_context(delta: float) -> void:
	if not is_initialized or _footstep_player == null:
		return

	if not context.is_grounded:
		_step_timer = 0.0
		return

	var horizontal_velocity := Vector2(
		context.movement_velocity.x,
		context.movement_velocity.z
	)
	var speed := horizontal_velocity.length()

	if speed < min_speed:
		_step_timer = 0.0
		return

	_step_timer -= delta

	if _step_timer > 0.0:
		return

	var speed_factor := clampf(speed / 3.0, 0.75, 1.5)
	_step_timer = step_interval / speed_factor

	var stream := _pick_step_stream(speed)

	if stream == null:
		return

	_footstep_player.stream = stream
	_footstep_player.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	_footstep_player.play()


## Escolhe a variante em round-robin conforme a velocidade: corrida acima do
## limiar, caminhada abaixo. Sem variantes, mantém o stream base da cena.
func _pick_step_stream(speed: float) -> AudioStream:
	var pool: Array[AudioStream] = _walk_variants

	if speed >= run_speed_threshold and not _run_variants.is_empty():
		pool = _run_variants

	if pool.is_empty():
		return footstep_stream

	_variant_index = (_variant_index + 1) % pool.size()

	return pool[_variant_index]
