extends SceneTree
## Smoke test das preferências e do painel de opções (S1-08).
##
## Executar com:
##   godot --headless --path . --script res://tests/settings_smoke.gd
##
## Cobre: valores padrão e limites, aplicação de volume nos buses, sinal de
## mudança, persistência em user://settings.cfg, restauração de padrões e a cena
## reutilizável de opções (sliders construídos, abrir/fechar). Sai com código 0
## em sucesso e 1 na primeira falha.
##
## O teste salva e restaura os valores originais para não contaminar sessões
## reais nem outros testes.

const OPTIONS_SCENE := "res://scenes/ui/options_menu.tscn"
const MUSIC_BUS := &"Music"

var _settings: Node
var _failed: bool = false
var _changed_count: int = 0


func _initialize() -> void:
	_settings = root.get_node_or_null("SettingsManager")
	_check(_settings != null, "SettingsManager disponível")

	if _settings == null:
		_finish()
		return

	_settings.changed.connect(_on_changed)
	_run()


func _run() -> void:
	# Um frame garante que o _ready do autoload já capturou os volumes do layout.
	await process_frame

	var snapshot := _snapshot()
	_test_limits(snapshot)
	_test_bus_apply(snapshot)
	_test_language()
	await _test_persistence(snapshot)
	await _test_options_scene()
	_restore(snapshot)

	await process_frame

	if _failed:
		quit(1)
		return

	print("OK: preferências S1-08 validadas")
	quit(0)


## Guarda todos os valores atuais para restaurar no fim do teste.
func _snapshot() -> Dictionary:
	return {
		"look_sensitivity": float(_settings.get("look_sensitivity")),
		"invert_y": bool(_settings.get("invert_y")),
		"field_of_view": float(_settings.get("field_of_view")),
		"master": float(_settings.call("get_bus_volume", &"Master")),
		"music": float(_settings.call("get_bus_volume", MUSIC_BUS)),
		"language": String(_settings.get("language")),
	}


## Restaura o snapshot e grava, deixando o arquivo de usuário como estava.
func _restore(snapshot: Dictionary) -> void:
	_settings.call("set_look_sensitivity", snapshot["look_sensitivity"])
	_settings.call("set_invert_y", snapshot["invert_y"])
	_settings.call("set_field_of_view", snapshot["field_of_view"])
	_settings.call("set_bus_volume", &"Master", snapshot["master"])
	_settings.call("set_bus_volume", MUSIC_BUS, snapshot["music"])
	_settings.call("set_language", snapshot["language"])
	_settings.call("save_settings")


## Confere que os setters respeitam os limites e emitem `changed`.
func _test_limits(snapshot: Dictionary) -> void:
	_changed_count = 0
	_settings.call("set_look_sensitivity", 99.0)
	_check(
		is_equal_approx(float(_settings.get("look_sensitivity")), 3.0),
		"sensibilidade acima do máximo é limitada"
	)
	_settings.call("set_look_sensitivity", 0.0)
	_check(
		is_equal_approx(float(_settings.get("look_sensitivity")), 0.25),
		"sensibilidade abaixo do mínimo é limitada"
	)
	_settings.call("set_field_of_view", 500.0)
	_check(
		is_equal_approx(float(_settings.get("field_of_view")), 100.0),
		"FOV acima do máximo é limitado"
	)
	_settings.call("set_field_of_view", 1.0)
	_check(
		is_equal_approx(float(_settings.get("field_of_view")), 60.0),
		"FOV abaixo do mínimo é limitado"
	)
	_settings.call("set_invert_y", true)
	_check(bool(_settings.get("invert_y")), "inverter Y liga a preferência")
	_check(_changed_count > 0, "mudanças emitem o sinal changed")

	_settings.call("set_look_sensitivity", snapshot["look_sensitivity"])
	_settings.call("set_field_of_view", snapshot["field_of_view"])
	_settings.call("set_invert_y", snapshot["invert_y"])


## Confere que o volume linear vira dB sobre o layout e que 0% silencia o bus.
func _test_bus_apply(snapshot: Dictionary) -> void:
	var index := AudioServer.get_bus_index(MUSIC_BUS)
	_check(index >= 0, "bus Music existe para o teste de volume")

	if index < 0:
		return

	var base_db := AudioServer.get_bus_volume_db(index)
	_settings.call("set_bus_volume", MUSIC_BUS, 0.5)
	var half_db := AudioServer.get_bus_volume_db(index)
	_check(
		is_equal_approx(half_db, base_db + linear_to_db(0.5)),
		"50% aplica -6 dB sobre o volume do layout"
	)
	_check(not AudioServer.is_bus_mute(index), "50% não silencia o bus")

	_settings.call("set_bus_volume", MUSIC_BUS, 0.0)
	_check(AudioServer.is_bus_mute(index), "0% silencia o bus")

	_settings.call("set_bus_volume", MUSIC_BUS, snapshot["music"])
	_check(not AudioServer.is_bus_mute(index), "restaurar volume reativa o bus")


## Confere a troca de idioma, a lista suportada e a recusa de códigos inválidos.
func _test_language() -> void:
	_check(
		_settings.call("get_supported_languages").size() == 3,
		"três idiomas suportados"
	)
	_check(bool(_settings.call("set_language", "en")), "set_language aceita en")
	_check(TranslationServer.get_locale() == "en", "locale en é aplicado")
	_check(
		not bool(_settings.call("set_language", "xx")),
		"set_language recusa locale não suportado"
	)
	_check(
		String(_settings.get("language")) == "en",
		"locale inválido não altera o idioma atual"
	)
	_settings.call("set_language", "pt_BR")


## Grava valores, altera a memória e recarrega do arquivo para provar persistência.
func _test_persistence(snapshot: Dictionary) -> void:
	_settings.call("set_look_sensitivity", 1.5)
	_settings.call("set_invert_y", true)
	_settings.call("set_field_of_view", 82.0)
	_settings.call("set_bus_volume", MUSIC_BUS, 0.42)
	_settings.call("set_language", "es")
	_settings.call("save_settings")

	_settings.call("set_look_sensitivity", 1.0)
	_settings.call("set_invert_y", false)
	_settings.call("set_field_of_view", 75.0)
	_settings.call("set_bus_volume", MUSIC_BUS, 1.0)
	_settings.call("set_language", "pt_BR")

	_settings.call("load_settings")

	_check(
		is_equal_approx(float(_settings.get("look_sensitivity")), 1.5),
		"persistência restaura a sensibilidade"
	)
	_check(bool(_settings.get("invert_y")), "persistência restaura a inversão de Y")
	_check(
		is_equal_approx(float(_settings.get("field_of_view")), 82.0),
		"persistência restaura o FOV"
	)
	_check(
		is_equal_approx(float(_settings.call("get_bus_volume", MUSIC_BUS)), 0.42),
		"persistência restaura o volume do bus"
	)
	_check(
		String(_settings.get("language")) == "es",
		"persistência restaura o idioma"
	)
	_check(TranslationServer.get_locale() == "es", "load_settings aplica o idioma")

	_settings.call("reset_defaults")
	_check(
		is_equal_approx(float(_settings.get("look_sensitivity")), 1.0)
		and is_equal_approx(float(_settings.get("field_of_view")), 75.0)
		and not bool(_settings.get("invert_y")),
		"reset restaura os padrões de input/câmera"
	)
	_check(
		is_equal_approx(float(_settings.call("get_bus_volume", MUSIC_BUS)), 1.0),
		"reset restaura o volume padrão"
	)
	_check(
		String(_settings.get("language")) == "pt_BR",
		"reset restaura o idioma padrão"
	)

	_restore(snapshot)
	await process_frame


## Instancia a cena de opções, confere os controles construídos e o abrir/fechar.
func _test_options_scene() -> void:
	var packed := load(OPTIONS_SCENE) as PackedScene
	_check(packed != null, "options_menu.tscn carrega")

	if packed == null:
		return

	var options := packed.instantiate()
	root.add_child(options)
	await process_frame

	var audio_rows := options.get_node_or_null("%AudioRows") as VBoxContainer
	var controls_rows := options.get_node_or_null("%ControlsRows") as VBoxContainer
	var accessibility_rows := options.get_node_or_null("%AccessibilityRows") as VBoxContainer
	_check(audio_rows != null, "aba de áudio existe")
	_check(audio_rows != null and audio_rows.get_child_count() == 8, "8 controles de áudio")
	_check(
		controls_rows != null and controls_rows.get_child_count() == 8,
		"8 ações remapeáveis"
	)

	var first_control_row: HBoxContainer = null

	if controls_rows != null:
		first_control_row = controls_rows.get_child(0) as HBoxContainer

	_check(first_control_row != null, "linha de controle existe")
	_check(
		first_control_row != null and first_control_row.get_child_count() == 3,
		"linha de controle tem ação, teclado e gamepad"
	)
	_check(
		accessibility_rows != null and accessibility_rows.get_child_count() == 3,
		"3 controles de acessibilidade"
	)

	var language_option := options.get_node_or_null("%LanguageOption") as OptionButton
	_check(language_option != null, "seletor de idioma existe")
	_check(
		language_option != null and language_option.item_count == 4,
		"seletor de idioma tem automático + 3 idiomas"
	)

	options.call("_on_language_selected", 2)
	_check(
		String(_settings.get("language")) == "en",
		"seletor troca o idioma para en"
	)
	_check(TranslationServer.get_locale() == "en", "seletor aplica o locale en")
	options.call("_on_language_selected", 1)

	var closed := [false]
	options.closed.connect(func() -> void: closed[0] = true)

	_check(not options.visible, "painel começa oculto")
	options.call("open")
	_check(options.visible, "open mostra o painel")

	options.call("close")
	_check(not options.visible, "close oculta o painel")
	_check(closed[0], "close emite sinal closed")

	options.queue_free()
	await process_frame


func _on_changed() -> void:
	_changed_count += 1


## Encerra quando o autoload não existe (falha de instalação).
func _finish() -> void:
	quit(1)


## Registra o resultado; falhas usam push_error para aparecerem no log do runner.
func _check(condition: bool, message: String) -> void:
	if condition:
		print("OK: ", message)
		return

	_failed = true
	push_error("FAIL: " + message)
