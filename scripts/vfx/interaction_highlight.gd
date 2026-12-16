extends Node
## Visual highlight for the interaction target (S1-13).
##
## Connects to EventBus.interaction_focus_changed and applies a material
## overlay (additive fresnel) on the focused target's MeshInstance3D. The overlay
## is a shared Material (const) to avoid allocating per frame/per focus.
## The component is strictly visual: it does not change interaction, global state,
## or gameplay logic. It can be disabled via the enabled export.

@export var enabled: bool = true
## Highlight color and intensity.
@export var highlight_color: Color = Color(0.95, 0.86, 0.55, 0.55)

const SHADER: Shader = preload("res://assets/shaders/interaction_highlight.gdshader")

var _material: ShaderMaterial
var _focused_mesh: MeshInstance3D


func _ready() -> void:
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("highlight_color", highlight_color)
	EventBus.interaction_focus_changed.connect(_on_focus_changed)


func _exit_tree() -> void:
	_clear_highlight()
	if EventBus.interaction_focus_changed.is_connected(_on_focus_changed):
		EventBus.interaction_focus_changed.disconnect(_on_focus_changed)


## Switches the highlight when the focus target changes. Accepts the node itself or an
## ancestor that contains a MeshInstance3D (the raycast may focus the collider).
func _on_focus_changed(target: Node) -> void:
	_clear_highlight()
	if not enabled or target == null:
		return
	var mesh := _resolve_mesh(target)
	if mesh == null:
		return
	# Does not overwrite an overlay that is not ours (defensive).
	if mesh.material_overlay != null and mesh.material_overlay != _material:
		return
	mesh.material_overlay = _material
	_focused_mesh = mesh


## Removes the overlay only if it is still this component's material.
func _clear_highlight() -> void:
	if _focused_mesh != null and is_instance_valid(_focused_mesh):
		if _focused_mesh.material_overlay == _material:
			_focused_mesh.material_overlay = null
	_focused_mesh = null


## Finds a MeshInstance3D on the target itself or its descendants.
## Targets without their own mesh (e.g. SectorGate/Area3D) can point to the mesh to
## highlight via the `highlight_mesh` metadata (NodePath relative to the target).
func _resolve_mesh(target: Node) -> MeshInstance3D:
	if target is MeshInstance3D:
		return target as MeshInstance3D

	var meta: Variant = null

	if target.has_meta(&"highlight_mesh"):
		meta = target.get_meta(&"highlight_mesh")

	if meta is NodePath:
		var node := target.get_node_or_null(meta as NodePath)

		if node is MeshInstance3D:
			return node as MeshInstance3D

	# Search shallow first (common case: target with a direct mesh child) and only
	# then recursively, to keep cost low on composite targets.
	for child in target.get_children():
		if child is MeshInstance3D:
			return child as MeshInstance3D

	for node in target.find_children("*", "MeshInstance3D", true, false):
		return node as MeshInstance3D

	return null
