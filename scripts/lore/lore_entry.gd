class_name LoreEntry
extends Resource
## Texto de lore localizável, exibido pelo LoreReader (ADR-0006).
##
## Dado puro: não é renderizado nem carregado por conta própria. O ItemManager
## registra/consulta; o LoreReader recebe a instância já resolvida. Os campos de
## progressão (subject_id, required_lore_ids e ending_id) são descritivos: quem
## avalia conclusão e ending é o ItemManager/GameManager, não o recurso.


## ID estável do lore em snake_case; obrigatório para is_valid().
@export var id: StringName = &""
## ID do sujeito do lore (personagem, vítima ou evento) para agrupar entradas.
@export var subject_id: StringName = &""
## Título exibido no leitor.
@export var title: String = ""
## Corpo do texto de lore; suporta múltiplas linhas.
@export_multiline var body: String = ""
## IDs de lore que precisam estar desbloqueados para completar esta entrada.
@export var required_lore_ids: Array[StringName] = []
## Ending liberado quando esta entrada está desbloqueada e completa; vazio
## significa "nenhum ending".
@export var ending_id: StringName = &""
## Áudio opcional de narração do lore.
@export var audio: AudioStream


## Retorna true quando o lore tem o mínimo necessário: um id não vazio.
func is_valid() -> bool:
	return not id.is_empty()
