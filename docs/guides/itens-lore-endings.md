# Items, lore, and endings

This guide covers the template's narrative content: how to create a collectible
item, a lore entry, a death trigger, and an ending — including the progression
that automatically triggers an ending when the required lore is unlocked.

> References: `scripts/items/item_definition.gd`, `scripts/lore/lore_entry.gd`,
> `scripts/items/pickup_item.gd`, `scripts/autoload/item_manager.gd`,
> `scripts/autoload/game_manager.gd`, ADR-0004 and ADR-0006.
> Ready-made examples: `resources/items/item_a.tres`, `resources/lore/lore_a.tres`,
> `scenes/levels/sector_01.tscn` (items and `DeathTrigger`),
> `scenes/levels/sector_02.tscn` (`EndingTrigger`).

## 1. Understand the flow

```
PickupItem.interact()
   └─ ItemManager.collect(item_id)
        ├─ EventBus.item_collected
        └─ ItemManager.unlock_lore(...) for each lore_entries
             └─ EventBus.lore_unlocked
                  └─ GameManager._on_lore_unlocked()
                       └─ ItemManager.get_ready_ending_ids()
                            └─ GameManager.trigger_ending() if an ending is ready
```

- The `ItemManager` stores the data and session progress; it does not open UI or
  play audio.
- The `LoreReader` listens for `lore_unlocked`, pauses the game, displays the text,
  and plays optional narration (`LoreEntry.audio`) on the `UI` bus.
- The `GameManager` evaluates endings by querying the `ItemManager`; the physical
  trigger (`EndingTrigger`) only declares the ID.
- Everything is per session: `reset_session()` clears collection/lore on restart.

## 2. Create a lore entry

Create `resources/lore/lore_c.tres`:

```gdscript
[gd_resource type="Resource" script_class="LoreEntry" format=3]

[ext_resource type="Script" path="res://scripts/lore/lore_entry.gd" id="1_lore"]

[resource]
script = ExtResource("1_lore")
id = &"lore_c"
subject_id = &"subsolo"
title = "Record III — The Basement"
body = "The door behind the file cabinet was not on the floor plan. The air turns cold as it rises and smells of wet earth.

Someone wrote my name on the wall. The paint is still fresh."
required_lore_ids = Array[StringName]([&"lore_b"])
ending_id = &"ending_truth"
```

Fields:

| Field | Use |
|---|---|
| `id` | Stable `snake_case` ID; required. |
| `subject_id` | Groups entries for the same character/event. |
| `title` / `body` | Text displayed by the `LoreReader`; `body` accepts multiple lines. |
| `required_lore_ids` | Other lore that must be unlocked for this entry to be **complete**. |
| `ending_id` | Ending unlocked when the entry is unlocked and complete. Empty = none. |
| `audio` | Optional narration played on the `UI` bus; with subtitles off, this entry's transcription is hidden. |

Practical rules:

- `required_lore_ids` creates a reading chain; the lore itself is unlocked along
  with the item, but only counts as complete when the prerequisites are also
  unlocked.
- Use **one** `ending_id` per chain. The `GameManager` triggers the first ready
  ending in the order the lore was unlocked; multiple competing endings at the
  same moment make the choice unpredictable.
- Do not reference lore that will not be registered by any item: it will never
  become complete and the ending will never trigger.

## 3. Create the item

Create `resources/items/item_c.tres`:

```gdscript
[gd_resource type="Resource" script_class="ItemDefinition" format=3]

[ext_resource type="Script" path="res://scripts/lore/lore_entry.gd" id="1_lore"]
[ext_resource type="Resource" path="res://resources/lore/lore_c.tres" id="2_lore_c"]
[ext_resource type="Script" path="res://scripts/items/item_definition.gd" id="3_item"]

[resource]
script = ExtResource("3_item")
id = &"item_c"
display_name = "Basement Key"
description = "A small key, unlabeled, attached to a nylon cord."
lore_entries = Array[ExtResource("1_lore")]([ExtResource("2_lore_c")])
```

The `ItemDefinition` is descriptive: id, name, description, icon, visual scene, and
associated lore. Gameplay effects are kept out of the resource (the reserved
`effects` field was removed in S1-14); a derived game creates its own system when
it has a concrete rule.

## 4. Place the item in the world

1. Instance `scenes/items/pickup_item.tscn` inside the sector scene.
2. Position it above the floor (the item is an `Area3D`).
3. In the inspector, set `definition` to the `.tres` you created.
4. `item_id` can stay empty: the `PickupItem` derives it from `definition.id`.
5. Adjust `interaction_prompt` (e.g., `"Pick up key"`).
6. `equip_on_pickup` is only needed if the item has a `world_scene` and you want
   the `ItemComponent` to equip it visually.

```gdscript
[node name="ItemC" parent="." instance=ExtResource("3_pickup")]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 4, 1, 2)
definition = ExtResource("4_item_c")
interaction_prompt = "Pick up key"
```

There is no need to register the item in code: `PickupItem._ready()` calls
`ItemManager.register_item(definition)`.

## 5. Narrative death

The template has no HP or damage. Use `DeathTrigger` in a volume to lead to
game over:

```gdscript
[node name="VoidTrap" type="Area3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 8, 1, -8)
script = ExtResource("2_death")
cause = &"void"

[node name="CollisionShape3D" type="CollisionShape3D" parent="VoidTrap"]
shape = SubResource("BoxShape3D_void_trigger")
```

- `cause` is the narrative cause sent in `EventBus.player_died`.
- The `PlayerTriggerArea` configures layers/mask automatically; the scene only
  needs the `CollisionShape3D`.
- The `GameManager` state guard makes the trigger idempotent.

## 6. Ending by physical trigger

For an unconditional ending (e.g., crossing the exit), add an `EndingTrigger`:

```gdscript
[node name="EndingTrigger" type="Area3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1.4, -7.2)
script = ExtResource("2_ending")
ending_id = &"ending_escape"

[node name="CollisionShape3D" type="CollisionShape3D" parent="EndingTrigger"]
shape = SubResource("BoxShape3D_ending")
```

An empty `ending_id` logs an `ERROR` (and fails the gate). The trigger only fires
in `RUNNING`; while paused/ending/game over the call is ignored.

## 7. Ending by lore progression

This is the "narrative" path: when the last lore in a chain is unlocked and all
`required_lore_ids` are already unlocked, the `GameManager` triggers that entry's
`ending_id`.

Example with two items:

```text
item_a → lore_a (no ending)
item_b → lore_b (required_lore_ids = [lore_a], ending_id = ending_truth)
```

1. Collecting `item_a` unlocks `lore_a`; `lore_a` has no prerequisites, but also
   declares no ending — nothing happens.
2. Collecting `item_b` unlocks `lore_b`. Since `lore_a` is already unlocked,
   `lore_b` becomes complete and `ending_truth` is released.
3. If the game is in `RUNNING`, the ending fires immediately. If the `LoreReader`
   has paused to show `lore_b`, the ending stays pending and fires in
   `resume_game()`, after the reader closes. An environmental reaction can request
   a wait before the outcome with `GameManager.hold_next_ending()` (see section 8).

To require a reading order, simply chain `required_lore_ids`. To unlock the same
ending through alternate paths, use the same `ending_id` in more than one entry —
but keep only one active chain at a time to avoid order contention.

## 8. Signature moment (optional)

`scripts/environment/signature_moment.gd` is the demo's environmental reaction
example: once `required_item_count` (2 items) is met, it visually opens the passage
panel, turns off the corridor light, requests the ambience change, and plays a
distant sound. The `sector_01.tscn` scene configures the node; the `SectorGate`
is **not** locked.

```gdscript
[node name="SignatureMoment" type="Node" parent="."]
script = ExtResource("7_signature")
door_panel_path = NodePath("../DoorPanel")
light_path = NodePath("../LightCold")
distant_player_path = NodePath("../SignatureDistant")
light_failure_player_path = NodePath("SignatureLightFailure")
pressure_player_path = NodePath("SignaturePressure")
second_beat_player_path = NodePath("SignatureSecondBeat")
second_pulse_player_path = NodePath("SignatureSecondPulse")
```

- `door_open_seconds` and `light_failure_seconds` control the animation.
- `ending_hold_seconds` (3.2 s in the demo) keeps the game in `RUNNING` before the
  automatic ending so the reaction can be perceived. The wait is consumed once and
  does not affect explicit endings via `EndingTrigger`; restarting/dying during the
  window invalidates the in-flight wait.
- `pressure_player_path` and `second_pulse_player_path` are **non-positional**
  layers (`SFX` bus): they work with the player facing away. The first plays when
  the lore closes; the second confirms the second beat.
- `light_failure_player_path` plays the electrical failure alongside the light
  tween. It is an `AudioStreamPlayer` on the `SFX` bus, not positional: the crackle
  represents the corridor's wiring, not a point in space.
- `sound_captions_enabled` and `haptics_enabled` (options) control the sound
  caption in the HUD and the gamepad pulses emitted on the two beats.
- `second_beat_delay_seconds` (1.8 s) schedules the second positional beat at the
  passage, between the end of the visual reaction and the ending.
- `music_duck_db` / `music_duck_seconds` open up space in the music during the
  window; `0` disables ducking.
- An empty `ambience_id` cuts the ambience in 0.2 s; an existing ID swaps the layer
  through the `SoundManager` with the normal crossfade.
- Closing the lore reader does not play `ui_resume`; resuming from the menu keeps
  the sound.
- In headless mode playback does not run; the rest of the reaction remains
  deterministic.
- If the sector reloads with the condition already met, the final state is
  reapplied without repeating animation or audio.

The moment layer WAVs are CC0 placeholders generated by
`tools/generate_signature_audio.py` (`sfx_signature_pressure_01.wav`,
`sfx_signature_distant_door_01.wav`, `sfx_signature_light_failure_01.wav`,
`sfx_signature_second_beat_01.wav`, `sfx_signature_second_pulse_01.wav`). Collection
also uses an evidence sound (`sfx_item_evidence_01.wav`) under the same `item_pickup`
ID. Production direction is in `docs/guides/direcao-audio-graybox.md`.

The node is demo content, not a template contract: anyone deriving a project can
remove it, swap the exports, or create another reaction using the same signals
(`item_collected`, `game_state_changed`, and `ambience_requested`).

## 9. Tests

```bash
tools/validate.sh
```

`tests/content_smoke.gd` already validates the demo corpus (registered items,
lore, chain, and ending). If you add new content, extend that test with direct
`ItemManager.register_item()`/`unlock_lore()` calls, without instantiating scenes.

Manual checklist:

1. The item appears, the prompt shows the correct verb, and collection removes the scene.
2. The `LoreReader` opens with the correct title and body and resumes the game on close.
3. Collecting out of order does not complete the chain.
4. The ending fires only once and the `EndingScreen` shows the ID.
5. Restarting resets items and lore (new `New Game`/`Restart`).

## Common errors

| Symptom | Probable cause |
|---|---|
| `Invalid ItemDefinition` | Empty `id` in the `.tres`. |
| Item cannot be collected | Null `definition` and unregistered `item_id`. |
| Lore does not open | Empty `id` or entry not linked to any item. |
| Ending does not fire | `required_lore_ids` points to unregistered/unlocked lore. |
| Wrong ending fires | Two entries ready at once; the first unlock wins. |
| `EndingTrigger without ending_id` | Empty `ending_id` field in the scene. |
