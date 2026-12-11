extends Node
## Destaque visual do alvo de interação (S1-13).
##
## Conecta-se a EventBus.interaction_focus_changed e aplica um overlay de
## material (fresnel aditivo) no MeshInstance3D do alvo focado. O overlay é
## um Material compartilhado (const) para não alocar por frame/por foco.
## O componente é estritamente visual: não altera interação, estado global
## nem lógica de gameplay. Pode ser desligado pelo export enabled.

@export var enabled: bool = true
## Cor e intensidade do destaque.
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


## Troca o destaque quando o alvo de foco muda. Aceita o próprio nó ou um
## ancestral que contenha MeshInstance3D (o raycast pode focar o collider).
func _on_focus_changed(target: Node) -> void:
	_clear_highlight()
	if not enabled or target == null:
		return
	var mesh := _resolve_mesh(target)
	if mesh == null:
		return
	# Não sobrescreve um overlay que não seja nosso (defensivo).
	if mesh.material_overlay != null and mesh.material_overlay != _material:
		return
	mesh.material_overlay = _material
	_focused_mesh = mesh


## Remove o overlay apenas se ainda for o material deste componente.
func _clear_highlight() -> void:
	if _focused_mesh != null and is_instance_valid(_focused_mesh):
		if _focused_mesh.material_overlay == _material:
			_focused_mesh.material_overlay = null
	_focused_mesh = null


## Localiza um MeshInstance3D no próprio alvo ou em seus descendentes.
## Alvos sem malha própria (ex.: SectorGate/Area3D) podem apontar a malha a
## destacar pelo metadado `highlight_mesh` (NodePath relativo ao alvo).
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

	# Busca rasa primeiro (caso comum: alvo com uma malha filha direta) e só
	# depois recursiva, para manter o custo baixo em alvos compostos.
	for child in target.get_children():
		if child is MeshInstance3D:
			return child as MeshInstance3D

	for node in target.find_children("*", "MeshInstance3D", true, false):
		return node as MeshInstance3D

	return null
