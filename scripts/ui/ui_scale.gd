class_name UIScale
extends RefCounted
## Escala de texto da interface (S1-10).
##
## Ajusta o tamanho das fontes de controles de texto já existentes, sem tocar em
## layout, cores ou lógica. O tamanho base de cada controle é guardado em
## metadado na primeira aplicação; chamadas seguintes sempre recalculam
## `base * escala`, evitando acumular multiplicações.
##
## Uso: `UIScale.apply_tree(get_tree().root, 1.25)` ou
## `UIScale.apply_control(control, 1.25)` quando um nó entra na árvore.

## Tamanho de fonte padrão do projeto (fallback do Godot).
const BASE_FALLBACK_FONT_SIZE := 16

const META_PREFIX := "_ui_scale_base_"


## Aplica a escala em toda a subárvore a partir de root.
static func apply_tree(root: Node, scale: float) -> void:
	ThemeDB.fallback_font_size = maxi(1, roundi(BASE_FALLBACK_FONT_SIZE * scale))
	_apply_recursive(root, scale)


## Aplica a escala apenas no controle informado (usado no sinal node_added).
static func apply_control(control: Control, scale: float) -> void:
	if control == null:
		return

	if control is RichTextLabel:
		_apply_font_size(control, &"normal_font_size", scale)
		_apply_font_size(control, &"bold_font_size", scale)
		return

	if control is Label or control is Button or control is LineEdit:
		_apply_font_size(control, &"font_size", scale)


## Percorre a árvore aplicando a escala em todo Control de texto.
static func _apply_recursive(node: Node, scale: float) -> void:
	if node is Control:
		apply_control(node as Control, scale)

	for child in node.get_children():
		_apply_recursive(child, scale)


## Lê o tamanho base (override atual ou tema), guarda em metadado e reaplica o
## valor escalado como override. Idempotente por controle/propriedade.
static func _apply_font_size(control: Control, theme_name: StringName, scale: float) -> void:
	var meta_key := StringName(META_PREFIX + String(theme_name))
	var base: int

	if control.has_meta(meta_key):
		base = int(control.get_meta(meta_key))
	else:
		base = control.get_theme_font_size(theme_name)
		control.set_meta(meta_key, base)

	control.add_theme_font_size_override(theme_name, maxi(1, roundi(base * scale)))
