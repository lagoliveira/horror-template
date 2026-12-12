extends Node
## Estado global e transições de alto nível (ADR-0003, ADR-0004, ADR-0005).
##
## Dono exclusivo da máquina BOOT/MENU/RUNNING/PAUSED/GAME_OVER/ENDING e das
## transições de cena de alto nível. Não toca áudio, não guarda lore e não
## carrega setores: setores pertencem ao LevelManager e o corpus de lore ao
## ItemManager. A progressão de endings é avaliada consultando o ItemManager.
##
## Pausa: o motivo (menu ou lore) é registrado para que a UI saiba qual
## sobreposição mostrar. Endings avaliados durante uma pausa ficam pendentes e
## são disparados quando o jogo retoma, evitando perder a progressão. Uma reação
## ambiental pode pedir uma espera antes do ending automático (hold_next_ending)
## para que a mudança no mundo seja percebida; endings explícitos não esperam.
## Toda mudança de estado é comunicada via EventBus.game_state_changed.


const STATE_BOOT: StringName = &"BOOT"
const STATE_MENU: StringName = &"MENU"
const STATE_RUNNING: StringName = &"RUNNING"
const STATE_PAUSED: StringName = &"PAUSED"
const STATE_GAME_OVER: StringName = &"GAME_OVER"
const STATE_ENDING: StringName = &"ENDING"

const PAUSE_MENU: StringName = &"menu"
const PAUSE_LORE: StringName = &"lore"

const GAME_SCENE: String = "res://scenes/main/game.tscn"
const MENU_SCENE: String = "res://scenes/ui/main_menu.tscn"


var _state: StringName = STATE_BOOT
var _pause_reason: StringName = &""
var _pending_ending_id: StringName = &""
## Espera solicitada por uma reação ambiental antes de exibir o ending pendente.
## Ver SignatureMoment: a passagem abre e a luz falha antes do desfecho.
var _ending_hold_seconds: float = 0.0
## Geração da espera de ending. Incrementada ao agendar ou invalidar; a corrotina
## de espera só dispara se a geração capturada continuar atual. Sem isso, um
## restart/morte durante a espera faria o ending vazar para a sessão nova.
var _ending_epoch: int = 0


func _ready() -> void:
	# processa mesmo com a árvore pausada, para poder retomar o jogo.
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.pause_requested.connect(_on_pause_requested)
	EventBus.resume_requested.connect(resume_game)
	# Deferido: o LoreReader reage ao mesmo sinal e pausa antes da avaliação.
	EventBus.lore_unlocked.connect(_on_lore_unlocked, CONNECT_DEFERRED)


## Inicia uma nova sessão. A partir de PAUSED/GAME_OVER/ENDING na cena de jogo,
## recarrega game.tscn para limpar o estado da sessão. A partir de MENU/BOOT,
## carrega a cena de jogo. Chamadas redundantes em RUNNING são no-op. Quando
## game.tscn é executada diretamente (F6), current_scene ainda é null durante o
## _ready; nesse caso não recarrega, apenas inicializa a sessão.
func start_new_game() -> void:
	var game_scene_current: bool = _is_game_scene_current()
	var direct_game_boot: bool = (
		_state == STATE_BOOT
		and get_tree().current_scene == null
	)
	var should_reload: bool = game_scene_current and (
		_state == STATE_PAUSED
		or _state == STATE_GAME_OVER
		or _state == STATE_ENDING
	)

	ItemManager.reset_session()
	_pending_ending_id = &""
	_pause_reason = &""
	_reset_ending_hold()
	get_tree().paused = false
	_set_state(STATE_RUNNING)

	if direct_game_boot or (game_scene_current and not should_reload):
		return

	if not ResourceLoader.exists(GAME_SCENE):
		push_error("Cena principal não encontrada: %s" % GAME_SCENE)
		return

	get_tree().change_scene_to_file(GAME_SCENE)


## Entra no estado MENU sem trocar de cena. Usado pelo MainMenu no boot e por
## go_to_menu() antes de carregar a cena de menu.
func enter_menu_state() -> void:
	get_tree().paused = false
	_pending_ending_id = &""
	_pause_reason = &""
	_reset_ending_hold()
	_set_state(STATE_MENU)


## Volta ao menu: entra em MENU, despausa a árvore, libera o mouse e carrega
## menu.tscn se ele ainda não for a cena atual.
func go_to_menu() -> void:
	enter_menu_state()

	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if _is_menu_scene_current():
		return

	if not ResourceLoader.exists(MENU_SCENE):
		push_warning("Cena de menu ainda não existe: %s" % MENU_SCENE)
		return

	get_tree().change_scene_to_file(MENU_SCENE)


## Pausa o jogo apenas a partir de RUNNING. O motivo diferencia a pausa do menu
## (&"menu") da pausa do leitor de lore (&"lore"), permitindo que a UI escolha a
## sobreposição correta.
func pause_game(reason: StringName = PAUSE_MENU) -> void:
	if _state != STATE_RUNNING:
		return

	_pause_reason = reason
	get_tree().paused = true

	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_set_state(STATE_PAUSED)


## Retoma o jogo apenas a partir de PAUSED. Se um ending foi avaliado durante a
## pausa, ele é disparado agora, depois que a UI de leitura já foi fechada.
func resume_game() -> void:
	if _state != STATE_PAUSED:
		return

	get_tree().paused = false
	_pause_reason = &""
	_set_state(STATE_RUNNING)

	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if not _pending_ending_id.is_empty():
		var ending_id: StringName = _pending_ending_id
		_pending_ending_id = &""
		_request_ending(ending_id)


## Pede que o próximo ending automático aguarde uma reação ambiental (por
## exemplo, a passagem que se abre no segundo item). A espera é consumida na
## primeira avaliação pendente e não bloqueia endings explícitos por gatilho.
func hold_next_ending(seconds: float) -> void:
	_ending_hold_seconds = maxf(_ending_hold_seconds, maxf(0.0, seconds))


## Dispara ou agenda um ending automático, respeitando a espera solicitada.
func _request_ending(ending_id: StringName) -> void:
	if ending_id.is_empty():
		return

	if _ending_hold_seconds <= 0.0:
		trigger_ending(ending_id)
		return

	var hold_seconds: float = _ending_hold_seconds
	_ending_hold_seconds = 0.0
	_ending_epoch += 1
	_trigger_ending_after(hold_seconds, ending_id, _ending_epoch)


## Invalida qualquer espera agendada e zera o pedido. Chamado ao iniciar sessão,
## voltar ao menu, morrer ou encerrar; impede que um ending de uma sessão antiga
## apareça na sessão nova.
func _reset_ending_hold() -> void:
	_ending_hold_seconds = 0.0
	_ending_epoch += 1


## Aguarda a reação terminar antes de exibir o ending. Se o jogador pausar
## durante a espera, o ending volta a ficar pendente para o próximo resume.
func _trigger_ending_after(
	seconds: float,
	ending_id: StringName,
	epoch: int,
) -> void:
	await get_tree().create_timer(seconds).timeout

	if epoch != _ending_epoch:
		return

	if _state == STATE_RUNNING:
		trigger_ending(ending_id)
		return

	if _state == STATE_PAUSED and _pending_ending_id.is_empty():
		_pending_ending_id = ending_id


## Única entrada de game over (ADR-0004). Só é válido em RUNNING; a guarda de
## estado torna a chamada idempotente. Libera o mouse, entra em GAME_OVER e
## emite EventBus.player_died(cause). A UI/sequência de morte assume depois.
func trigger_game_over(cause: StringName) -> void:
	if _state != STATE_RUNNING:
		return

	_pending_ending_id = &""
	_pause_reason = &""
	_reset_ending_hold()
	get_tree().paused = false
	_set_state(STATE_GAME_OVER)

	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	EventBus.player_died.emit(cause)


## Única entrada de ending (ADR-0004). Só é válido em RUNNING; a guarda de estado
## torna a chamada idempotente. Libera o mouse, entra em ENDING e emite
## EventBus.ending_requested(ending_id). A UI/sequência de ending assume depois.
func trigger_ending(ending_id: StringName) -> void:
	if _state != STATE_RUNNING:
		return

	_pending_ending_id = &""
	_pause_reason = &""
	_reset_ending_hold()
	get_tree().paused = false
	_set_state(STATE_ENDING)

	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	EventBus.ending_requested.emit(ending_id)


## Retorna o estado global atual (uma das constantes STATE_*).
func get_state() -> StringName:
	return _state


## Retorna o motivo da pausa atual: &"menu", &"lore" ou vazio fora de PAUSED.
func get_pause_reason() -> StringName:
	return _pause_reason


## Converte a intenção de pausa do gameplay em pausa de menu.
func _on_pause_requested() -> void:
	pause_game(PAUSE_MENU)


## Reage ao desbloqueio de lore e avalia a progressão de endings consultando o
## ItemManager. Deferido para rodar depois que o LoreReader abriu e pausou. Se o
## jogo estiver em RUNNING, dispara o ending; se estiver em PAUSED, guarda como
## pendente para disparar em resume_game(). Não duplica o estado de lore.
func _on_lore_unlocked(_lore_id: StringName) -> void:
	var ready_endings: Array[StringName] = ItemManager.get_ready_ending_ids()

	if ready_endings.is_empty():
		return

	var ending_id: StringName = ready_endings[0]

	if _state == STATE_RUNNING:
		_request_ending(ending_id)
	elif _state == STATE_PAUSED and _pending_ending_id.is_empty():
		_pending_ending_id = ending_id


## Retorna true quando a cena atual é a cena de jogo (game.tscn).
func _is_game_scene_current() -> bool:
	var current_scene: Node = get_tree().current_scene

	return (
		current_scene != null
		and current_scene.scene_file_path == GAME_SCENE
	)


## Retorna true quando a cena atual é a cena de menu (main_menu.tscn).
func _is_menu_scene_current() -> bool:
	var current_scene: Node = get_tree().current_scene

	return (
		current_scene != null
		and current_scene.scene_file_path == MENU_SCENE
	)


## Troca o estado e emite EventBus.game_state_changed somente quando o estado
## realmente muda, evitando sinais redundantes.
func _set_state(new_state: StringName) -> void:
	if _state == new_state:
		return

	var previous: StringName = _state
	_state = new_state
	EventBus.game_state_changed.emit(previous, _state)
