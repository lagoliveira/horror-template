extends SceneTree
## Smoke test da acessibilidade base (S1-10).
##
## Executar com:
##   godot --headless --path . --script res://tests/accessibility_smoke.gd
##
## Cobre: limites da escala de texto e aplicação em controles, persistência de
## escala/redução de movimento/legendas, remapeamento de teclas e botões de
## gamepad (incluindo troca em conflito) e o leitor de lore com narração +
## legendas. Salva e restaura o snapshot do jogador para não contaminar sessões
## reais.

const LORE_READER_SCENE := "res://scenes/ui/lore_reader.tscn"
const OPTIONS_SCENE := "res://scenes/ui/options_menu.tscn"
const HUD_SCENE := "res://scenes/ui/hud.tscn"
const NARRATION_STREAM := "res://assets/audio/ui/ui_confirm.wav"

const ACTIONS: Array[StringName] = [
	&"move_forward",
	&"move_backward",
	&"move_left",
	&"move_right",
	&"run",
	&"interact",
	&"flashlight",
	&"check_status",
]

var _settings: Node
var _item_manager: Node
var _event_bus: Node
var _failed: bool = false
var _changed_count: int = 0


func _initialize() -> void:
	_settings = root.get_node_or_null("SettingsManager")
	_item_manager = root.get_node_or_null("ItemManager")
	_event_bus = root.get_node_or_null("EventBus")
	_check(_settings != null, "SettingsManager disponível")
	_check(_item_manager != null, "ItemManager disponível")
	_check(_event_bus != null, "EventBus disponível")

	if _settings == null or _item_manager == null or _event_bus == null:
		quit(1)
		return

	_settings.changed.connect(_on_changed)
	_run()


func _run() -> void:
	await process_frame

	var snapshot := _snapshot()
	# Os rótulos de captura são traduzidos; fixa pt_BR durante as asserções.
	_settings.call("set_language", "pt_BR")
	_test_text_scale_limits(snapshot)
	await _test_text_scale_application()
	_test_key_binding()
	_test_joypad_binding()
	_test_persistence(snapshot)
	await _test_options_joypad_capture()
	await _test_caption_and_haptics()
	await _test_lore_subtitles()
	_restore(snapshot)

	await process_frame

	if _failed:
		quit(1)
		return

	print("OK: acessibilidade S1-10 validada")
	quit(0)


## Guarda escalas, toggles e bindings atuais para restaurar no fim.
func _snapshot() -> Dictionary:
	var key_bindings := {}
	var joypad_bindings := {}

	for action in ACTIONS:
		key_bindings[action] = int(_settings.call("get_key_binding", action))
		joypad_bindings[action] = int(
			_settings.call("get_joypad_binding", action)
		)

	return {
		"text_scale": float(_settings.get("ui_text_scale")),
		"reduce_motion": bool(_settings.get("reduce_motion")),
		"subtitles": bool(_settings.get("subtitles_enabled")),
		"sound_captions": bool(_settings.get("sound_captions_enabled")),
		"haptics": bool(_settings.get("haptics_enabled")),
		"language": String(_settings.get("language")),
		"bindings": key_bindings,
		"joypad_bindings": joypad_bindings,
	}


## Restaura o snapshot e grava, deixando o arquivo de usuário como estava.
func _restore(snapshot: Dictionary) -> void:
	_settings.call("set_text_scale", snapshot["text_scale"])
	_settings.call("set_reduce_motion", snapshot["reduce_motion"])
	_settings.call("set_subtitles_enabled", snapshot["subtitles"])
	_settings.call("set_sound_captions_enabled", snapshot["sound_captions"])
	_settings.call("set_haptics_enabled", snapshot["haptics"])
	_settings.call("set_language", snapshot["language"])
	_apply_bindings(snapshot["bindings"])
	_apply_joypad_bindings(snapshot["joypad_bindings"])
	_settings.call("save_settings")


func _apply_bindings(bindings: Dictionary) -> void:
	for action in ACTIONS:
		_settings.call("set_key_binding", action, int(bindings[action]))


func _apply_joypad_bindings(bindings: Dictionary) -> void:
	for action in ACTIONS:
		_settings.call("set_joypad_binding", action, int(bindings[action]))


## Confere os limites da escala de texto e o sinal changed.
func _test_text_scale_limits(_snapshot: Dictionary) -> void:
	_changed_count = 0
	_settings.call("set_text_scale", 9.0)
	_check(
		is_equal_approx(float(_settings.get("ui_text_scale")), 1.5),
		"escala de texto acima do máximo é limitada a 150%"
	)
	_settings.call("set_text_scale", 0.1)
	_check(
		is_equal_approx(float(_settings.get("ui_text_scale")), 1.0),
		"escala de texto abaixo do mínimo é limitada a 100%"
	)
	_check(_changed_count > 0, "escala de texto emite changed")


## Confere que a escala multiplica a fonte base sem acumular em reaplicações.
func _test_text_scale_application() -> void:
	_settings.call("set_text_scale", 1.5)

	var label := Label.new()
	label.add_theme_font_size_override("font_size", 20)
	root.add_child(label)
	await process_frame

	_check(
		label.get_theme_font_size("font_size") == 30,
		"150% transforma fonte 20 em 30"
	)

	_settings.call("set_text_scale", 1.0)
	await process_frame
	_check(
		label.get_theme_font_size("font_size") == 20,
		"voltar a 100% restaura a fonte base sem acumular"
	)

	label.queue_free()
	await process_frame


## Confere remapeamento, troca em conflito e restauração das teclas padrão.
func _test_key_binding() -> void:
	_settings.call("reset_key_bindings")
	_check(
		int(_settings.call("get_key_binding", &"move_forward")) == KEY_W,
		"frente começa em W"
	)
	_check(
		String(_settings.call("get_key_binding_label", &"move_forward")) == "W",
		"rótulo da tecla mostra W"
	)

	_check(
		bool(_settings.call("set_key_binding", &"move_forward", KEY_Q)),
		"remapear frente para Q"
	)
	_check(_has_key_event(&"move_forward", KEY_Q), "InputMap recebe Q em frente")
	_check(not _has_key_event(&"move_forward", KEY_W), "InputMap remove W de frente")

	# Q já pertence a frente; ao mapear trás para Q, as duas trocam.
	_settings.call("set_key_binding", &"move_backward", KEY_Q)
	_check(
		int(_settings.call("get_key_binding", &"move_forward")) == KEY_S,
		"conflito troca frente para S (tecla antiga de trás)"
	)
	_check(
		int(_settings.call("get_key_binding", &"move_backward")) == KEY_Q,
		"trás recebe Q no conflito"
	)

	_settings.call("reset_key_bindings")
	_check(
		int(_settings.call("get_key_binding", &"move_forward")) == KEY_W
		and int(_settings.call("get_key_binding", &"move_backward")) == KEY_S,
		"restaurar teclas volta W/S"
	)


## Confere remapeamento de botões do gamepad, troca em conflito, reset e
## preservação dos eixos analógicos.
func _test_joypad_binding() -> void:
	_settings.call("reset_joypad_bindings")
	_check(
		int(_settings.call("get_joypad_binding", &"move_forward")) == JOY_BUTTON_DPAD_UP,
		"frente começa no D-pad ↑"
	)
	_check(
		String(_settings.call("get_joypad_binding_label", &"move_forward")) == "D-pad ↑",
		"rótulo do botão mostra D-pad ↑"
	)
	_check(
		int(_settings.call("get_joypad_binding", &"interact")) == JOY_BUTTON_X
		and String(_settings.call("get_joypad_binding_label", &"interact")) == "X",
		"interagir começa no botão X"
	)
	_check(
		bool(_settings.call("set_joypad_binding", &"move_forward", JOY_BUTTON_A)),
		"remapear frente para A"
	)
	_check(
		_has_joypad_button_event(&"move_forward", JOY_BUTTON_A),
		"InputMap aceita o botão A em frente"
	)
	_check(
		String(_settings.call("get_joypad_binding_label", &"move_forward")) == "A",
		"rótulo do índice zero mostra A"
	)
	_settings.call("reset_joypad_bindings")

	_check(
		bool(_settings.call("set_joypad_binding", &"move_forward", JOY_BUTTON_RIGHT_SHOULDER)),
		"remapear frente para RB"
	)
	_check(
		_has_joypad_button_event(&"move_forward", JOY_BUTTON_RIGHT_SHOULDER),
		"InputMap recebe RB em frente"
	)
	_check(
		not _has_joypad_button_event(&"move_forward", JOY_BUTTON_DPAD_UP),
		"InputMap remove D-pad ↑ de frente"
	)
	_check(
		_has_joypad_motion_event(&"move_forward", 1, -1.0),
		"remapear botão preserva o analógico de frente"
	)

	# RB já pertence a frente; ao mapear trás para RB, as duas trocam.
	_settings.call("set_joypad_binding", &"move_backward", JOY_BUTTON_RIGHT_SHOULDER)
	_check(
		int(_settings.call("get_joypad_binding", &"move_forward")) == JOY_BUTTON_DPAD_DOWN,
		"conflito troca frente para D-pad ↓ (botão antigo de trás)"
	)
	_check(
		int(_settings.call("get_joypad_binding", &"move_backward")) == JOY_BUTTON_RIGHT_SHOULDER,
		"trás recebe RB no conflito"
	)

	_settings.call("reset_joypad_bindings")
	_check(
		int(_settings.call("get_joypad_binding", &"move_forward")) == JOY_BUTTON_DPAD_UP
		and int(_settings.call("get_joypad_binding", &"move_backward")) == JOY_BUTTON_DPAD_DOWN,
		"restaurar botões volta D-pad ↑/↓"
	)


## Grava acessibilidade + teclas + botões, altera a memória e recarrega.
func _test_persistence(_snapshot: Dictionary) -> void:
	_settings.call("set_text_scale", 1.25)
	_settings.call("set_reduce_motion", true)
	_settings.call("set_subtitles_enabled", false)
	_settings.call("set_sound_captions_enabled", false)
	_settings.call("set_haptics_enabled", false)
	_settings.call("set_key_binding", &"move_forward", KEY_Q)
	_settings.call("set_joypad_binding", &"move_forward", JOY_BUTTON_RIGHT_SHOULDER)
	_settings.call("save_settings")

	_settings.call("set_text_scale", 1.0)
	_settings.call("set_reduce_motion", false)
	_settings.call("set_subtitles_enabled", true)
	_settings.call("set_sound_captions_enabled", true)
	_settings.call("set_haptics_enabled", true)
	_settings.call("set_key_binding", &"move_forward", KEY_W)
	_settings.call("set_joypad_binding", &"move_forward", JOY_BUTTON_DPAD_UP)

	_settings.call("load_settings")

	_check(
		is_equal_approx(float(_settings.get("ui_text_scale")), 1.25),
		"persistência restaura a escala de texto"
	)
	_check(bool(_settings.get("reduce_motion")), "persistência restaura reduzir movimento")
	_check(
		not bool(_settings.get("subtitles_enabled")),
		"persistência restaura legendas desligadas"
	)
	_check(
		not bool(_settings.get("sound_captions_enabled")),
		"persistência restaura legendas de sons desligadas"
	)
	_check(
		not bool(_settings.get("haptics_enabled")),
		"persistência restaura vibração desligada"
	)
	_check(
		int(_settings.call("get_key_binding", &"move_forward")) == KEY_Q,
		"persistência restaura a tecla remapeada"
	)
	_check(
		int(_settings.call("get_joypad_binding", &"move_forward")) == JOY_BUTTON_RIGHT_SHOULDER,
		"persistência restaura o botão de gamepad"
	)


## Verifica a captura do menu: clicar em Gamepad e pressionar RB grava o botão.
func _test_options_joypad_capture() -> void:
	var packed := load(OPTIONS_SCENE) as PackedScene
	_check(packed != null, "options_menu.tscn carrega para captura")

	if packed == null:
		return

	var options := packed.instantiate()
	root.add_child(options)
	_settings.call("set_joypad_binding", &"move_forward", JOY_BUTTON_DPAD_UP)
	await process_frame
	options.call("open")
	await process_frame

	var buttons: Dictionary = options.get("_joypad_buttons")
	var button := buttons.get(&"move_forward") as Button
	_check(button != null, "botão de gamepad da frente existe")
	_check(
		options.get_node_or_null("%ControlsHeader") != null,
		"cabeçalho de teclado/gamepad existe"
	)
	var captions_check := options.get("_sound_captions_check") as CheckButton
	var haptics_check := options.get("_haptics_check") as CheckButton
	_check(
		captions_check != null and haptics_check != null,
		"opções de legendas de sons e vibração existem"
	)

	if captions_check != null:
		options.call("_on_sound_captions_toggled", true)
		_check(
			bool(_settings.get("sound_captions_enabled")),
			"checkbox de legendas liga a preferência"
		)

	if haptics_check != null:
		options.call("_on_haptics_toggled", true)
		_check(
			bool(_settings.get("haptics_enabled")),
			"checkbox de vibração liga a preferência"
		)

	if button == null:
		options.call("close")
		options.queue_free()
		await process_frame
		return

	options.call("_on_joypad_bind_pressed", &"move_forward", button)
	_check(button.text == "Pressione...", "botão entra em modo de captura")
	# O handler ignora eventos logo após o clique; no teste, zera o guard para
	# não depender do tempo real entre frames do modo headless.
	options.set("_capture_started_msec", 0)

	var press := InputEventJoypadButton.new()
	press.button_index = JOY_BUTTON_RIGHT_SHOULDER
	press.pressed = true
	press.device = 0
	options.call("_handle_joypad_capture", press)
	await process_frame

	_check(
		int(_settings.call("get_joypad_binding", &"move_forward"))
		== JOY_BUTTON_RIGHT_SHOULDER,
		"captura do menu grava o botão do gamepad"
	)
	_check(button.text == "RB", "botão do menu mostra RB após a captura")

	options.call("close")
	options.queue_free()
	await process_frame


## Verifica legendas de sons no HUD e a preferência de vibração.
func _test_caption_and_haptics() -> void:
	var packed := load(HUD_SCENE) as PackedScene
	_check(packed != null, "hud.tscn carrega para legendas de sons")

	if packed == null:
		return

	var hud := packed.instantiate()
	root.add_child(hud)
	await process_frame
	hud.visible = true
	_settings.call("set_sound_captions_enabled", true)

	var panel := hud.get_node_or_null("%CaptionPanel") as PanelContainer
	var label := hud.get_node_or_null("%CaptionLabel") as Label
	_check(panel != null and label != null, "painel e rótulo de legenda existem")

	_event_bus.emit_signal(
		"caption_requested",
		&"CAPTION_SIGNATURE_OPEN",
		1.0
	)
	await process_frame
	_check(panel != null and panel.visible, "legenda de som aparece no HUD")
	_check(
		label != null and label.text == tr("CAPTION_SIGNATURE_OPEN"),
		"legenda resolve a chave no idioma atual"
	)

	_event_bus.emit_signal(
		"caption_requested",
		&"CAPTION_SIGNATURE_SECOND_BEAT",
		1.0
	)
	var queue: Array = hud.get("_caption_queue")
	_check(queue.size() == 1, "segunda legenda entra na fila")
	hud.call("_on_caption_timeout")
	_check(
		label != null and label.text == tr("CAPTION_SIGNATURE_SECOND_BEAT"),
		"fila avança para a segunda legenda"
	)

	_settings.call("set_sound_captions_enabled", false)
	_check(panel == null or not panel.visible, "desligar legendas esconde o painel")
	_event_bus.emit_signal(
		"caption_requested",
		&"CAPTION_SIGNATURE_OPEN",
		1.0
	)
	_check(
		panel == null or not panel.visible,
		"legenda é ignorada com a opção desligada"
	)

	_settings.call("set_haptics_enabled", true)
	_settings.set("haptic_pulse_count", 0)
	_event_bus.emit_signal("haptic_requested", 0.2, 0.5, 0.3)
	_check(
		int(_settings.get("haptic_pulse_count")) == 1,
		"vibração aceita com a opção ligada"
	)
	_settings.call("set_haptics_enabled", false)
	_event_bus.emit_signal("haptic_requested", 0.2, 0.5, 0.3)
	_check(
		int(_settings.get("haptic_pulse_count")) == 1,
		"vibração ignorada com a opção desligada"
	)

	_settings.call("set_sound_captions_enabled", true)
	_settings.call("set_haptics_enabled", true)
	hud.queue_free()
	await process_frame


## Verifica narração de lore e visibilidade da transcrição com legendas on/off.
func _test_lore_subtitles() -> void:
	var packed := load(LORE_READER_SCENE) as PackedScene
	_check(packed != null, "lore_reader.tscn carrega")

	if packed == null:
		return

	var reader := packed.instantiate()
	root.add_child(reader)
	await process_frame

	var body := reader.get_node_or_null("%BodyLabel") as RichTextLabel
	var narration := reader.get_node_or_null("NarrationPlayer") as AudioStreamPlayer
	_check(body != null, "corpo do lore existe")
	_check(narration != null, "player de narração existe")

	var stream := load(NARRATION_STREAM) as AudioStream
	_check(stream != null, "stream de teste carrega")

	var lore := LoreEntry.new()
	lore.id = &"lore_a11y"
	lore.title = "Teste de acessibilidade"
	lore.body = "Transcrição da narração."
	lore.audio = stream

	_settings.call("set_subtitles_enabled", true)
	reader.call("_show_entry", lore)
	_check(bool(body.get("visible")), "legendas ligadas mostram a transcrição")
	_check(narration.stream == stream, "narração usa o áudio do LoreEntry")

	_settings.call("set_subtitles_enabled", false)
	_check(
		not bool(body.get("visible")),
		"legendas desligadas ocultam a transcrição de lore com áudio"
	)

	var text_only := LoreEntry.new()
	text_only.id = &"lore_a11y_text"
	text_only.title = "Somente texto"
	text_only.body = "Sem áudio, o texto continua visível."
	reader.call("_show_entry", text_only)
	_check(
		bool(body.get("visible")),
		"lore sem áudio mantém o texto mesmo com legendas desligadas"
	)

	reader.call("close")
	_check(not narration.playing, "fechar o leitor interrompe a narração")

	reader.queue_free()
	await process_frame
	# Deixa o servidor de áudio liberar o playback antes de encerrar o processo.
	await create_timer(0.2, true).timeout


## Retorna true quando a ação tem um evento de teclado com a tecla informada.
func _has_key_event(action: StringName, key: int) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and int(event.physical_keycode) == key:
			return true

	return false


## Retorna true quando a ação tem um botão de gamepad com o índice informado.
func _has_joypad_button_event(action: StringName, button: int) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton and int(event.button_index) == button:
			return true

	return false


## Retorna true quando a ação mantém um eixo analógico com o valor informado.
func _has_joypad_motion_event(action: StringName, axis: int, axis_value: float) -> bool:
	for event in InputMap.action_get_events(action):
		if not event is InputEventJoypadMotion:
			continue

		if int(event.axis) == axis and is_equal_approx(float(event.axis_value), axis_value):
			return true

	return false


func _on_changed() -> void:
	_changed_count += 1


## Registra o resultado; falhas usam push_error para aparecerem no log do runner.
func _check(condition: bool, message: String) -> void:
	if condition:
		print("OK: ", message)
		return

	_failed = true
	push_error("FAIL: " + message)
