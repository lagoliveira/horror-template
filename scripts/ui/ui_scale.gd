class_name UIScale
extends RefCounted
## UI text scaling (S1-10).
##
## Adjusts the font sizes of existing text controls without touching
## layout, colors, or logic. Each control's base size is stored in
## metadata on first application; subsequent calls always recompute
## `base * scale`, avoiding accumulating multiplications.
##
## Usage: `UIScale.apply_tree(get_tree().root, 1.25)` or
## `UIScale.apply_control(control, 1.25)` when a node enters the tree.

## Project default font size (Godot fallback).
const BASE_FALLBACK_FONT_SIZE := 16

const META_PREFIX := "_ui_scale_base_"


## Applies the scale to the entire subtree starting at root.
static func apply_tree(root: Node, scale: float) -> void:
	ThemeDB.fallback_font_size = maxi(1, roundi(BASE_FALLBACK_FONT_SIZE * scale))
	_apply_recursive(root, scale)


## Applies the scale only to the given control (used in the node_added signal).
static func apply_control(control: Control, scale: float) -> void:
	if control == null:
		return

	if control is RichTextLabel:
		_apply_font_size(control, &"normal_font_size", scale)
		_apply_font_size(control, &"bold_font_size", scale)
		return

	if control is Label or control is Button or control is LineEdit:
		_apply_font_size(control, &"font_size", scale)


## Walks the tree applying the scale to every text Control.
static func _apply_recursive(node: Node, scale: float) -> void:
	if node is Control:
		apply_control(node as Control, scale)

	for child in node.get_children():
		_apply_recursive(child, scale)


## Reads the base size (current override or theme), stores it in metadata, and reapplies the
## scaled value as an override. Idempotent per control/property.
static func _apply_font_size(control: Control, theme_name: StringName, scale: float) -> void:
	var meta_key := StringName(META_PREFIX + String(theme_name))
	var base: int

	if control.has_meta(meta_key):
		base = int(control.get_meta(meta_key))
	else:
		base = control.get_theme_font_size(theme_name)
		control.set_meta(meta_key, base)

	control.add_theme_font_size_override(theme_name, maxi(1, roundi(base * scale)))
