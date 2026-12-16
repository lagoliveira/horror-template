class_name LoreReader
extends Control
## Lore reader with an unlock queue (ADR-0006).
##
## Receives LoreEntry from ItemManager and renders title/body. Does not read files and
## does not change global state directly: pauses/resumes via GameManager with the
## reason &"lore". Multiple unlocks in the same frame are queued; the game only
## resumes when the last one is closed. Listens to EventBus.lore_unlocked to open
## automatically, if configured.


const PAUSE_LORE: StringName = &"lore"
const CLOSE_GUARD_MSEC: int = 150

## Opens the reader automatically when lore is unlocked. If false, the
## reader only opens via an explicit call to open().
@export var auto_open_on_unlock: bool = true

@onready var title_label: Label = get_node_or_null("%TitleLabel") as Label
@onready var body_label: RichTextLabel = get_node_or_null("%BodyLabel") as RichTextLabel
@onready var hint_label: Label = get_node_or_null("%HintLabel") as Label
@onready var narration_player: AudioStreamPlayer = get_node_or_null("NarrationPlayer") as AudioStreamPlayer


var _queue: Array[StringName] = []
var _was_running: bool = false
var _opened_at_msec: int = 0
var _current_lore: LoreEntry


## Ensures the reader keeps processing with the tree paused, starts hidden,
## and starts listening for lore unlocks and caption changes.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	EventBus.lore_unlocked.connect(_on_lore_unlocked)
	SettingsManager.changed.connect(_on_settings_changed)


## Disconnects signals and stops narration when leaving the tree.
func _exit_tree() -> void:
	if EventBus.lore_unlocked.is_connected(_on_lore_unlocked):
		EventBus.lore_unlocked.disconnect(_on_lore_unlocked)

	if SettingsManager.changed.is_connected(_on_settings_changed):
		SettingsManager.changed.disconnect(_on_settings_changed)

	if narration_player != null:
		narration_player.stop()


## Closes the reader with ui_cancel or interact when visible, consuming the event
## so it does not leak to other input systems. Ignores the first 150 ms to
## prevent the same E that collected the item from closing the reading immediately.
func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return

	if Time.get_ticks_msec() - _opened_at_msec < CLOSE_GUARD_MSEC:
		return

	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"interact"):
		close()
		get_viewport().set_input_as_handled()


## Queues lore for reading. If the reader is already open, the new text is
## shown when the current one is closed and the remaining counter is updated.
## Outside RUNNING (or a lore pause), logs a warning and does not open.
func open(lore_id: StringName) -> void:
	if not _can_open():
		push_warning("LoreReader cannot open in state %s." % GameManager.get_state())
		return

	_queue.append(lore_id)

	if not visible:
		_open_next()
	else:
		_update_hint()


## Closes the current text. If there are more items in the queue, displays the next one without resuming
## the game; on the last one, hides the reader and resumes via GameManager.
func close() -> void:
	if not visible:
		return

	_current_lore = null

	if not _queue.is_empty():
		_open_next()
		return

	_finish_close()


## Accepts opening in RUNNING or in a pause caused by the reader itself.
func _can_open() -> bool:
	var state: StringName = GameManager.get_state()

	if state == &"RUNNING":
		return true

	return state == &"PAUSED" and GameManager.get_pause_reason() == PAUSE_LORE


## Consumes the queue until it finds a valid lore entry. Unknown entries log a
## warning and are skipped; an empty queue ends the reader.
func _open_next() -> void:
	while not _queue.is_empty():
		var lore_id: StringName = _queue.pop_front()
		var lore_entry: LoreEntry = ItemManager.get_lore_entry(lore_id)

		if lore_entry == null:
			push_warning("Unknown lore: %s" % lore_id)
			continue

		_show_entry(lore_entry)
		return

	_finish_close()


## Renders the entry and, on the first opening, pauses the game with reason &"lore".
## Subsequent openings keep the pause and only swap the content.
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


## Shows the lore transcript. If the entry has audio narration and the player
## disabled captions, the body is hidden; text-only lore remains visible.
func _refresh_caption_visibility() -> void:
	if _current_lore == null:
		return

	body_label.visible = (
		_current_lore.audio == null or SettingsManager.subtitles_enabled
	)


## Plays narration when the resource has audio; stops the previous one before switching.
func _start_narration(lore_entry: LoreEntry) -> void:
	if narration_player == null:
		return

	narration_player.stop()
	narration_player.stream = lore_entry.audio

	if lore_entry.audio != null:
		narration_player.play()


## Stops narration when closing the reader and releases the stream (avoids live playback).
func _stop_narration() -> void:
	if narration_player == null:
		return

	narration_player.stop()
	narration_player.stream = null


## Reapplies caption visibility if the player changes the option with the reader
## open (the `changed` signal is also emitted by volume and key changes).
func _on_settings_changed() -> void:
	if not visible or _current_lore == null:
		return

	title_label.text = tr(_current_lore.title)
	body_label.text = tr(_current_lore.body)
	_refresh_caption_visibility()
	_update_hint()


## Updates the close hint text, including how many lore entries remain in the queue
## and a notice when narration has no captions.
func _update_hint() -> void:
	var hint: String = tr("LORE_CLOSE_HINT")

	if _current_lore != null and _current_lore.audio != null and not body_label.visible:
		hint = tr("LORE_NARRATION_PREFIX") + " " + hint

	if not _queue.is_empty():
		hint += " — " + (tr("LORE_REMAINING") % _queue.size())

	hint_label.text = hint


## Hides the reader and resumes the game only if it was the one that paused it. If an ending
## is pending, GameManager triggers it during resume_game().
func _finish_close() -> void:
	_current_lore = null
	_stop_narration()
	visible = false

	if _was_running:
		_was_running = false
		GameManager.resume_game()


## Reacts to EventBus.lore_unlocked, queueing the text when auto-open is
## active.
func _on_lore_unlocked(lore_id: StringName) -> void:
	if auto_open_on_unlock:
		open(lore_id)
