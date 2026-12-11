extends Node
## Registro de itens, coleta idempotente e lookup de lore (ADR-0006).
##
## Dono dos dados de itens e do conjunto coletado/desbloqueado da sessão. Não
## abre UI, não toca áudio e não altera cena; o corpus de lore é composto por
## recursos LoreEntry e aqui só é consultado. Progressão de endings pertence ao
## GameManager; setores pertencem ao LevelManager.


var _items: Dictionary[StringName, ItemDefinition] = {}
var _collected: Dictionary[StringName, bool] = {}

var _lore_entries: Dictionary[StringName, LoreEntry] = {}
var _unlocked_lore: Dictionary[StringName, bool] = {}


## Registra uma definição de item e suas entradas de lore. Ignora definições
## nulas ou inválidas (sem id), registrando erro em vez de falhar em silêncio.
func register_item(definition: ItemDefinition) -> void:
	if definition == null or not definition.is_valid():
		push_error("ItemDefinition inválida não pode ser registrada.")
		return

	_items[definition.id] = definition

	for lore_entry in definition.lore_entries:
		if lore_entry != null:
			register_lore(lore_entry)


## Retorna a definição registrada para item_id, ou null se desconhecida.
func get_item(item_id: StringName) -> ItemDefinition:
	return _items.get(item_id)


## Coleta um item de forma idempotente. Retorna false (sem emitir sinais) se o
## item já foi coletado ou é desconhecido. Na primeira coleta, marca como
## coletado, emite EventBus.item_collected e desbloqueia o lore associado.
func collect(item_id: StringName) -> bool:
	if _collected.get(item_id, false):
		return false

	var definition: ItemDefinition = _items.get(item_id)

	if definition == null:
		push_warning("Item desconhecido não pode ser coletado: %s" % item_id)
		return false

	_collected[item_id] = true
	EventBus.item_collected.emit(item_id)

	for lore_entry in definition.lore_entries:
		if lore_entry != null:
			unlock_lore(lore_entry.id)

	return true


## Retorna true se o item já foi coletado nesta sessão.
func has_collected(item_id: StringName) -> bool:
	return _collected.get(item_id, false)


## Retorna quantas definições de item estão registradas.
func get_registered_item_count() -> int:
	return _items.size()


## Retorna quantos itens foram coletados nesta sessão.
func get_collected_item_count() -> int:
	return _collected.size()


## Retorna quantas entradas de lore estão registradas.
func get_registered_lore_count() -> int:
	return _lore_entries.size()


## Retorna quantas entradas de lore foram desbloqueadas nesta sessão.
func get_unlocked_lore_count() -> int:
	return _unlocked_lore.size()


## Registra uma entrada de lore para lookup. Ignora entradas nulas/inválidas.
## O registro não a desbloqueia; isso é feito por unlock_lore() na coleta.
func register_lore(lore_entry: LoreEntry) -> void:
	if lore_entry == null or not lore_entry.is_valid():
		push_error("LoreEntry inválida não pode ser registrada.")
		return

	_lore_entries[lore_entry.id] = lore_entry


## Retorna a LoreEntry registrada para lore_id, ou null se desconhecida.
func get_lore_entry(lore_id: StringName) -> LoreEntry:
	return _lore_entries.get(lore_id)


## Desbloqueia uma entrada de lore de forma idempotente. Retorna false se o lore
## é desconhecido ou já estava desbloqueado. Na primeira vez, emite
## EventBus.lore_unlocked.
func unlock_lore(lore_id: StringName) -> bool:
	if not _lore_entries.has(lore_id):
		push_warning("Lore desconhecido não pode ser desbloqueado: %s" % lore_id)
		return false

	if _unlocked_lore.get(lore_id, false):
		return false

	_unlocked_lore[lore_id] = true
	EventBus.lore_unlocked.emit(lore_id)
	return true


## Retorna true se o lore já foi desbloqueado nesta sessão.
func has_lore(lore_id: StringName) -> bool:
	return _unlocked_lore.get(lore_id, false)


## Retorna true quando o lore está desbloqueado e todos os required_lore_ids
## também estão desbloqueados. Lore desconhecido ou bloqueado é incompleto.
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


## Retorna os ending_ids cujas entradas de lore estão desbloqueadas e completas,
## sem duplicatas. O GameManager usa esta consulta para avaliar a progressão.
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


## Zera o progresso de coleta e lore da sessão. Mantém os registros de dados
## (itens e lore), que são recarregados com a cena.
func reset_session() -> void:
	_collected.clear()
	_unlocked_lore.clear()
