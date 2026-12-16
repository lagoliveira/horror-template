extends Node
## Item registry, idempotent collection, and lore lookup (ADR-0006).
##
## Owns the item data and the collected/unlocked set for the session. Does not
## open UI, touch audio, or alter the scene; the lore corpus is composed of
## LoreEntry resources and is only queried here. Ending progression belongs to
## the GameManager; sectors belong to the LevelManager.


var _items: Dictionary[StringName, ItemDefinition] = {}
var _collected: Dictionary[StringName, bool] = {}

var _lore_entries: Dictionary[StringName, LoreEntry] = {}
var _unlocked_lore: Dictionary[StringName, bool] = {}


## Registers an item definition and its lore entries. Null or invalid
## definitions (without an id) are ignored, logging an error instead of failing
## silently.
func register_item(definition: ItemDefinition) -> void:
	if definition == null or not definition.is_valid():
		push_error("Invalid ItemDefinition cannot be registered.")
		return

	_items[definition.id] = definition

	for lore_entry in definition.lore_entries:
		if lore_entry != null:
			register_lore(lore_entry)


## Returns the definition registered for item_id, or null if unknown.
func get_item(item_id: StringName) -> ItemDefinition:
	return _items.get(item_id)


## Collects an item idempotently. Returns false (without emitting signals) if the
## item was already collected or is unknown. On the first collection, marks it as
## collected, emits EventBus.item_collected, and unlocks the associated lore.
func collect(item_id: StringName) -> bool:
	if _collected.get(item_id, false):
		return false

	var definition: ItemDefinition = _items.get(item_id)

	if definition == null:
		push_warning("Unknown item cannot be collected: %s" % item_id)
		return false

	_collected[item_id] = true
	EventBus.item_collected.emit(item_id)

	for lore_entry in definition.lore_entries:
		if lore_entry != null:
			unlock_lore(lore_entry.id)

	return true


## Returns true if the item has already been collected in this session.
func has_collected(item_id: StringName) -> bool:
	return _collected.get(item_id, false)


## Returns how many item definitions are registered.
func get_registered_item_count() -> int:
	return _items.size()


## Returns how many items have been collected in this session.
func get_collected_item_count() -> int:
	return _collected.size()


## Returns how many lore entries are registered.
func get_registered_lore_count() -> int:
	return _lore_entries.size()


## Returns how many lore entries have been unlocked in this session.
func get_unlocked_lore_count() -> int:
	return _unlocked_lore.size()


## Registers a lore entry for lookup. Ignores null/invalid entries.
## Registration does not unlock it; unlock_lore() does that on collection.
func register_lore(lore_entry: LoreEntry) -> void:
	if lore_entry == null or not lore_entry.is_valid():
		push_error("Invalid LoreEntry cannot be registered.")
		return

	_lore_entries[lore_entry.id] = lore_entry


## Returns the LoreEntry registered for lore_id, or null if unknown.
func get_lore_entry(lore_id: StringName) -> LoreEntry:
	return _lore_entries.get(lore_id)


## Unlocks a lore entry idempotently. Returns false if the lore is unknown or was
## already unlocked. On the first unlock, emits EventBus.lore_unlocked.
func unlock_lore(lore_id: StringName) -> bool:
	if not _lore_entries.has(lore_id):
		push_warning("Unknown lore cannot be unlocked: %s" % lore_id)
		return false

	if _unlocked_lore.get(lore_id, false):
		return false

	_unlocked_lore[lore_id] = true
	EventBus.lore_unlocked.emit(lore_id)
	return true


## Returns true if the lore has already been unlocked in this session.
func has_lore(lore_id: StringName) -> bool:
	return _unlocked_lore.get(lore_id, false)


## Returns true when the lore is unlocked and all its required_lore_ids are also
## unlocked. Unknown or locked lore is incomplete.
func is_lore_complete(lore_id: StringName) -> bool:
	if not has_lore(lore_id):
		return false

	var lore_entry: LoreEntry = _lore_entries.get(lore_id)

	if lore_entry == null:
		return false

	for required_id in lore_entry.required_lore_ids:
		if not has_lore(required_id):
			return false

	return true


## Returns the ending_ids whose lore entries are unlocked and complete, without
## duplicates. The GameManager uses this query to evaluate progression.
func get_ready_ending_ids() -> Array[StringName]:
	var endings: Array[StringName] = []

	for key in _unlocked_lore:
		var lore_id: StringName = key
		var lore_entry: LoreEntry = _lore_entries.get(lore_id)

		if lore_entry == null or lore_entry.ending_id.is_empty():
			continue

		if is_lore_complete(lore_id) and not endings.has(lore_entry.ending_id):
			endings.append(lore_entry.ending_id)

	return endings


## Clears the session's collection and lore progress. Keeps the data records
## (items and lore), which are reloaded with the scene.
func reset_session() -> void:
	_collected.clear()
	_unlocked_lore.clear()
