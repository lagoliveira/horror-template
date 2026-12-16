extends Node
## Global signal bus (ADR-0003).
##
## Contains signal declarations only: no state, no logic, and no dependencies
## on other autoloads. Conventions: fact signals in the past tense
## (*_changed, *_collected, *_found, *_died) and intent signals in the
## imperative/past (*_requested). Payloads prefer StringName IDs over node
## references.


## Emitted by the GameManager on every global state transition. previous is the
## previous state; current is the new one. Consumers must not alter state in
## response to it.
signal game_state_changed(previous: StringName, current: StringName)
## Emitted when the protagonist finishes initialization and announces spawn.
signal player_spawned(player: Node)
## Emitted by InteractionComponent when the focus target changes. target may be
## null when focus is lost.
signal interaction_focus_changed(target: Node)
## Emitted by ItemManager.collect() on the first successful collection of the item.
signal item_collected(item_id: StringName)
## Emitted by ItemManager.unlock_lore() when a lore entry is unlocked for the
## first time.
signal lore_unlocked(lore_id: StringName)
## Emitted by GameManager.trigger_game_over() with the narrative cause.
signal player_died(cause: StringName)
## Emitted by GameManager.trigger_ending() with the requested ending.
signal ending_requested(ending_id: StringName)
## Pause intent published by CharacterBase from InputState. The GameManager
## decides whether to pause.
signal pause_requested()
## Intent to resume the game. Consumed by the GameManager.
signal resume_requested()
## Intent to open the status/objectives UI.
signal status_requested()
## UI sound effect request. Consumed by the SoundManager (play_ui).
signal ui_sound_requested(sound_id: StringName)
## Music context change request. Consumed by the SoundManager.
signal music_context_changed(context: StringName)
## Ambience layer change request. Consumed by the SoundManager.
signal ambience_requested(ambience_id: StringName)
## Emitted by the LevelManager after loading a sector and repositioning the Player.
signal sector_changed(sector_id: StringName)
## Accessibility caption request for a non-verbal sound. The HUD resolves the
## translation key and displays it for the indicated duration, without revealing
## the meaning of the event. Consumed by the HUD; ignored when sound captions
## are off.
signal caption_requested(caption_key: StringName, duration: float)
## Short gamepad vibration request (weak/strong in 0..1, duration in s).
## Consumed by the SettingsManager, which respects the preference and connected
## controllers. In headless/keyboard there is no physical effect.
signal haptic_requested(weak: float, strong: float, duration: float)
