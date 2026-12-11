class_name LevelManager
extends Node
## Carrega e descarrega setores sem recriar o Player (ADR-0005).
##
## Só troca de setor em RUNNING. O estado global chega via EventBus; o
## GameManager não referencia este nó diretamente. É o composition root do fluxo
## de setores: valida/registra SectorData, carrega a cena de forma assíncrona,
## descarrega o setor anterior e reposiciona o Player no spawn.


const STATE_RUNNING: StringName = &"RUNNING"
const DEFAULT_SPAWN: StringName = &"default"


@export_group("Referências")
## Node3D que recebe a instância do setor atual.
@export var level_container_path: NodePath
## Player persistente, reposicionado a cada troca (nunca recriado).
@export var player_path: NodePath
## Node3D de fallback para posicionar o Player quando o spawn do setor falta.
@export var player_spawn_path: NodePath

@export_group("Setores")
## Lista de SectorData registrada no _ready(). Recursos de outro tipo são
## ignorados silenciosamente.
@export var sectors: Array[Resource] = []


var _sectors: Dictionary[StringName, SectorData] = {}

var _level_container: Node3D
var _player: Node3D
var _player_spawn: Node3D

var _current_sector: Node3D
var _current_sector_id: StringName = &""
var _current_spawn_id: StringName = &""
var _visited_sectors: Array[StringName] = []

# último estado global conhecido, usado como guarda de request_sector_change.
var _game_state: StringName = &""
# evita trocas concorrentes enquanto um carregamento assíncrono está em curso.
var _is_loading: bool = false


## Entra no grupo "level_manager", resolve referências, registra os setores e
## passa a escutar mudanças de estado global.
func _ready() -> void:
	add_to_group(&"level_manager")
	_resolve_nodes()

	for sector in sectors:
		if sector is SectorData:
			register_sector(sector)

	_game_state = GameManager.get_state()
	EventBus.game_state_changed.connect(_on_game_state_changed)


## Sai do grupo e desconecta o sinal, evitando conexão pendurada em recarga.
func _exit_tree() -> void:
	remove_from_group(&"level_manager")

	if EventBus.game_state_changed.is_connected(_on_game_state_changed):
		EventBus.game_state_changed.disconnect(_on_game_state_changed)


## Tenta registrar um setor sem emitir erro. Retorna true quando o setor é
## válido e o id ainda não existe; false para dados nulos/inválidos ou duplicata.
## Usado por testes de regressão e por chamadores que tratam a falha localmente.
func try_register_sector(data: SectorData) -> bool:
	if data == null or not data.is_valid():
		return false

	if _sectors.has(data.id):
		return false

	_sectors[data.id] = data
	return true


## Registra um setor pelo id. Recusa dados nulos/inválidos e ids duplicados,
## registrando erro em vez de sobrescrever silenciosamente.
func register_sector(data: SectorData) -> void:
	if try_register_sector(data):
		return

	if data == null or not data.is_valid():
		push_error("SectorData inválido não pode ser registrado.")
		return

	push_error("Setor duplicado: %s" % data.id)


## Solicita a troca para um setor/spawn. Recusa fora de RUNNING, com troca já em
## andamento ou setor desconhecido, registrando aviso/erro. Em sucesso, inicia o
## carregamento assíncrono (não bloqueia a thread principal).
func request_sector_change(sector_id: StringName, spawn_id: StringName) -> void:
	if _game_state != STATE_RUNNING:
		push_warning("Troca de setor recusada fora de RUNNING: %s" % _game_state)
		return

	if _is_loading:
		push_warning("Já existe uma troca de setor em andamento.")
		return

	var data := _sectors.get(sector_id) as SectorData

	if data == null:
		push_error("Setor desconhecido: %s" % sector_id)
		return

	_is_loading = true
	_load_sector_async(data, spawn_id)


## Retorna o ID do setor atual (vazio antes do primeiro carregamento).
func get_current_sector_id() -> StringName:
	return _current_sector_id


## Retorna o nome exibível do setor atual (vazio antes do primeiro load).
func get_current_sector_display_name() -> String:
	var data := _sectors.get(_current_sector_id) as SectorData

	if data == null:
		return ""

	return data.display_name


## Retorna o ID do spawn usado na última troca.
func get_current_spawn_id() -> StringName:
	return _current_spawn_id


## Retorna uma cópia do histórico de setores visitados nesta sessão.
func get_visited_sectors() -> Array[StringName]:
	return _visited_sectors.duplicate()


## Retorna true enquanto uma troca de setor assíncrona está em andamento.
func is_loading() -> bool:
	return _is_loading


## Resolve LevelContainer, Player e PlayerSpawn a partir dos paths exportados.
## Container/Player ausentes são erro; PlayerSpawn ausente é apenas warning.
func _resolve_nodes() -> void:
	_level_container = get_node_or_null(level_container_path) as Node3D
	_player = get_node_or_null(player_path) as Node3D
	_player_spawn = get_node_or_null(player_spawn_path) as Node3D

	if _level_container == null:
		push_error("LevelManager precisa de um LevelContainer.")
	if _player == null:
		push_error("LevelManager precisa do Player.")
	if _player_spawn == null:
		push_warning("LevelManager sem PlayerSpawn; usando a origem como fallback.")


## Carrega a cena do setor em thread separada, aguardando por frames até concluir.
## Em qualquer erro, limpa _is_loading e mantém o setor atual intacto (não deixa
## o jogo em estado quebrado).
func _load_sector_async(data: SectorData, spawn_id: StringName) -> void:
	var scene_path := data.scene.resource_path
	var request_error := ResourceLoader.load_threaded_request(scene_path)

	if request_error != OK:
		push_error("Falha ao solicitar o setor %s (erro %d)." % [data.id, request_error])
		_is_loading = false
		return

	var status := ResourceLoader.load_threaded_get_status(scene_path)

	while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
		status = ResourceLoader.load_threaded_get_status(scene_path)

	if status != ResourceLoader.THREAD_LOAD_LOADED:
		push_error("Falha ao carregar o setor %s (status %d)." % [data.id, status])
		_is_loading = false
		return

	var packed := ResourceLoader.load_threaded_get(scene_path) as PackedScene

	if packed == null:
		push_error("Setor %s não é uma PackedScene válida." % data.id)
		_is_loading = false
		return

	_apply_sector(packed, data, spawn_id)
	_is_loading = false


## Descarrega o setor anterior, instancia o novo, atualiza o histórico, reposiciona
## o Player e publica música/setor. Falha ao instanciar mantém o setor atual.
func _apply_sector(packed: PackedScene, data: SectorData, spawn_id: StringName) -> void:
	if _current_sector != null and is_instance_valid(_current_sector):
		_current_sector.queue_free()

	_current_sector = packed.instantiate() as Node3D

	if _current_sector == null:
		push_error("Falha ao instanciar o setor %s." % data.id)
		return

	_level_container.add_child(_current_sector)

	_current_sector_id = data.id
	_current_spawn_id = spawn_id

	if not _visited_sectors.has(data.id):
		_visited_sectors.append(data.id)

	_move_player_to_spawn(data, spawn_id)

	if not data.music_context.is_empty():
		EventBus.music_context_changed.emit(data.music_context)

	EventBus.sector_changed.emit(data.id)


## Move o Player para o spawn solicitado, caindo para o primeiro spawn do setor
## e, por fim, para o PlayerSpawn da cena. Não mexe na rotação do Player.
func _move_player_to_spawn(data: SectorData, spawn_id: StringName) -> void:
	if _player == null:
		return

	var target_position := Vector3.ZERO
	var has_position := false

	if data.spawn_points.has(spawn_id):
		target_position = _read_spawn_position(data.spawn_points[spawn_id])
		has_position = true
	elif not data.spawn_points.is_empty():
		target_position = _read_spawn_position(data.spawn_points.values()[0])
		has_position = true

	if not has_position and _player_spawn != null:
		target_position = _player_spawn.global_position

	_player.global_position = target_position


## Interpreta um spawn que pode ser Vector3 explícito ou Node3D. Valores
## inesperados geram warning e caem para a origem.
func _read_spawn_position(value: Variant) -> Vector3:
	if value is Vector3:
		return value

	if value is Node3D:
		return (value as Node3D).global_position

	push_warning("Spawn point inválido; usando a origem.")
	return Vector3.ZERO


## Mantém o último estado global conhecido para a guarda de troca de setor.
func _on_game_state_changed(_previous: StringName, current: StringName) -> void:
	_game_state = current
