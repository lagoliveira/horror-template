extends SceneTree
## Smoke test da localização (S1-11).
##
## Executar com:
##   godot --headless --path . --script res://tests/localization_smoke.gd
##
## Cobre: carga das três traduções (pt_BR, en, es), cobertura de todas as chaves,
## paridade de marcadores de formatação, troca de locale em runtime, fallback para
## pt_BR, aplicação de tr() nas cenas e uso de chaves em recursos player-facing.
## Sai com código 0 em sucesso e 1 na primeira falha.
##
## O locale original é restaurado no fim para não contaminar outros testes.

const CSV_PATH := "res://translations/strings.csv"
const LOCALES: Array[String] = ["pt_BR", "en", "es"]
const FALLBACK_LOCALE := "pt_BR"

## Locale usado nas asserções de texto; pt_BR é o idioma-fonte.
const CHECK_LOCALE := "pt_BR"

## Cenas cujos textos de UI devem apontar para chaves existentes.
const SCENE_DIRS: Array[String] = ["res://scenes/ui", "res://scenes/levels"]

## Recursos com campos exibidos ao jogador (nome/descrição/título/corpo).
const RESOURCE_FILES: Array[String] = [
	"res://resources/items/item_a.tres",
	"res://resources/items/item_b.tres",
	"res://resources/lore/lore_a.tres",
	"res://resources/lore/lore_b.tres",
	"res://resources/levels/sector_01_data.tres",
	"res://resources/levels/sector_02_data.tres",
	"res://resources/character/player_definition.tres",
]

const RESOURCE_FIELDS: Array[String] = ["display_name", "description", "title", "body"]

var _translations: Dictionary[String, Translation] = {}
var _keys: Dictionary[String, bool] = {}
## chave -> locale -> mensagem, lida diretamente do CSV (fonte da verdade).
var _messages: Dictionary[String, Dictionary] = {}
var _original_locale := ""
var _failed: bool = false
var _format_regex := RegEx.new()


func _initialize() -> void:
	_original_locale = TranslationServer.get_locale()
	_format_regex.compile("%(?:\\d+\\$)?[-+0#]*\\d*(?:\\.\\d+)?[sdifxXoeEgGc]")
	_load_csv()

	for locale in LOCALES:
		var path := "res://translations/strings.%s.translation" % locale
		var translation := load(path) as Translation
		_check(translation != null, "tradução %s carrega" % locale)

		if translation != null:
			_translations[locale] = translation

	if _translations.size() != LOCALES.size() or _keys.is_empty():
		_finish()
		return

	_test_coverage()
	_test_placeholders()
	_test_locale_switch()
	_test_scene_keys()
	_test_resource_keys()
	_test_runtime_scene_text()

	TranslationServer.set_locale(_original_locale if not _original_locale.is_empty() else CHECK_LOCALE)
	_finish()


## Lê a planilha CSV (fonte da verdade) para chaves e textos por idioma.
func _load_csv() -> void:
	var file := FileAccess.open(CSV_PATH, FileAccess.READ)

	if file == null:
		_check(false, "CSV de tradução acessível")
		return

	var header := file.get_csv_line()
	var columns: Dictionary[String, int] = {}

	for index in header.size():
		columns[header[index]] = index

	var has_columns := columns.has("keys")

	for locale in LOCALES:
		has_columns = has_columns and columns.has(locale)

	_check(has_columns, "CSV tem colunas keys, pt_BR, en e es")

	if not has_columns:
		return

	var row_count := 0

	while not file.eof_reached():
		var row := file.get_csv_line()

		if row.size() <= columns["keys"]:
			continue

		var key := String(row[columns["keys"]]).strip_edges()

		if key.is_empty():
			continue

		row_count += 1
		_keys[key] = true

		var per_locale: Dictionary[String, String] = {}

		for locale in LOCALES:
			per_locale[locale] = String(row[columns[locale]])

		_messages[key] = per_locale

	_check(row_count > 0, "CSV tem %d chaves" % row_count)


## Confere que toda chave tem texto não vazio em todos os idiomas.
func _test_coverage() -> void:
	_check(not _keys.is_empty(), "tabela de tradução não está vazia")

	for locale in LOCALES:
		var translation: Translation = _translations[locale]
		var missing: Array[String] = []

		for key in _keys:
			var message := String(translation.get_message(key))

			if message.is_empty():
				missing.append(key)

		_check(
			missing.is_empty(),
			"%s cobre %d chaves (faltando: %s)" % [
				locale, _keys.size(), ", ".join(missing.slice(0, 5))
			]
		)

		# O binário importado deve refletir o CSV versionado.
		var drifted: Array[String] = []

		for key in _keys:
			if String(translation.get_message(key)) != String(_messages[key][locale]):
				drifted.append(key)

		_check(
			drifted.is_empty(),
			"%s carregado bate com o CSV (divergentes: %s)" % [
				locale, ", ".join(drifted.slice(0, 5))
			]
		)


## Garante que marcadores como %s e %d existem em todas as variações da chave.
func _test_placeholders() -> void:
	var mismatched: Array[String] = []

	for key in _keys:
		var expected := _placeholders(String(_messages[key][FALLBACK_LOCALE]))

		for locale in LOCALES:
			var actual := _placeholders(String(_messages[key][locale]))

			if actual != expected:
				mismatched.append("%s/%s" % [key, locale])

	_check(
		mismatched.is_empty(),
		"marcadores de formatação consistentes (divergentes: %s)" % [
			", ".join(mismatched.slice(0, 5))
		]
	)


## Extrai e ordena os marcadores de formatação de uma string.
func _placeholders(message: String) -> Array[String]:
	var found: Array[String] = []

	for result in _format_regex.search_all(message):
		found.append(result.get_string())

	found.sort()
	return found


## Troca o locale e confere tradução, fallback e restauração.
func _test_locale_switch() -> void:
	var cases := {
		"pt_BR": "Novo Jogo",
		"en": "New Game",
		"es": "Nuevo Juego",
	}

	for locale in cases:
		TranslationServer.set_locale(locale)
		_check(
			TranslationServer.translate("MENU_NEW_GAME") == cases[locale],
			"locale %s traduz MENU_NEW_GAME" % locale
		)

	TranslationServer.set_locale("fr")
	_check(
		TranslationServer.translate("MENU_NEW_GAME") == "Novo Jogo",
		"locale não suportado cai no fallback pt_BR"
	)

	TranslationServer.set_locale(CHECK_LOCALE)


## Lê os .tscn e confere que todo text/interaction_prompt é uma chave válida.
func _test_scene_keys() -> void:
	var unknown: Array[String] = []
	var keyed := 0

	for dir in SCENE_DIRS:
		for path in _list_scenes(dir):
			var file := FileAccess.open(path, FileAccess.READ)

			if file == null:
				unknown.append("%s (ilegível)" % path)
				continue

			while not file.eof_reached():
				var line := file.get_line().strip_edges()

				for field in ["text = ", "interaction_prompt = "]:
					if not line.begins_with(field):
						continue

					var value := line.trim_prefix(field).trim_prefix("\"").trim_suffix("\"")
					keyed += 1

					if not _keys.has(value):
						unknown.append("%s: %s" % [path.get_file(), value])

	_check(keyed > 0, "%d textos de cena apontam para chaves" % keyed)
	_check(
		unknown.is_empty(),
		"cenas sem texto hardcoded (suspeitos: %s)" % ", ".join(unknown.slice(0, 5))
	)


## Lista recursivamente as cenas .tscn de um diretório.
func _list_scenes(dir: String) -> Array[String]:
	var found: Array[String] = []
	var folder := DirAccess.open(dir)

	if folder == null:
		return found

	for file_name in folder.get_files():
		if file_name.ends_with(".tscn"):
			found.append(dir.path_join(file_name))

	for subdir in folder.get_directories():
		found.append_array(_list_scenes(dir.path_join(subdir)))

	return found


## Confere que os campos player-facing dos .tres guardam chaves existentes.
func _test_resource_keys() -> void:
	var unknown: Array[String] = []

	for path in RESOURCE_FILES:
		var file := FileAccess.open(path, FileAccess.READ)

		if file == null:
			unknown.append("%s (ilegível)" % path)
			continue

		while not file.eof_reached():
			var line := file.get_line().strip_edges()

			for field in RESOURCE_FIELDS:
				var prefix := field + " = \""

				if not line.begins_with(prefix):
					continue

				var value := line.trim_prefix(prefix).trim_suffix("\"")

				if not _keys.has(value):
					unknown.append("%s: %s" % [path.get_file(), value])

	_check(
		unknown.is_empty(),
		"recursos usam chaves traduzíveis (suspeitos: %s)" % [
			", ".join(unknown.slice(0, 5))
		]
	)


## Instancia o menu principal e prova que o texto da cena resolve via atr().
func _test_runtime_scene_text() -> void:
	var packed := load("res://scenes/ui/main_menu.tscn") as PackedScene
	_check(packed != null, "main_menu.tscn carrega para checagem de texto")

	if packed == null:
		return

	var menu := packed.instantiate()
	root.add_child(menu)

	var title := menu.get_node_or_null("Center/VBox/Title") as Label
	_check(title != null, "menu principal tem título")

	if title != null:
		_check(
			title.atr(title.text) == "HORROR TEMPLATE",
			"título da cena resolve a chave em pt_BR"
		)

	menu.queue_free()


func _finish() -> void:
	if _failed:
		quit(1)
		return

	print("OK: localização S1-11 validada")
	quit(0)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("OK: " + message)
		return

	_failed = true
	push_error("FALHOU: " + message)
