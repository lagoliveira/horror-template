class_name LoreEntry
extends Resource
## Localizable lore text displayed by LoreReader (ADR-0006).
##
## Pure data: it is not rendered or loaded on its own. ItemManager
## registers/queries it; LoreReader receives the already resolved instance. The progression fields
## (subject_id, required_lore_ids, and ending_id) are descriptive: ItemManager/GameManager
## evaluates completion and ending, not the resource.


## Stable lore ID in snake_case; required for is_valid().
@export var id: StringName = &""
## Lore subject ID (character, victim, or event) for grouping entries.
@export var subject_id: StringName = &""
## Title displayed in the reader.
@export var title: String = ""
## Lore text body; supports multiple lines.
@export_multiline var body: String = ""
## Lore IDs that must be unlocked to complete this entry.
@export var required_lore_ids: Array[StringName] = []
## Ending unlocked when this entry is unlocked and complete; empty
## means "no ending".
@export var ending_id: StringName = &""
## Optional lore narration audio.
@export var audio: AudioStream


## Returns true when the lore has the required minimum: a non-empty id.
func is_valid() -> bool:
	return not id.is_empty()
