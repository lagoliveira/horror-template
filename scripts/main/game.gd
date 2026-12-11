extends Node
## Composition root de game.tscn (ADR-0005).
##
## Inicia a sessão, garante o estado RUNNING e pede ao LevelManager o setor
## inicial. Não conhece setores nem conteúdo de jogo: apenas orquestra a entrada.
## Não cria o Player nem carrega setores diretamente (isso é do LevelManager).


const INITIAL_SECTOR: StringName = &"sector_01"
const INITIAL_SPAWN: StringName = &"default"
const RELEASE_SMOKE_ARG := "--release-smoke"


@onready var level_manager: LevelManager = get_node_or_null("LevelManager") as LevelManager


## Garante que a sessão está em RUNNING (quando a cena é aberta diretamente) e
## solicita o setor inicial. Ao vir do menu, start_new_game() já resetou a sessão
## e deixou o estado em RUNNING. Sem LevelManager, registra erro e não carrega.
func _ready() -> void:
	if GameManager.get_state() != &"RUNNING":
		GameManager.start_new_game()

	if GameManager.get_state() != &"RUNNING":
		return

	if level_manager == null:
		push_error("game.tscn precisa de um LevelManager.")
		return

	level_manager.request_sector_change(INITIAL_SECTOR, INITIAL_SPAWN)

	if _is_release_smoke():
		_run_release_smoke()


## Retorna true quando o binário foi iniciado com `-- --release-smoke`.
func _is_release_smoke() -> bool:
	return OS.get_cmdline_user_args().has(RELEASE_SMOKE_ARG)


## Validação de release: aguarda o setor inicial e encerra com marcador estável.
func _run_release_smoke() -> void:
	if ProjectSettings.has_setting("autoload/_mcp_game_helper") \
		or get_tree().root.get_node_or_null("_mcp_game_helper") != null:
		push_error("RELEASE_SMOKE_FAILED: _mcp_game_helper presente no binário.")
		get_tree().quit(1)
		return

	for _i in 600:
		await get_tree().process_frame

		if level_manager == null:
			break

		if level_manager.is_loading():
			continue

		if level_manager.get_current_sector_id() == INITIAL_SECTOR:
			print("RELEASE_SMOKE_OK: ", INITIAL_SECTOR)
			get_tree().quit(0)
			return

	push_error("RELEASE_SMOKE_FAILED: setor inicial não carregou.")
	get_tree().quit(1)
