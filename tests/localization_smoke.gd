extends SceneTree
## Smoke test for localization (S1-11).
##
## Run with:
##   godot --headless --path . --script res://tests/localization_smoke.gd
##
## Covers: loading the three translations (pt_BR, en, es), coverage of all keys,
## formatting placeholder parity, runtime locale switching, fallback to en,
## application of tr() in scenes, and use of keys in player-facing resources.
## Exits with code 0 on success and 1 on the first failure.
##
## The original locale is restored at the end so it doesn't contaminate other tests.

const CSV_PATH := "res://translations/strings.csv"
const LOCALES: Array[String] = ["en", "pt_BR", "es"]
const FALLBACK_LOCALE := "en"

## Locale used in text assertions; en is the source language.
const CHECK_LOCALE := "en"

## Scenes whose UI texts must point to existing keys.
const SCENE_DIRS: Array[String] = ["res://scenes/ui", "res://scenes/levels"]

## Resources with fields displayed to the player (name/description/title/body).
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
## key -> locale -> message, read directly from CSV (source of truth).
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
		_check(translation != null, "translation %s loads" % locale)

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


## Reads the CSV spreadsheet (source of truth) for keys and texts per language.
func _load_csv() -> void:
	var file := FileAccess.open(CSV_PATH, FileAccess.READ)

	if file == null:
		_check(false, "translation CSV accessible")
		return

	var header := file.get_csv_line()
	var columns: Dictionary[String, int] = {}

	for index in header.size():
		columns[header[index]] = index

	var has_columns := columns.has("keys")

	for locale in LOCALES:
		has_columns = has_columns and columns.has(locale)

	_check(has_columns, "CSV has keys, en, pt_BR, and es columns")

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

	_check(row_count > 0, "CSV has %d keys" % row_count)


## Checks that every key has non-empty text in all languages.
func _test_coverage() -> void:
	_check(not _keys.is_empty(), "translation table is not empty")

	for locale in LOCALES:
		var translation: Translation = _translations[locale]
		var missing: Array[String] = []

		for key in _keys:
			var message := String(translation.get_message(key))

			if message.is_empty():
				missing.append(key)

		_check(
			missing.is_empty(),
			"%s covers %d keys (missing: %s)" % [
				locale, _keys.size(), ", ".join(missing.slice(0, 5))
			]
		)

		# The imported binary must reflect the versioned CSV.
		var drifted: Array[String] = []

		for key in _keys:
			if String(translation.get_message(key)) != String(_messages[key][locale]):
				drifted.append(key)

		_check(
			drifted.is_empty(),
			"%s loaded matches the CSV (divergent: %s)" % [
				locale, ", ".join(drifted.slice(0, 5))
			]
		)


## Ensures placeholders like %s and %d exist in all variations of the key.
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
		"formatting placeholders consistent (divergent: %s)" % [
			", ".join(mismatched.slice(0, 5))
		]
	)


## Extracts and sorts the formatting placeholders from a string.
func _placeholders(message: String) -> Array[String]:
	var found: Array[String] = []

	for result in _format_regex.search_all(message):
		found.append(result.get_string())

	found.sort()
	return found


## Switches the locale and checks translation, fallback, and restoration.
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
			"locale %s translates MENU_NEW_GAME" % locale
		)

	TranslationServer.set_locale("fr")
	_check(
		TranslationServer.translate("MENU_NEW_GAME") == "New Game",
		"unsupported locale falls back to en"
	)

	TranslationServer.set_locale(CHECK_LOCALE)


## Reads the .tscn files and checks that every text/interaction_prompt is a valid key.
func _test_scene_keys() -> void:
	var unknown: Array[String] = []
	var keyed := 0

	for dir in SCENE_DIRS:
		for path in _list_scenes(dir):
			var file := FileAccess.open(path, FileAccess.READ)

			if file == null:
				unknown.append("%s (unreadable)" % path)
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

	_check(keyed > 0, "%d scene texts point to keys" % keyed)
	_check(
		unknown.is_empty(),
		"scenes without hardcoded text (suspects: %s)" % ", ".join(unknown.slice(0, 5))
	)


## Recursively lists the .tscn scenes in a directory.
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


## Checks that player-facing fields of .tres files store existing keys.
func _test_resource_keys() -> void:
	var unknown: Array[String] = []

	for path in RESOURCE_FILES:
		var file := FileAccess.open(path, FileAccess.READ)

		if file == null:
			unknown.append("%s (unreadable)" % path)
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
		"resources use translatable keys (suspects: %s)" % [
			", ".join(unknown.slice(0, 5))
		]
	)


## Instantiates the main menu and proves the scene text resolves via atr().
func _test_runtime_scene_text() -> void:
	var packed := load("res://scenes/ui/main_menu.tscn") as PackedScene
	_check(packed != null, "main_menu.tscn loads for text check")

	if packed == null:
		return

	var menu := packed.instantiate()
	root.add_child(menu)

	var title := menu.get_node_or_null("Center/VBox/Title") as Label
	_check(title != null, "main menu has title")

	if title != null:
		_check(
			title.atr(title.text) == "HORROR TEMPLATE",
			"scene title resolves the key in en"
		)

	menu.queue_free()


func _finish() -> void:
	if _failed:
		quit(1)
		return

	print("OK: localization S1-11 validated")
	quit(0)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("OK: " + message)
		return

	_failed = true
	push_error("FAIL: " + message)
