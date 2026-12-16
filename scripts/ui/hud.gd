extends Control
## Minimal template HUD.
##
## Displays the crosshair, interaction prompt, item toast, sound captions, and
## status panel.
## Only reads ItemManager/LevelManager and listens to EventBus; does not change
## global state, does not read input directly, and does not intercept gameplay clicks.


@onready var crosshair: ColorRect = get_node_or_null("%Crosshair") as ColorRect
@onready var interaction_prompt: Label = get_node_or_null("%InteractionPrompt") as Label
@onready var toast_panel: PanelContainer = get_node_or_null("%ToastPanel") as PanelContainer
@onready var toast_label: Label = get_node_or_null("%ToastLabel") as Label
@onready var toast_timer: Timer = get_node_or_null("%ToastTimer") as Timer
@onready var status_panel: PanelContainer = get_node_or_null("%StatusPanel") as PanelContainer
@onready var items_label: Label = get_node_or_null("%ItemsLabel") as Label
@onready var lore_label: Label = get_node_or_null("%LoreLabel") as Label
@onready var sector_label: Label = get_node_or_null("%SectorLabel") as Label
@onready var controls_hint: Label = get_node_or_null("%ControlsHint") as Label
@onready var caption_panel: PanelContainer = get_node_or_null("%CaptionPanel") as PanelContainer
@onready var caption_label: Label = get_node_or_null("%CaptionLabel") as Label
@onready var caption_timer: Timer = get_node_or_null("%CaptionTimer") as Timer

## Last focused target; allows rebuilding the prompt when the language changes.
var _last_target: Node
## Sound caption queue: one at a time, in the order the events play.
var _caption_queue: Array[Dictionary] = []
## Key of the visible caption; allows re-translating when the language changes.
var _caption_key: StringName = &""


## Connects signals, configures the mouse filter, and syncs with the current state.
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	EventBus.interaction_focus_changed.connect(_on_interaction_focus_changed)
	EventBus.item_collected.connect(_on_item_collected)
	EventBus.status_requested.connect(_on_status_requested)
	EventBus.game_state_changed.connect(_on_game_state_changed)
	EventBus.caption_requested.connect(_on_caption_requested)
	SettingsManager.changed.connect(_on_settings_changed)

	toast_timer.timeout.connect(_on_toast_timeout)
	caption_timer.timeout.connect(_on_caption_timeout)
	_on_game_state_changed(&"", GameManager.get_state())


## Disconnects signals when leaving the tree to avoid dangling connections.
func _exit_tree() -> void:
	if EventBus.interaction_focus_changed.is_connected(_on_interaction_focus_changed):
		EventBus.interaction_focus_changed.disconnect(_on_interaction_focus_changed)

	if EventBus.item_collected.is_connected(_on_item_collected):
		EventBus.item_collected.disconnect(_on_item_collected)

	if EventBus.status_requested.is_connected(_on_status_requested):
		EventBus.status_requested.disconnect(_on_status_requested)

	if EventBus.game_state_changed.is_connected(_on_game_state_changed):
		EventBus.game_state_changed.disconnect(_on_game_state_changed)

	if EventBus.caption_requested.is_connected(_on_caption_requested):
		EventBus.caption_requested.disconnect(_on_caption_requested)

	if SettingsManager.changed.is_connected(_on_settings_changed):
		SettingsManager.changed.disconnect(_on_settings_changed)


## Shows the HUD only in RUNNING and clears overlays when leaving gameplay.
func _on_game_state_changed(_previous: StringName, current: StringName) -> void:
	var running: bool = current == &"RUNNING"

	visible = running

	if not running:
		_clear_captions()
		return

	crosshair.visible = true
	controls_hint.visible = true
	interaction_prompt.visible = false
	status_panel.visible = false
	toast_panel.visible = false


## Updates the contextual prompt when the interaction target changes.
func _on_interaction_focus_changed(target: Node) -> void:
	if not visible:
		return

	_last_target = target

	if target == null:
		interaction_prompt.visible = false
		return

	var text: String = _resolve_prompt(target)

	if text.is_empty():
		interaction_prompt.visible = false
		return

	interaction_prompt.text = text
	interaction_prompt.visible = true


## Displays a short toast with the collected item's name.
func _on_item_collected(item_id: StringName) -> void:
	if not visible:
		return

	var definition: ItemDefinition = ItemManager.get_item(item_id)
	var display_name: String = String(item_id)

	if definition != null and not definition.display_name.is_empty():
		display_name = tr(definition.display_name)

	toast_label.text = tr("HUD_ITEM_COLLECTED") % display_name
	toast_panel.visible = true
	toast_timer.start()


## Toggles the status panel, updating the counters when opening.
func _on_status_requested() -> void:
	if not visible:
		return

	if status_panel.visible:
		status_panel.visible = false
		return

	_refresh_status()
	status_panel.visible = true


## Fills the item/lore counters and the current sector.
func _refresh_status() -> void:
	items_label.text = tr("HUD_ITEMS") % [
		ItemManager.get_collected_item_count(),
		ItemManager.get_registered_item_count(),
	]
	lore_label.text = tr("HUD_LORE") % [
		ItemManager.get_unlocked_lore_count(),
		ItemManager.get_registered_lore_count(),
	]
	sector_label.text = tr("HUD_SECTOR") % _get_sector_label()


## Returns the display name of the current sector or an em dash when unavailable.
func _get_sector_label() -> String:
	var level_manager: LevelManager = (
		get_tree().get_first_node_in_group(&"level_manager") as LevelManager
	)

	if level_manager == null:
		return "—"

	var sector_id: StringName = level_manager.get_current_sector_id()

	if sector_id.is_empty():
		return "—"

	var display_name: String = level_manager.get_current_sector_display_name()

	if not display_name.is_empty():
		return tr(display_name)

	return String(sector_id)


## Builds the prompt text from the target. Automatic doors show no
## prompt; targets with interact_hold ask for "Hold". The verb comes from the optional
## interaction_prompt property, with a generic fallback.
func _resolve_prompt(target: Node) -> String:
	var requires_value: Variant = target.get(&"requires_interaction")

	if requires_value is bool:
		var requires_interaction: bool = requires_value as bool

		if not requires_interaction:
			return ""

	var prompt: String = ""
	var prompt_value: Variant = target.get(&"interaction_prompt")

	if prompt_value is String:
		prompt = prompt_value as String
	elif prompt_value is StringName:
		prompt = String(prompt_value)

	if prompt.is_empty():
		prompt = tr("HUD_PROMPT_INTERACT")
	else:
		prompt = tr(prompt)

	if target.has_method(&"interact_hold"):
		return tr("HUD_PROMPT_HOLD") % prompt

	return tr("HUD_PROMPT_ACTION") % prompt


## Reapplies code-built texts when preferences or language change.
func _on_settings_changed() -> void:
	if status_panel.visible:
		_refresh_status()

	if interaction_prompt.visible and is_instance_valid(_last_target):
		var text: String = _resolve_prompt(_last_target)
		interaction_prompt.text = text
		interaction_prompt.visible = not text.is_empty()

	if not SettingsManager.sound_captions_enabled:
		_clear_captions()
	elif caption_panel.visible and not _caption_key.is_empty():
		caption_label.text = tr(String(_caption_key))


## Queues non-verbal sound captions; respects the preference and displays one
## at a time, in event order.
func _on_caption_requested(caption_key: StringName, duration: float) -> void:
	if (
		not visible
		or not SettingsManager.sound_captions_enabled
		or caption_key.is_empty()
	):
		return

	_caption_queue.append({
		"key": caption_key,
		"duration": maxf(0.8, duration),
	})

	if not caption_panel.visible:
		_show_next_caption()


## Switches the visible caption or ends the queue when there are no more events.
func _show_next_caption() -> void:
	if _caption_queue.is_empty():
		caption_panel.visible = false
		_caption_key = &""
		return

	var entry: Dictionary = _caption_queue.pop_front()
	_caption_key = StringName(entry["key"])
	caption_label.text = tr(String(_caption_key))
	caption_panel.visible = true
	caption_timer.start(float(entry["duration"]))


## Advances the queue when the reading time for the current caption ends.
func _on_caption_timeout() -> void:
	_show_next_caption()


## Clears the queue and hides the caption when leaving gameplay or disabling the option.
func _clear_captions() -> void:
	_caption_queue.clear()
	_caption_key = &""
	caption_timer.stop()
	caption_panel.visible = false


## Hides the toast when the timer expires.
func _on_toast_timeout() -> void:
	toast_panel.visible = false
