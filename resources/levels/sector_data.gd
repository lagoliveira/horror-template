class_name SectorData
extends Resource
## Descrição data-driven de um setor carregável (ADR-0005).
##
## É o contrato entre o LevelManager e o conteúdo do setor: não conhece a cena
## atual nem o GameManager, e não carrega nada por si só. O LevelManager valida,
## registra e usa estes dados para carregar e posicionar o Player.


## ID estável do setor (snake_case); obrigatório para is_valid().
@export var id: StringName = &""
## Cena do setor; obrigatória para is_valid(). Deve ser uma PackedScene válida.
@export var scene: PackedScene
## Nome exibível em UI/transições; sem efeito de carregamento.
@export var display_name: String = ""
## Contexto de música repassado ao SoundManager ao entrar no setor.
@export var music_context: StringName = &"gameplay"
## Mapa spawn_id -> posição (Vector3) ou nó Node3D de spawn. O LevelManager cai
## para o primeiro spawn disponível e depois para o PlayerSpawn da cena.
@export var spawn_points: Dictionary = {}
## IDs de setores alcançáveis a partir deste. Apenas metadado de progressão:
## o carregamento concreto vem de SectorGate/LevelManager, não daqui.
@export var next_sectors: Array[StringName] = []


## Retorna true quando o setor tem id e cena utilizáveis.
func is_valid() -> bool:
	return not id.is_empty() and scene != null
