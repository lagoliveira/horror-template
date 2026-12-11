class_name PlayerTriggerArea
extends Area3D
## Base de volumes que reagem à entrada do Player (ADR-0004).
##
## Cuida da camada/máscara e do filtro de corpo. Subclasses implementam apenas o
## efeito em _on_player_entered(), mantendo o gatilho desacoplado do estado
## global e de qualquer componente do personagem. Não decide morte/ending.


## Configura as camadas canônicas (trigger detecta player) e conecta a detecção.
## A conexão é feita aqui para que subclasses não repliquem a fiação.
func _ready() -> void:
	collision_layer = PhysicsLayers.layer_value(&"trigger")
	collision_mask = PhysicsLayers.layer_value(&"player")
	body_entered.connect(_on_body_entered)


## Filtra a entrada por tipo Player antes de delegar ao hook da subclasse.
func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		_on_player_entered(body)


## Hook de efeito da subclasse quando o Player entra no volume. O padrão é no-op.
func _on_player_entered(_body: Node3D) -> void:
	pass
