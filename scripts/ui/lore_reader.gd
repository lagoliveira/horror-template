class_name LoreReader
extends Control
## Leitor de lore com fila de desbloqueios (ADR-0006).
##
## Recebe LoreEntry do ItemManager e renderiza título/corpo. Não lê arquivos e
## não altera o estado global diretamente: pausa/retoma via GameManager com o
## motivo &"lore". Vários unlocks no mesmo frame entram em fila; o jogo só
## retoma quando o último é fechado. Escuta EventBus.lore_unlocked para abrir
## automaticamente, se configurado.


const PAUSE_LORE: StringName = &"lore"
const CLOSE_GUARD_MSEC: int = 150

## Abre o leitor automaticamente quando um lore é desbloqueado. Se false, o
## leitor só abre por chamada explícita a open().
@export var auto_open_on_unlock: bool = true

@onready var title_label: Label = get_node_or_null("%TitleLabel") as Label
@onready var body_label: RichTextLabel = get_node_or_null("%BodyLabel") as RichTextLabel
@onready var hint_label: Label = get_node_or_null("%HintLabel") as Label
@onready var narration_player: AudioStreamPlayer = get_node_or_null("NarrationPlayer") as AudioStreamPlayer


var _queue: Array[StringName] = []
var _was_running: bool = false
var _opened_at_msec: int = 0
var _current_lore: LoreEntry


## Garante que o leitor continue processando com a árvore pausada, começa oculto
## e passa a escutar desbloqueios de lore e mudanças de legenda.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	EventBus.lore_unlocked.connect(_on_lore_unlocked)
	SettingsManager.changed.connect(_on_settings_changed)


## Desconecta sinais e interrompe a narração ao sair da árvore.
func _exit_tree() -> void:
	if EventBus.lore_unlocked.is_connected(_on_lore_unlocked):
		EventBus.lore_unlocked.disconnect(_on_lore_unlocked)

	if SettingsManager.changed.is_connected(_on_settings_changed):
		SettingsManager.changed.disconnect(_on_settings_changed)

	if narration_player != null:
		narration_player.stop()


## Fecha o leitor com ui_cancel ou interact quando visível, consumindo o evento
## para não vazar para outros sistemas de input. Ignora os primeiros 150 ms para
## evitar que o mesmo E que coletou o item feche a leitura imediatamente.
func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return

	if Time.get_ticks_msec() - _opened_at_msec < CLOSE_GUARD_MSEC:
		return

	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"interact"):
		close()
		get_viewport().set_input_as_handled()


## Enfileira um lore para leitura. Se o leitor já está aberto, o novo texto é
## exibido quando o atual for fechado e o contador de restantes é atualizado.
## Fora de RUNNING (ou de uma pausa de lore), registra warning e não abre.
func open(lore_id: StringName) -> void:
	if not _can_open():
		push_warning("LoreReader não pode abrir no estado %s." % GameManager.get_state())
		return

	_queue.append(lore_id)

	if not visible:
		_open_next()
	else:
		_update_hint()


## Fecha o texto atual. Se há mais itens na fila, exibe o próximo sem retomar o
## jogo; no último, oculta o leitor e retoma via GameManager.
func close() -> void:
	if not visible:
		return

	_current_lore = null

	if not _queue.is_empty():
		_open_next()
		return

	_finish_close()


## Aceita abertura em RUNNING ou em uma pausa causada pelo próprio leitor.
func _can_open() -> bool:
	var state: StringName = GameManager.get_state()

	if state == &"RUNNING":
		return true

	return state == &"PAUSED" and GameManager.get_pause_reason() == PAUSE_LORE


## Consome a fila até encontrar um lore válido. Entradas desconhecidas geram
## warning e são puladas; fila vazia encerra o leitor.
func _open_next() -> void:
	while not _queue.is_empty():
		var lore_id: StringName = _queue.pop_front()
		var lore_entry: LoreEntry = ItemManager.get_lore_entry(lore_id)

		if lore_entry == null:
			push_warning("Lore desconhecido: %s" % lore_id)
			continue

		_show_entry(lore_entry)
		return

	_finish_close()


## Renderiza a entrada e, na primeira abertura, pausa o jogo com motivo &"lore".
## Aberturas seguintes mantêm a pausa e apenas trocam o conteúdo.
func _show_entry(lore_entry: LoreEntry) -> void:
	var was_visible: bool = visible

	_current_lore = lore_entry
	title_label.text = tr(lore_entry.title)
	body_label.text = tr(lore_entry.body)
	_refresh_caption_visibility()
	_update_hint()
	_start_narration(lore_entry)

	if not was_visible:
		if GameManager.get_state() == &"RUNNING":
			_was_running = true
			GameManager.pause_game(PAUSE_LORE)
		else:
			_was_running = GameManager.get_pause_reason() == PAUSE_LORE

	visible = true
	_opened_at_msec = Time.get_ticks_msec()


## Mostra a transcrição do lore. Se a entrada tem narração em áudio e o jogador
## desligou as legendas, o corpo é ocultado; lore só-texto continua visível.
func _refresh_caption_visibility() -> void:
	if _current_lore == null:
		return

	body_label.visible = (
		_current_lore.audio == null or SettingsManager.subtitles_enabled
	)


## Toca a narração quando o recurso tem áudio; para a anterior antes de trocar.
func _start_narration(lore_entry: LoreEntry) -> void:
	if narration_player == null:
		return

	narration_player.stop()
	narration_player.stream = lore_entry.audio

	if lore_entry.audio != null:
		narration_player.play()


## Para a narração ao fechar o leitor e libera o stream (evita playback vivo).
func _stop_narration() -> void:
	if narration_player == null:
		return

	narration_player.stop()
	narration_player.stream = null


## Reaplica a visibilidade da legenda se o jogador mudar a opção com o leitor
## aberto (o sinal `changed` também é emitido por volumes e teclas).
func _on_settings_changed() -> void:
	if not visible or _current_lore == null:
		return

	title_label.text = tr(_current_lore.title)
	body_label.text = tr(_current_lore.body)
	_refresh_caption_visibility()
	_update_hint()


## Atualiza o texto de fechamento, incluindo quantos lore ainda restam na fila
## e um aviso quando a narração está sem legenda.
func _update_hint() -> void:
	var hint: String = tr("LORE_CLOSE_HINT")

	if _current_lore != null and _current_lore.audio != null and not body_label.visible:
		hint = tr("LORE_NARRATION_PREFIX") + " " + hint

	if not _queue.is_empty():
		hint += " — " + (tr("LORE_REMAINING") % _queue.size())

	hint_label.text = hint


## Oculta o leitor e retoma o jogo apenas se foi ele quem pausou. Se um ending
## ficou pendente, o GameManager o dispara durante resume_game().
func _finish_close() -> void:
	_current_lore = null
	_stop_narration()
	visible = false

	if _was_running:
		_was_running = false
		GameManager.resume_game()


## Reage a EventBus.lore_unlocked, enfileirando o texto quando o auto-open está
## ativo.
func _on_lore_unlocked(lore_id: StringName) -> void:
	if auto_open_on_unlock:
		open(lore_id)
