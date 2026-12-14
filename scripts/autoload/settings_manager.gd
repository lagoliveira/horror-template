extends Node
## Preferências persistentes do jogador (S1-08, ampliado no S1-10).
##
## Centraliza volume por bus, sensibilidade do look, inversão do eixo Y, FOV e
## as opções de acessibilidade: escala de texto, redução de movimento, legendas
## de narração, legendas de sons, vibração do gamepad e remapeamento das teclas
## principais. Aplica os volumes no AudioServer, as teclas no InputMap e a
## escala na árvore de UI; os demais valores são consultados pela câmera, pelo
## leitor de lore, pelo HUD e pelo próprio SettingsManager ao vibrar o controle.
##
## Persiste em `user://settings.cfg`; os volumes são multiplicadores lineares
## sobre o volume definido em `default_bus_layout.tres`, então trocar o layout
## não apaga o ajuste do jogador.
##
## Autoload: SettingsManager. Não guarda estado de gameplay e não altera cenas.

signal changed

const SETTINGS_PATH := "user://settings.cfg"
const SECTION_AUDIO := "audio"
const SECTION_INPUT := "input"
const SECTION_CAMERA := "camera"
const SECTION_ACCESSIBILITY := "accessibility"
const SECTION_UI := "ui"

## Buses com controle de volume exposto no menu.
const BUS_NAMES: Array[StringName] = [&"Master", &"Music", &"SFX", &"UI", &"Ambience"]

const MIN_VOLUME := 0.0
const MAX_VOLUME := 1.0
const MUTE_THRESHOLD := 0.001
const MIN_LOOK_SENSITIVITY := 0.25
const MAX_LOOK_SENSITIVITY := 3.0
const MIN_FOV := 60.0
const MAX_FOV := 100.0

const DEFAULT_LOOK_SENSITIVITY := 1.0
const DEFAULT_INVERT_Y := false
const DEFAULT_FOV := 75.0

## Escala de texto da UI: 100% a 150% (S1-10).
const MIN_TEXT_SCALE := 1.0
const MAX_TEXT_SCALE := 1.5
const DEFAULT_TEXT_SCALE := 1.0
const DEFAULT_REDUCE_MOTION := false
const DEFAULT_SUBTITLES := true
## Legendas de sons não verbais no HUD (porta, estalos, batidas).
const DEFAULT_SOUND_CAPTIONS := true
## Vibração curta em eventos de gameplay quando há gamepad conectado.
const DEFAULT_HAPTICS := true

## Idioma da interface. Vazio significa automático (locale do sistema).
const DEFAULT_LANGUAGE := "pt_BR"
const SUPPORTED_LANGUAGES: Array[String] = ["pt_BR", "en", "es"]

## Ações com tecla remapeável pelo menu. Pausa e zoom ficam fixos.
const BINDABLE_ACTIONS: Array[StringName] = [
	&"move_forward",
	&"move_backward",
	&"move_left",
	&"move_right",
	&"run",
	&"interact",
	&"flashlight",
	&"check_status",
]

## Teclas padrão do template. Servem de fallback e de base para "Restaurar".
const DEFAULT_KEY_BINDINGS := {
	&"move_forward": KEY_W,
	&"move_backward": KEY_S,
	&"move_left": KEY_A,
	&"move_right": KEY_D,
	&"run": KEY_SHIFT,
	&"interact": KEY_E,
	&"flashlight": KEY_F,
	&"check_status": KEY_T,
}

## Botões padrão do gamepad por ação. Os eixos analógicos (sticks e gatilhos)
## continuam fixos no InputMap; apenas os botões são remapeáveis.
const DEFAULT_JOYPAD_BINDINGS := {
	&"move_forward": JOY_BUTTON_DPAD_UP,
	&"move_backward": JOY_BUTTON_DPAD_DOWN,
	&"move_left": JOY_BUTTON_DPAD_LEFT,
	&"move_right": JOY_BUTTON_DPAD_RIGHT,
	&"run": JOY_BUTTON_LEFT_SHOULDER,
	&"interact": JOY_BUTTON_X,
	&"flashlight": JOY_BUTTON_Y,
	&"check_status": JOY_BUTTON_B,
}

## Sentinela para "sem botão de gamepad". O índice 0 é o botão A, válido.
const NO_JOYPAD_BUTTON := -1

## Rótulos curtos para os botões mais comuns; desconhecidos usam "Botão N".
const JOYPAD_BUTTON_LABELS := {
	JOY_BUTTON_A: "A",
	JOY_BUTTON_B: "B",
	JOY_BUTTON_X: "X",
	JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "GAMEPAD_BACK",
	JOY_BUTTON_GUIDE: "GAMEPAD_GUIDE",
	JOY_BUTTON_START: "Start",
	JOY_BUTTON_LEFT_STICK: "L3",
	JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB",
	JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "D-pad ↑",
	JOY_BUTTON_DPAD_DOWN: "D-pad ↓",
	JOY_BUTTON_DPAD_LEFT: "D-pad ←",
	JOY_BUTTON_DPAD_RIGHT: "D-pad →",
	JOY_BUTTON_MISC1: "GAMEPAD_MISC_1",
	JOY_BUTTON_PADDLE1: "GAMEPAD_PADDLE_1",
	JOY_BUTTON_PADDLE2: "GAMEPAD_PADDLE_2",
	JOY_BUTTON_PADDLE3: "GAMEPAD_PADDLE_3",
	JOY_BUTTON_PADDLE4: "GAMEPAD_PADDLE_4",
	JOY_BUTTON_TOUCHPAD: "GAMEPAD_TOUCHPAD",
}

## Multiplicador linear por bus (0..1), aplicado sobre o volume do layout.
var _bus_volume: Dictionary[StringName, float] = {}
## Volume base do layout no momento do boot, antes de aplicar preferências.
var _base_db: Dictionary[StringName, float] = {}

## Multiplicador de sensibilidade do mouse e do analógico (1.0 = padrão).
var look_sensitivity: float = DEFAULT_LOOK_SENSITIVITY
## Inverte o eixo vertical do look.
var invert_y: bool = DEFAULT_INVERT_Y
## FOV base da câmera em graus.
var field_of_view: float = DEFAULT_FOV

## Escala aplicada às fontes da interface (1.0 = 100%, 1.5 = 150%).
var ui_text_scale: float = DEFAULT_TEXT_SCALE
## Desliga bob e shake da câmera para conforto.
var reduce_motion: bool = DEFAULT_REDUCE_MOTION
## Mostra a transcrição quando um lore tem narração em áudio.
var subtitles_enabled: bool = DEFAULT_SUBTITLES
## Mostra legendas de sons não verbais no HUD.
var sound_captions_enabled: bool = DEFAULT_SOUND_CAPTIONS
## Vibra o gamepad em eventos de gameplay.
var haptics_enabled: bool = DEFAULT_HAPTICS
## Diagnóstico: pulsos de vibração aceitos (mesmo sem controle conectado).
## Usado pelos smoke tests para verificar a fiação em headless.
var haptic_pulse_count: int = 0
## Idioma atual da interface (código de locale; vazio = automático).
var language: String = DEFAULT_LANGUAGE

## Tecla física atual por ação remapeável.
var _key_bindings: Dictionary[StringName, int] = {}
## Botão de gamepad atual por ação remapeável.
var _joypad_bindings: Dictionary[StringName, int] = {}


## Captura o volume de referência do layout, carrega as preferências salvas e
## passa a aplicar a escala de texto em controles criados depois do boot.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_capture_base_volumes()
	_key_bindings = _default_bindings()
	_joypad_bindings = _default_joypad_bindings()
	load_settings()
	EventBus.haptic_requested.connect(_on_haptic_requested)
	get_tree().node_added.connect(_on_node_added)


## Guarda o volume original de cada bus e assume multiplicador 1.0.
func _capture_base_volumes() -> void:
	for bus in BUS_NAMES:
		var index := AudioServer.get_bus_index(bus)
		_base_db[bus] = AudioServer.get_bus_volume_db(index) if index >= 0 else 0.0
		_bus_volume[bus] = 1.0


## Carrega o arquivo de preferências, saneia os valores e aplica tudo. Arquivo
## ausente ou inválido mantém os padrões.
func load_settings() -> void:
	var config := ConfigFile.new()

	if config.load(SETTINGS_PATH) != OK:
		_key_bindings = _default_bindings()
		_joypad_bindings = _default_joypad_bindings()
		language = DEFAULT_LANGUAGE
		_apply_language()
		apply_all()
		return

	for bus in BUS_NAMES:
		var key := String(bus).to_lower()
		_bus_volume[bus] = clampf(
			float(config.get_value(SECTION_AUDIO, key, 1.0)),
			MIN_VOLUME,
			MAX_VOLUME
		)

	look_sensitivity = clampf(
		float(config.get_value(SECTION_INPUT, "look_sensitivity", DEFAULT_LOOK_SENSITIVITY)),
		MIN_LOOK_SENSITIVITY,
		MAX_LOOK_SENSITIVITY
	)
	invert_y = bool(config.get_value(SECTION_INPUT, "invert_y", DEFAULT_INVERT_Y))
	field_of_view = clampf(
		float(config.get_value(SECTION_CAMERA, "fov", DEFAULT_FOV)),
		MIN_FOV,
		MAX_FOV
	)

	ui_text_scale = clampf(
		float(config.get_value(SECTION_ACCESSIBILITY, "text_scale", DEFAULT_TEXT_SCALE)),
		MIN_TEXT_SCALE,
		MAX_TEXT_SCALE
	)
	reduce_motion = bool(
		config.get_value(SECTION_ACCESSIBILITY, "reduce_motion", DEFAULT_REDUCE_MOTION)
	)
	subtitles_enabled = bool(
		config.get_value(SECTION_ACCESSIBILITY, "subtitles", DEFAULT_SUBTITLES)
	)
	sound_captions_enabled = bool(
		config.get_value(
			SECTION_ACCESSIBILITY,
			"sound_captions",
			DEFAULT_SOUND_CAPTIONS
		)
	)
	haptics_enabled = bool(
		config.get_value(SECTION_ACCESSIBILITY, "haptics", DEFAULT_HAPTICS)
	)

	language = String(config.get_value(SECTION_UI, "language", DEFAULT_LANGUAGE))

	if not language.is_empty() and not SUPPORTED_LANGUAGES.has(language):
		language = DEFAULT_LANGUAGE

	_apply_language()

	_read_saved_bindings(config.get_value(SECTION_INPUT, "bindings", {}))
	_read_saved_joypad_bindings(
		config.get_value(SECTION_INPUT, "joypad_bindings", {})
	)
	apply_all()


## Grava as preferências atuais. Falhas de escrita são reportadas sem derrubar
## o jogo; o menu continua funcionando com os valores em memória.
func save_settings() -> void:
	var config := ConfigFile.new()

	for bus in BUS_NAMES:
		config.set_value(
			SECTION_AUDIO,
			String(bus).to_lower(),
			_bus_volume.get(bus, 1.0)
		)

	config.set_value(SECTION_INPUT, "look_sensitivity", look_sensitivity)
	config.set_value(SECTION_INPUT, "invert_y", invert_y)
	config.set_value(SECTION_INPUT, "bindings", _key_bindings.duplicate())
	config.set_value(
		SECTION_INPUT,
		"joypad_bindings",
		_joypad_bindings.duplicate()
	)
	config.set_value(SECTION_CAMERA, "fov", field_of_view)
	config.set_value(SECTION_ACCESSIBILITY, "text_scale", ui_text_scale)
	config.set_value(SECTION_ACCESSIBILITY, "reduce_motion", reduce_motion)
	config.set_value(SECTION_ACCESSIBILITY, "subtitles", subtitles_enabled)
	config.set_value(
		SECTION_ACCESSIBILITY,
		"sound_captions",
		sound_captions_enabled
	)
	config.set_value(SECTION_ACCESSIBILITY, "haptics", haptics_enabled)
	config.set_value(SECTION_UI, "language", language)

	var error := config.save(SETTINGS_PATH)

	if error != OK:
		push_error("Falha ao salvar preferências em %s (erro %d)." % [SETTINGS_PATH, error])


## Aplica volumes, teclas e escala de texto. Chamado no boot e após carregar.
func apply_all() -> void:
	for bus in BUS_NAMES:
		_apply_bus_volume(bus)

	_apply_key_bindings()
	_apply_joypad_bindings()
	_apply_text_scale()


## Retorna o multiplicador linear do bus (0..1). Bus desconhecido retorna 1.0.
func get_bus_volume(bus: StringName) -> float:
	return _bus_volume.get(bus, 1.0)


## Ajusta o volume linear do bus e aplica imediatamente no AudioServer.
func set_bus_volume(bus: StringName, value: float) -> void:
	if not _bus_volume.has(bus):
		return

	var clamped := clampf(value, MIN_VOLUME, MAX_VOLUME)

	if is_equal_approx(_bus_volume[bus], clamped):
		return

	_bus_volume[bus] = clamped
	_apply_bus_volume(bus)
	changed.emit()


## Ajusta o multiplicador de sensibilidade do look, com limite seguro.
func set_look_sensitivity(value: float) -> void:
	var clamped := clampf(value, MIN_LOOK_SENSITIVITY, MAX_LOOK_SENSITIVITY)

	if is_equal_approx(look_sensitivity, clamped):
		return

	look_sensitivity = clamped
	changed.emit()


## Liga/desliga a inversão do eixo vertical do look.
func set_invert_y(enabled: bool) -> void:
	if invert_y == enabled:
		return

	invert_y = enabled
	changed.emit()


## Ajusta o FOV base da câmera, com limite seguro.
func set_field_of_view(value: float) -> void:
	var clamped := clampf(value, MIN_FOV, MAX_FOV)

	if is_equal_approx(field_of_view, clamped):
		return

	field_of_view = clamped
	changed.emit()


## Ajusta a escala das fontes da interface (1.0 a 1.5) e reaplica na árvore.
func set_text_scale(value: float) -> void:
	var clamped := clampf(value, MIN_TEXT_SCALE, MAX_TEXT_SCALE)

	if is_equal_approx(ui_text_scale, clamped):
		return

	ui_text_scale = clamped
	_apply_text_scale()
	changed.emit()


## Liga/desliga a redução de bob/shake da câmera.
func set_reduce_motion(enabled: bool) -> void:
	if reduce_motion == enabled:
		return

	reduce_motion = enabled
	changed.emit()


## Liga/desliga as legendas de narração no leitor de lore.
func set_subtitles_enabled(enabled: bool) -> void:
	if subtitles_enabled == enabled:
		return

	subtitles_enabled = enabled
	changed.emit()


## Liga/desliga as legendas de sons não verbais no HUD.
func set_sound_captions_enabled(enabled: bool) -> void:
	if sound_captions_enabled == enabled:
		return

	sound_captions_enabled = enabled
	changed.emit()


## Liga/desliga a vibração do gamepad.
func set_haptics_enabled(enabled: bool) -> void:
	if haptics_enabled == enabled:
		return

	haptics_enabled = enabled
	changed.emit()


## Executa um pulso curto em todos os controles conectados quando a preferência
## está ligada. Sem gamepad o pedido é contado, mas não produz efeito físico.
func _on_haptic_requested(weak: float, strong: float, duration: float) -> void:
	if not haptics_enabled or duration <= 0.0:
		return

	haptic_pulse_count += 1
	var weak_magnitude := clampf(weak, 0.0, 1.0)
	var strong_magnitude := clampf(strong, 0.0, 1.0)

	for device in Input.get_connected_joypads():
		Input.start_joy_vibration(
			device,
			weak_magnitude,
			strong_magnitude,
			duration
		)


## Retorna uma cópia das locales suportadas (códigos de tradução).
func get_supported_languages() -> Array[String]:
	return SUPPORTED_LANGUAGES.duplicate()


## Troca o idioma da interface. Código vazio significa automático (sistema).
## Retorna false para um código não suportado, sem alterar o idioma atual.
func set_language(code: String) -> bool:
	if not code.is_empty() and not SUPPORTED_LANGUAGES.has(code):
		return false

	if language == code:
		return true

	language = code
	_apply_language()
	changed.emit()
	return true


## Aplica o idioma no TranslationServer. No modo automático, resolve o locale
## do sistema para um dos idiomas suportados e usa pt_BR como último recurso.
func _apply_language() -> void:
	TranslationServer.set_locale(
		language if not language.is_empty() else _system_locale()
	)


## Mapeia o locale do sistema para a variante suportada mais próxima.
func _system_locale() -> String:
	var locale := OS.get_locale()

	if locale.begins_with("pt"):
		return "pt_BR"

	if locale.begins_with("es"):
		return "es"

	if locale.begins_with("en"):
		return "en"

	return DEFAULT_LANGUAGE


## Retorna a tecla física da ação, ou 0 quando a ação não é remapeável.
func get_key_binding(action: StringName) -> int:
	return int(_key_bindings.get(action, 0))


## Retorna o nome legível da tecla atual (ex.: "W", "Shift").
func get_key_binding_label(action: StringName) -> String:
	var key := get_key_binding(action)

	if key == 0:
		return "—"

	return OS.get_keycode_string(key)


## Remapeia a tecla de uma ação. Se a tecla já pertence a outra ação
## remapeável, as duas trocam de tecla. Retorna false para ação/tecla inválida.
func set_key_binding(action: StringName, key: int) -> bool:
	if not _key_bindings.has(action) or key == 0:
		return false

	if _key_bindings[action] == key:
		return true

	var previous: int = _key_bindings[action]

	for other in BINDABLE_ACTIONS:
		if other != action and _key_bindings.get(other, 0) == key:
			_key_bindings[other] = previous
			break

	_key_bindings[action] = key
	_apply_key_bindings()
	changed.emit()
	return true


## Restaura as teclas padrão sem gravar; o chamador decide quando salvar.
func reset_key_bindings() -> void:
	_key_bindings = _default_bindings()
	_apply_key_bindings()
	changed.emit()


## Retorna o botão de gamepad da ação, ou -1 quando não há botão.
func get_joypad_binding(action: StringName) -> int:
	return int(_joypad_bindings.get(action, NO_JOYPAD_BUTTON))


## Retorna o rótulo curto do botão de gamepad (ex.: "A", "D-pad ↑").
func get_joypad_binding_label(action: StringName) -> String:
	var button := get_joypad_binding(action)

	if button < 0:
		return "—"

	var label: String = String(JOYPAD_BUTTON_LABELS.get(button, ""))

	if label.is_empty():
		return tr("GAMEPAD_BUTTON_N") % button

	return tr(label)


## Remapeia o botão de gamepad de uma ação. Se o botão já pertence a outra ação
## remapeável, as duas trocam de botão. Retorna false para ação/botão inválido.
func set_joypad_binding(action: StringName, button: int) -> bool:
	if not _joypad_bindings.has(action) or button < 0:
		return false

	if _joypad_bindings[action] == button:
		return true

	var previous: int = _joypad_bindings[action]

	for other in BINDABLE_ACTIONS:
		if other != action and _joypad_bindings.get(other, NO_JOYPAD_BUTTON) == button:
			_joypad_bindings[other] = previous
			break

	_joypad_bindings[action] = button
	_apply_joypad_bindings()
	changed.emit()
	return true


## Restaura os botões de gamepad padrão sem gravar.
func reset_joypad_bindings() -> void:
	_joypad_bindings = _default_joypad_bindings()
	_apply_joypad_bindings()
	changed.emit()


## Restaura todos os padrões, aplica e grava.
func reset_defaults() -> void:
	for bus in BUS_NAMES:
		_bus_volume[bus] = 1.0

	look_sensitivity = DEFAULT_LOOK_SENSITIVITY
	invert_y = DEFAULT_INVERT_Y
	field_of_view = DEFAULT_FOV
	ui_text_scale = DEFAULT_TEXT_SCALE
	reduce_motion = DEFAULT_REDUCE_MOTION
	subtitles_enabled = DEFAULT_SUBTITLES
	sound_captions_enabled = DEFAULT_SOUND_CAPTIONS
	haptics_enabled = DEFAULT_HAPTICS
	language = DEFAULT_LANGUAGE
	_apply_language()
	_key_bindings = _default_bindings()
	_joypad_bindings = _default_joypad_bindings()

	apply_all()
	save_settings()
	changed.emit()


## Converte o multiplicador em dB sobre o volume do layout; 0 vira mute real.
func _apply_bus_volume(bus: StringName) -> void:
	var index := AudioServer.get_bus_index(bus)

	if index < 0:
		return

	var value: float = _bus_volume.get(bus, 1.0)
	AudioServer.set_bus_mute(index, value <= MUTE_THRESHOLD)
	AudioServer.set_bus_volume_db(
		index,
		_base_db.get(bus, 0.0) + linear_to_db(maxf(value, MUTE_THRESHOLD))
	)


## Cópia tipada dos padrões; evita conversão implícita de Dictionary sem tipo.
func _default_bindings() -> Dictionary[StringName, int]:
	var bindings: Dictionary[StringName, int] = {}

	for action in DEFAULT_KEY_BINDINGS:
		bindings[action] = int(DEFAULT_KEY_BINDINGS[action])

	return bindings


## Cópia tipada dos botões de gamepad padrão.
func _default_joypad_bindings() -> Dictionary[StringName, int]:
	var bindings: Dictionary[StringName, int] = {}

	for action in DEFAULT_JOYPAD_BINDINGS:
		bindings[action] = int(DEFAULT_JOYPAD_BINDINGS[action])

	return bindings


## Normaliza o dicionário salvo (chaves String ou StringName) para as ações
## conhecidas, mantendo o padrão quando o valor é inválido.
func _read_saved_bindings(value: Variant) -> void:
	var saved: Dictionary = value if value is Dictionary else {}

	for action in BINDABLE_ACTIONS:
		var default_key: int = int(DEFAULT_KEY_BINDINGS.get(action, 0))
		var key := int(saved.get(action, saved.get(String(action), default_key)))

		_key_bindings[action] = key if key != 0 else default_key


## Normaliza os botões de gamepad salvos, mantendo o padrão quando inválido.
func _read_saved_joypad_bindings(value: Variant) -> void:
	var saved: Dictionary = value if value is Dictionary else {}

	for action in BINDABLE_ACTIONS:
		var default_button: int = int(
			DEFAULT_JOYPAD_BINDINGS.get(action, NO_JOYPAD_BUTTON)
		)
		var button := int(
			saved.get(action, saved.get(String(action), default_button))
		)

		_joypad_bindings[action] = button if button >= 0 else default_button


## Substitui apenas eventos de teclado de cada ação, preservando gamepad e mouse.
func _apply_key_bindings() -> void:
	for action in BINDABLE_ACTIONS:
		var key := get_key_binding(action)

		if key == 0 or not InputMap.has_action(action):
			continue

		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				InputMap.action_erase_event(action, event)

		var key_event := InputEventKey.new()
		key_event.physical_keycode = key
		InputMap.action_add_event(action, key_event)


## Substitui apenas eventos de botão do gamepad, preservando eixos analógicos,
## teclado e mouse.
func _apply_joypad_bindings() -> void:
	for action in BINDABLE_ACTIONS:
		var button := get_joypad_binding(action)

		if button < 0 or not InputMap.has_action(action):
			continue

		for event in InputMap.action_get_events(action):
			if event is InputEventJoypadButton:
				InputMap.action_erase_event(action, event)

		var button_event := InputEventJoypadButton.new()
		button_event.button_index = button
		InputMap.action_add_event(action, button_event)


## Aplica a escala de texto na árvore atual e no fallback global.
func _apply_text_scale() -> void:
	UIScale.apply_tree(get_tree().root, ui_text_scale)


## Aplica a escala em controles que entram na árvore depois do boot (menus
## instanciados sob demanda, linhas criadas em runtime).
func _on_node_added(node: Node) -> void:
	if node is Control:
		UIScale.apply_control(node as Control, ui_text_scale)
