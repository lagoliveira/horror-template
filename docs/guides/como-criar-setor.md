# How to create a sector

This guide walks through the complete path to add a playable area to the template:
build the 3D scene, describe the sector in a `SectorData`, register it in the
`LevelManager`, and wire the entrance/exit doors.

> Code references: `resources/levels/sector_data.gd`,
> `scripts/main/level_manager.gd`, `scripts/environment/sector_gate.gd`.
> Ready-made examples: `scenes/levels/sector_01.tscn` and `sector_02.tscn`.

## 1. Create the sector scene

1. Duplicate `scenes/levels/sector_01.tscn` and rename it to
   `scenes/levels/sector_03.tscn`.
2. Rename the root node to something unique, for example `Sector03`.
3. Adjust geometry, collisions, materials, and lights.

Rules the scene must follow:

- The root is a `Node3D` and the scene is self-contained: the `LevelManager`
  instantiates it inside `LevelContainer`, without passing references.
- Walls and floor are `StaticBody3D` on the `world` layer (bit 1). Copy the
  settings from existing `StaticBody3D` nodes instead of defining loose numbers.
- No `change_scene()` inside the scene. Transitions go through `SectorGate` →
  `LevelManager` → `GameManager` (ADR-0005).
- Keep at most **3 shadow-casting lights** per sector and use `shadow_enabled =
  false` on fill lights. The budget is 60 FPS @1080p
  (`production/reports/polish-01-performance.md`).
- The sector origin is the reference point for spawns. Place content around
  `(0, 0, 0)` to make `spawn_points` easier to adjust.

## 2. Declare the spawns

A spawn is the point where the Player appears when entering the sector. You can
use an explicit `Vector3` (simpler) or a `Node3D` node in the scene (more visual).

```gdscript
# resources/levels/sector_03_data.tres (spawn_points field)
spawn_points = {
	&"default": Vector3(0, 0.1, 8),
	&"from_sector_02": Vector3(0, 0.1, -10),
}
```

- `default` is used when the gate does not specify another spawn.
- Always include `default`; if the requested ID does not exist, the `LevelManager`
  falls back to the first spawn in the dictionary and then to the `PlayerSpawn` in
  `game.tscn`.
- The spawn Y must be above the floor (the Player has collision and gravity).
- If you prefer nodes, add a `Marker3D` to the scene and point the dictionary
  value to the node path.

## 3. Create the `SectorData`

Create `resources/levels/sector_03_data.tres` with the script
`res://resources/levels/sector_data.gd`:

```gdscript
[gd_resource type="Resource" script_class="SectorData" format=3]

[ext_resource type="PackedScene" path="res://scenes/levels/sector_03.tscn" id="1_scene"]
[ext_resource type="Script" path="res://resources/levels/sector_data.gd" id="2_data"]

[resource]
script = ExtResource("2_data")
id = &"sector_03"
scene = ExtResource("1_scene")
display_name = "Sector 03 — Basement"
music_context = &"gameplay"
spawn_points = {
&"default": Vector3(0, 0.1, 8),
&"from_sector_02": Vector3(0, 0.1, -10)
}
next_sectors = Array[StringName]([&"sector_02"])
```

Fields:

| Field | Required | Use |
|---|---|---|
| `id` | Yes | Stable `snake_case` ID; this is the key used by gates and saves. |
| `scene` | Yes | Sector `PackedScene`. |
| `display_name` | No | Name for UI/transitions. |
| `music_context` | No | Context sent to the `SoundManager` on entry (default `gameplay`). |
| `spawn_points` | Recommended | Map `spawn_id -> Vector3` or `Node3D`. |
| `next_sectors` | No | Progression metadata; does not load anything by itself. |

`id` and `scene` must be filled for `SectorData.is_valid()` to accept the
registration.

## 4. Register in the `LevelManager`

Open `scenes/main/game.tscn`, select the `LevelManager` node, and add the new
`.tres` to the `Sectors` array, alongside `sector_01_data.tres` and
`sector_02_data.tres`.

The `LevelManager` validates each `SectorData` in `_ready()`; an invalid resource
or duplicate ID is refused with an error. If you prefer to register in code (for
example in a test scene):

```gdscript
@onready var level_manager: Node = $LevelManager

func _ready() -> void:
	var data := load("res://resources/levels/sector_03_data.tres") as SectorData
	if not level_manager.try_register_sector(data):
		push_error("Invalid or duplicate SectorData.")
```

Use `try_register_sector()` in tests to avoid an expected error; the
`tools/validate.sh` gate fails on any `ERROR`.

## 5. Wire the doors

Add an `Area3D` with the script `scripts/environment/sector_gate.gd` to the
source sector scene:

```gdscript
[node name="GateToSector03" type="Area3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1.4, -11.85)
script = ExtResource("1_gate")
metadata/highlight_mesh = NodePath("../DoorPanel")
target_sector_id = &"sector_03"
target_spawn_id = &"from_sector_02"
requires_interaction = true
interaction_prompt = "Go down"

[node name="CollisionShape3D" type="CollisionShape3D" parent="GateToSector03"]
shape = SubResource("BoxShape3D_gate")
```

- `target_sector_id` must exist in the `LevelManager`.
- `target_spawn_id` must exist in the target sector's `spawn_points`.
- `requires_interaction = true` shows the prompt and requires `interact()`; `false`
  transitions on touch.
- `metadata/highlight_mesh` is optional: it points to the mesh that receives the
  visual highlight from the interaction component.
- Also place a return gate in the new sector, pointing to the previous sector
  and to a suitable spawn.

## 6. Test

```bash
# Full gate (imports, boots, runs tests; fails on ERROR/WARNING)
tools/validate.sh

# If you added coverage in tests/content_smoke.gd
godot --headless --path . --script res://tests/content_smoke.gd
```

Manual checklist in the game:

1. `New Game` loads `sector_01` with no console errors.
2. Walk to the gate, see the prompt, and interact.
3. The fade happens, the new sector loads, and the Player appears at the correct spawn.
4. Go back through the return gate and confirm that the previous sector was unloaded
   (no duplicate nodes in `LevelContainer`).
5. Open pause and resume: the sector transition must not stay "stuck".

## Common errors

| Symptom | Probable cause |
|---|---|
| `Invalid SectorData` on boot | Empty `id` or undefined `scene`. |
| Player falls through the floor | Spawn below the floor or floor without collision on the `world` layer. |
| Gate does not respond | `target_sector_id` not registered or wrong collision mask. |
| Player appears in the wrong place | Nonexistent `target_spawn_id`; the fallback used another spawn. |
| Low FPS in the sector | Too many shadow-casting lights or dense meshes; review the budget. |
