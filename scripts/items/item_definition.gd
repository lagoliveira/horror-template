class_name ItemDefinition
extends Resource
## Dados de um item narrativo ou utilitário (ADR-0006).
##
## Recurso puramente descritivo: não coleta, não equipa e não abre UI. O
## ItemManager registra/consulta, o PickupItem dispara a coleta e o ItemComponent
## apresenta a cena visual.


## ID estável do item em snake_case; obrigatório para is_valid().
@export var id: StringName = &""
## Nome exibível em UI.
@export var display_name: String = ""
## Descrição para UI/lore; texto livre.
@export_multiline var description: String = ""
## Ícone para UI (inventário/leitor), quando houver.
@export var icon: Texture2D
## Cena visual instanciada pelo ItemComponent ao equipar o item.
@export var world_scene: PackedScene
## Entradas de lore registradas/desbloqueadas junto com o item.
@export var lore_entries: Array[LoreEntry] = []


## Retorna true quando o item tem o mínimo necessário: um id não vazio.
func is_valid() -> bool:
	return not id.is_empty()
