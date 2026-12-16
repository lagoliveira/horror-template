class_name SectorData
extends Resource
## Data-driven description of a loadable sector (ADR-0005).
##
## It is the contract between the LevelManager and the sector content: it does
## not know the current scene or the GameManager, and does not load anything by
## itself. The LevelManager validates, registers, and uses this data to load
## and position the Player.


## Stable sector ID (snake_case); required for is_valid().
@export var id: StringName = &""
## Sector scene; required for is_valid(). Must be a valid PackedScene.
@export var scene: PackedScene
## Display name in UI/transitions; has no loading effect.
@export var display_name: String = ""
## Music context passed to the SoundManager when entering the sector.
@export var music_context: StringName = &"gameplay"
## Map spawn_id -> position (Vector3) or spawn Node3D. The LevelManager falls
## back to the first available spawn and then to the scene's PlayerSpawn.
@export var spawn_points: Dictionary = {}
## IDs of sectors reachable from this one. Progression metadata only: concrete
## loading comes from SectorGate/LevelManager, not from here.
@export var next_sectors: Array[StringName] = []


## Returns true when the sector has a usable id and scene.
func is_valid() -> bool:
	return not id.is_empty() and scene != null
