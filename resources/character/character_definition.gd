class_name CharacterDefinition
extends Resource
## Identidade e configuração data-driven de um personagem (ADR-0001).
##
## Reúne os dados lidos pelo CharacterBase na inicialização: identidade, dados de
## movimento e camadas de física. É um recurso puramente descritivo: não contém
## lógica de gameplay, não lê input e não guarda estado de sessão.


@export_group("Identidade")
## ID estável do personagem em snake_case; obrigatório para is_valid().
@export var character_id: StringName = &""
## Nome exibível em UI. Não é consultado por lógica de gameplay.
@export var display_name: String = ""
## Descrição livre para documentação/UI; sem efeito mecânico.
@export_multiline var description: String = ""

@export_group("Dados")
## Parâmetros de movimentação lidos pelo MovementComponent. Quando ausente, o
## componente usa os próprios valores de fallback exportados.
@export var movement: MovementData

@export_group("Configuração")
## Camadas de física por nome semântico (ADR-0001, seção 6): "layer" é a camada
## do corpo e "mask" a lista de camadas detectadas. Os nomes são resolvidos por
## PhysicsLayers; nunca usar bits de camada soltos.
@export var physics_layers: Dictionary = {
	"layer": &"player",
	"mask": [&"world", &"interactable", &"trigger", &"item"],
}


## Retorna true quando o recurso tem o mínimo necessário para ser usado:
## um character_id não vazio.
func is_valid() -> bool:
	return not character_id.is_empty()
