extends Control
## Painel de opções reutilizável (S1-08, ampliado no S1-10).
##
## Instanciado no menu principal e na pausa. Organiza áudio, controles e
## acessibilidade em abas, lê e escreve em SettingsManager e não altera o estado
## do jogo. Processa com a árvore pausada para funcionar dentro do PauseMenu.
##
## Controles: clique em Teclado ou Gamepad e pressione a nova entrada; Esc
## cancela a captura. Navegação: setas/analógico ajustam sliders, ui_cancel
## fecha e o sinal `closed` devolve o foco ao dono.

signal closed

## Dispositivos de captura da aba Controles.
const CAPTURE_KEY := &"key"
const CAPTURE_JOYPAD := &"joypad"

## Sliders de volume: bus -> chave de tradução do rótulo.
const VOLUME_ROWS: Array[Dictionary] = [
	{"bus": &"Master", "label": "VOLUME_MASTER"},
	{"bus": &"Music", "label": "VOLUME_MUSIC"},
	{"bus": &"SFX", "label": "VOLUME_SFX"},
	{"bus": &"UI", "label": "VOLUME_UI"},
	{"bus": &"Ambience", "label": "VOLUME_AMBIENCE"},
]

## Ações remapeáveis expostas na aba Controles.
const ACTION_ROWS: Array[Dictionary] = [
	{"action": &"move_forward", "label": "ACTION_MOVE_FORWARD"},
	{"action": &"move_backward", "label": "ACTION_MOVE_BACKWARD"},
	{"action": &"move_left", "label": "ACTION_MOVE_LEFT"},
	{"action": &"move_right", "label": "ACTION_MOVE_RIGHT"},
	{"action": &"run", "label": "ACTION_RUN"},
	{"action": &"interact", "label": "ACTION_INTERACT"},
	{"action": &"flashlight", "label": "ACTION_FLASHLIGHT"},
	{"action": &"check_status", "label": "ACTION_STATUS"},
]

## Códigos do seletor de idioma, na ordem exibida. Vazio = automático.
const LANGUAGE_CODES: Array[String] = ["", "en", "pt_BR", "es"]
const LANGUAGE_KEYS: Array[String] = [
	"LANGUAGE_AUTO",
	"LANGUAGE_EN",
	"LANGUAGE_PT_BR",
	"LANGUAGE_ES",
]

## Ignora o evento que ativou o botão de remapeamento por este intervalo.
const CAPTURE_GUARD_MSEC := 120

@onready var _tabs: TabContainer = %Tabs
@onready var _audio_rows: VBoxContainer = %AudioRows
@onready var _controls_rows: VBoxContainer = %ControlsRows
@onready var _accessibility_rows: VBoxContainer = %AccessibilityRows
@onready var _reset_button: Button = %ResetButton
@onready var _back_button: Button = %BackButton
@onready var _language_option: OptionButton = %LanguageOption

var _volume_sliders: Dictionary[StringName, HSlider] = {}
var _volume_labels: Dictionary[StringName, Label] = {}
var _sensitivity_slider: HSlider
var _sensitivity_label: Label
var _fov_slider: HSlider
var _fov_label: Label
var _invert_check: CheckButton
var _text_scale_slider: HSlider
var _text_scale_label: Label
var _reduce_motion_check: CheckButton
var _subtitles_check: CheckButton
var _sound_captions_check: CheckButton
var _haptics_check: CheckButton
var _key_buttons: Dictionary[StringName, Button] = {}
var _joypad_buttons: Dictionary[StringName, Button] = {}

## Ação e dispositivo em captura; vazio quando não está remapeando.
var _capture_action: StringName = &""
var _capture_device: StringName = &""
var _capture_button: Button
var _capture_started_msec: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_controls()
	_setup_tabs()
	_setup_language_option()
	_reset_button.pressed.connect(_on_reset_pressed)
	_back_button.pressed.connect(close)
	_language_option.item_selected.connect(_on_language_selected)


## Define os títulos das abas (nomes de nó ficam em ASCII).
func _setup_tabs() -> void:
	_tabs.set_tab_title(0, tr("TAB_AUDIO"))
	_tabs.set_tab_title(1, tr("TAB_CONTROLS"))
	_tabs.set_tab_title(2, tr("TAB_ACCESSIBILITY"))


## Monta o seletor de idioma com os códigos suportados pelo SettingsManager.
func _setup_language_option() -> void:
	_language_option.clear()

	for key in LANGUAGE_KEYS:
		_language_option.add_item(tr(key))

	_sync_language_option()


## Reflete o idioma atual no seletor sem disparar item_selected.
func _sync_language_option() -> void:
	var index := LANGUAGE_CODES.find(SettingsManager.language)
	_language_option.select(index if index >= 0 else 0)


## Aplica o idioma escolhido, grava e reconstrói os textos criados em runtime.
func _on_language_selected(index: int) -> void:
	if index < 0 or index >= LANGUAGE_CODES.size():
		return

	SettingsManager.set_language(LANGUAGE_CODES[index])
	SettingsManager.save_settings()
	_refresh_localized_ui()


## Reaplica os textos de abas, seletor e linhas construídas por código depois
## que o locale muda. Labels estáticos são atualizados pelo próprio Godot.
func _refresh_localized_ui() -> void:
	_setup_tabs()
	_setup_language_option()

	for container in [_audio_rows, _controls_rows, _accessibility_rows]:
		_clear_container(container)

	_volume_sliders.clear()
	_volume_labels.clear()
	_key_buttons.clear()
	_joypad_buttons.clear()
	_build_controls()
	_sync_from_settings()


## Remove os filhos imediatamente para que o rebuild não duplique linhas.
func _clear_container(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


## Monta as três abas uma única vez, na ordem de navegação.
func _build_controls() -> void:
	for row in VOLUME_ROWS:
		var bus: StringName = row["bus"]
		var slider := _add_slider_row(
			_audio_rows, String(row["label"]), 0.0, 100.0, 1.0
		)
		slider.value_changed.connect(_on_volume_changed.bind(bus))
		_volume_sliders[bus] = slider
		_volume_labels[bus] = _last_value_label

	_sensitivity_slider = _add_slider_row(
		_audio_rows, "OPTION_SENSITIVITY", 25.0, 300.0, 5.0
	)
	_sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	_sensitivity_label = _last_value_label

	_fov_slider = _add_slider_row(_audio_rows, "OPTION_FOV", 60.0, 100.0, 1.0)
	_fov_slider.value_changed.connect(_on_fov_changed)
	_fov_label = _last_value_label

	_invert_check = _add_check_row(_audio_rows, "OPTION_INVERT_Y")
	_invert_check.toggled.connect(_on_invert_toggled)

	_build_binding_rows()
	_build_accessibility_rows()


## Cria uma linha por ação remapeável, com botões de teclado e gamepad.
func _build_binding_rows() -> void:
	for row in ACTION_ROWS:
		var action: StringName = row["action"]
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		_controls_rows.add_child(line)

		var label := Label.new()
		label.text = tr(String(row["label"]))
		label.custom_minimum_size = Vector2(150, 0)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.add_child(label)

		var key_button := _add_binding_button(line, 140)
		key_button.text = SettingsManager.get_key_binding_label(action)
		key_button.pressed.connect(_on_key_bind_pressed.bind(action, key_button))
		_key_buttons[action] = key_button

		var joypad_button := _add_binding_button(line, 170)
		joypad_button.text = SettingsManager.get_joypad_binding_label(action)
		joypad_button.pressed.connect(
			_on_joypad_bind_pressed.bind(action, joypad_button)
		)
		_joypad_buttons[action] = joypad_button


## Cria um botão de captura com a largura fixa da coluna.
func _add_binding_button(parent: HBoxContainer, width: float) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(width, 36)
	button.focus_mode = Control.FOCUS_ALL
	parent.add_child(button)
	return button


## Cria os controles de leitura e conforto.
func _build_accessibility_rows() -> void:
	_text_scale_slider = _add_slider_row(
		_accessibility_rows, "OPTION_TEXT_SCALE", 100.0, 150.0, 5.0
	)
	_text_scale_slider.value_changed.connect(_on_text_scale_changed)
	_text_scale_label = _last_value_label

	_reduce_motion_check = _add_check_row(
		_accessibility_rows, "OPTION_REDUCE_MOTION"
	)
	_reduce_motion_check.toggled.connect(_on_reduce_motion_toggled)

	_subtitles_check = _add_check_row(
		_accessibility_rows, "OPTION_SUBTITLES"
	)
	_subtitles_check.toggled.connect(_on_subtitles_toggled)

	_sound_captions_check = _add_check_row(
		_accessibility_rows, "OPTION_SOUND_CAPTIONS"
	)
	_sound_captions_check.toggled.connect(_on_sound_captions_toggled)

	_haptics_check = _add_check_row(
		_accessibility_rows, "OPTION_HAPTICS"
	)
	_haptics_check.toggled.connect(_on_haptics_toggled)


## Cria uma linha rótulo + slider + valor no contêiner informado.
func _add_slider_row(
	parent: VBoxContainer,
	label_text: String,
	minimum: float,
	maximum: float,
	step: float,
) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)

	var label := Label.new()
	label.text = tr(label_text)
	label.custom_minimum_size = Vector2(200, 0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)

	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step
	slider.custom_minimum_size = Vector2(260, 32)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.focus_mode = Control.FOCUS_ALL
	row.add_child(slider)

	var value_label := Label.new()
	value_label.custom_minimum_size = Vector2(64, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(value_label)

	_last_value_label = value_label
	return slider


## Label de valor recém-criado por `_add_slider_row`.
var _last_value_label: Label


## Cria um CheckButton alinhado à esquerda na coluna informada.
func _add_check_row(parent: VBoxContainer, text: String) -> CheckButton:
	var check := CheckButton.new()
	check.text = tr(text)
	check.focus_mode = Control.FOCUS_ALL
	parent.add_child(check)
	return check


## Abre o painel sincronizado com as preferências atuais e foca o primeiro item.
func open() -> void:
	_cancel_capture()
	_sync_from_settings()
	_tabs.current_tab = 0
	visible = true

	if _volume_sliders.has(&"Master"):
		_volume_sliders[&"Master"].grab_focus()


## Fecha, grava as preferências e avisa o dono para restaurar o foco.
func close() -> void:
	if not visible:
		return

	_cancel_capture()
	visible = false
	SettingsManager.save_settings()
	closed.emit()


## Fecha sem gravar (usado ao sair da pausa/menu por fora).
func force_close() -> void:
	_cancel_capture()
	visible = false


## Captura a próxima entrada do dispositivo selecionado ou fecha com ui_cancel.
func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return

	if not _capture_action.is_empty():
		if _capture_device == CAPTURE_KEY:
			_handle_key_capture(event)
		else:
			_handle_joypad_capture(event)
		return

	if event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


## Lê a tecla física durante o remapeamento; Esc cancela.
func _handle_key_capture(event: InputEvent) -> void:
	var key_event := event as InputEventKey

	if key_event == null or not key_event.pressed or key_event.echo:
		return

	if Time.get_ticks_msec() - _capture_started_msec < CAPTURE_GUARD_MSEC:
		return

	var key: int = key_event.physical_keycode

	if key == 0:
		key = key_event.keycode

	if key == KEY_ESCAPE or key == 0:
		_cancel_capture()
	else:
		SettingsManager.set_key_binding(_capture_action, key)
		_finish_capture()

	get_viewport().set_input_as_handled()


## Lê o próximo botão do gamepad. Esc do teclado cancela; botões do controle,
## inclusive Voltar/Start/B, continuam disponíveis para mapeamento.
func _handle_joypad_capture(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event := event as InputEventKey

		if (
			key_event.pressed
			and not key_event.echo
			and (
				key_event.physical_keycode == KEY_ESCAPE
				or key_event.keycode == KEY_ESCAPE
			)
		):
			_cancel_capture()
			get_viewport().set_input_as_handled()
		return

	var joy_event := event as InputEventJoypadButton

	if joy_event == null or not joy_event.pressed:
		return

	if Time.get_ticks_msec() - _capture_started_msec < CAPTURE_GUARD_MSEC:
		return

	SettingsManager.set_joypad_binding(_capture_action, joy_event.button_index)
	_finish_capture()
	get_viewport().set_input_as_handled()


## Entra no modo de captura para a ação/dispositivo e desabilita o foco do botão.
func _begin_capture(
	action: StringName,
	button: Button,
	device: StringName,
) -> void:
	_cancel_capture()

	_capture_action = action
	_capture_device = device
	_capture_button = button
	_capture_started_msec = Time.get_ticks_msec()
	button.text = tr("OPTIONS_CAPTURE_WAITING")
	button.release_focus()
	button.focus_mode = Control.FOCUS_NONE


func _on_key_bind_pressed(action: StringName, button: Button) -> void:
	_begin_capture(action, button, CAPTURE_KEY)


func _on_joypad_bind_pressed(action: StringName, button: Button) -> void:
	_begin_capture(action, button, CAPTURE_JOYPAD)


## Sai da captura aplicando o resultado (ou cancelando) e devolve o foco.
func _finish_capture() -> void:
	var button := _capture_button
	_capture_action = &""
	_capture_device = &""
	_capture_button = null
	_refresh_binding_buttons()

	if is_instance_valid(button):
		button.focus_mode = Control.FOCUS_ALL
		button.grab_focus()


## Cancela a captura sem alterar a entrada atual.
func _cancel_capture() -> void:
	if _capture_action.is_empty():
		return

	_finish_capture()


## Copia os valores do SettingsManager para os controles sem disparar sinais.
func _sync_from_settings() -> void:
	for bus in _volume_sliders:
		var percent := SettingsManager.get_bus_volume(bus) * 100.0
		_volume_sliders[bus].set_value_no_signal(roundf(percent))
		_volume_labels[bus].text = "%d%%" % int(roundf(percent))

	var sensitivity_percent := SettingsManager.look_sensitivity * 100.0
	_sensitivity_slider.set_value_no_signal(roundf(sensitivity_percent))
	_sensitivity_label.text = "%d%%" % int(roundf(sensitivity_percent))

	_fov_slider.set_value_no_signal(roundf(SettingsManager.field_of_view))
	_fov_label.text = "%d°" % int(roundf(SettingsManager.field_of_view))
	_invert_check.set_pressed_no_signal(SettingsManager.invert_y)

	var text_percent := SettingsManager.ui_text_scale * 100.0
	_text_scale_slider.set_value_no_signal(roundf(text_percent))
	_text_scale_label.text = "%d%%" % int(roundf(text_percent))
	_reduce_motion_check.set_pressed_no_signal(SettingsManager.reduce_motion)
	_subtitles_check.set_pressed_no_signal(SettingsManager.subtitles_enabled)
	_sound_captions_check.set_pressed_no_signal(
		SettingsManager.sound_captions_enabled
	)
	_haptics_check.set_pressed_no_signal(SettingsManager.haptics_enabled)
	_sync_language_option()

	_refresh_binding_buttons()


## Atualiza os textos dos botões de teclado e gamepad a partir do estado atual.
func _refresh_binding_buttons() -> void:
	for action in _key_buttons:
		_key_buttons[action].text = SettingsManager.get_key_binding_label(action)

	for action in _joypad_buttons:
		_joypad_buttons[action].text = SettingsManager.get_joypad_binding_label(action)


func _on_volume_changed(value: float, bus: StringName) -> void:
	SettingsManager.set_bus_volume(bus, value / 100.0)
	_volume_labels[bus].text = "%d%%" % int(roundf(value))


func _on_sensitivity_changed(value: float) -> void:
	SettingsManager.set_look_sensitivity(value / 100.0)
	_sensitivity_label.text = "%d%%" % int(roundf(value))


func _on_fov_changed(value: float) -> void:
	SettingsManager.set_field_of_view(value)
	_fov_label.text = "%d°" % int(roundf(value))


func _on_invert_toggled(pressed: bool) -> void:
	SettingsManager.set_invert_y(pressed)


func _on_text_scale_changed(value: float) -> void:
	SettingsManager.set_text_scale(value / 100.0)
	_text_scale_label.text = "%d%%" % int(roundf(value))


func _on_reduce_motion_toggled(pressed: bool) -> void:
	SettingsManager.set_reduce_motion(pressed)


func _on_subtitles_toggled(pressed: bool) -> void:
	SettingsManager.set_subtitles_enabled(pressed)


func _on_sound_captions_toggled(pressed: bool) -> void:
	SettingsManager.set_sound_captions_enabled(pressed)


func _on_haptics_toggled(pressed: bool) -> void:
	SettingsManager.set_haptics_enabled(pressed)


func _on_reset_pressed() -> void:
	_cancel_capture()
	SettingsManager.reset_defaults()
	_sync_from_settings()

	if _volume_sliders.has(&"Master"):
		_volume_sliders[&"Master"].grab_focus()


## Garante a gravação ao sair da árvore (troca de cena/fechamento).
func _exit_tree() -> void:
	SettingsManager.save_settings()
